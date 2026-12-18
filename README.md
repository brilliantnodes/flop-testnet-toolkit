# FLOP Testnet Toolkit

[English](README.md) | [Bahasa Indonesia](README.id.md)

A community toolkit for running inference on the **FLOP Network testnet**, checking vouchers, and recovering escrow from stuck channels. Built from real experience running sessions through the official CLI — including every failure we hit — so others do not have to repeat the same mistakes.

> **Not an official FLOP Labs project.** This is a community toolkit, testnet only. Never share your seed phrase / private key with anyone, including the scripts in this repo.

## How vouchers work (short version)

1. Claim FLOP from the testnet faucet (`faucet.flop.network`). Refills are now **2x the settled inference spend since your last claim** — minimum refill **10 FLOP**, minimum spend **0.425 FLOP**, cap **1,000 FLOP per account per rolling 24 hours**, and qualifying refills have **no address cooldown** (no need to wait 24 hours). Example: settle 9.5 FLOP → refill 19 FLOP; settle 14 FLOP → refill 28 FLOP. Live rules: https://faucet.flop.network/limits
2. Send inference to a GPU miner through a direct session. Every inference that **settles and is paid** earns vouchers.
3. Vouchers are roughly **1 per FLOP spent** (spend 3.5 FLOP → 3.5 vouchers). The agent airdrop is pro-rata on total vouchers.
4. The "3 spent unlocks 1" rule: 3 FLOP spent unlocks 1 token at TGE. Unspent FLOP stays locked forever.
5. The next refill claim requires at least 0.425 FLOP of settled spend since the last grant. The more settled spend, the bigger the next refill (2x).

## Requirements

- Node.js **v22+**
- Official FLOP CLI: `npm install -g @flop-labs/cli` (version we use: `0.11.1`; `0.11.0` is broken on the latest chain spec)
- A FLOP testnet wallet (Polkadot.js / SubWallet) — encrypted keystore JSON (`.json` exported from Polkadot.js), **kept local only**
- Testnet FLOP balance from the faucet

## Install

```bash
git clone https://github.com/qlueID/flop-testnet-toolkit.git
cd flop-testnet-toolkit
npm install
```

The scripts in `scripts/` use `@polkadot/api` from this repo's `node_modules` (installed by the `npm install` above). The official CLI is still needed for `flop session run` and `flop faucet request`.

## Running a session (main way) — ONE FILE

One file, one link: [`flop-session.sh`](https://github.com/qlueID/flop-testnet-toolkit/blob/main/flop-session.sh) — download and run it, no need to clone this repo. The script checks your balance, asks the miner picker, **stops by itself if the channel-open fee is above 1 FLOP**, runs one session, then verifies vouchers on-chain. Step-by-step guide: `tutorial-run-voucher-session.md`.

```bash
curl -O https://raw.githubusercontent.com/qlueID/flop-testnet-toolkit/main/flop-session.sh
chmod +x flop-session.sh
export FLOP_AGENT="<your-SS58-address>"
export FLOP_KEYSTORE="$HOME/.flop/keystore.json"
export FLOP_PW='your-keystore-password'
./flop-session.sh
```

One run = one session. Run it again for the next session. (Alternative if you already cloned the repo: `scripts/run-session.sh` — same behavior, but needs the other repo files.)

Core command — direct session to a specific miner:

```bash
flop --network testnet --rpc-timeout 60000 \
  --keystore ~/.flop/keystore.json --password-env FLOP_PW \
  session run \
  --miner <MINER_SS58> \
  --model <MODEL_SLUG> \
  --prompt "<YOUR_QUESTION>" \
  --max-flop 3.5 \
  --endpoint <MINER_ENDPOINT> \
  --via force
```

Notes:
- `--max-flop` is **both escrow and payment**. If cooperative settlement succeeds, the miner is paid the **entire** escrow (no change). Choose the amount deliberately.
- `--rpc-timeout 60000` matters: the testnet RPC is often slow; the CLI default timeout is only 10 seconds and often fails to connect even though the chain is alive.
- Keystore password **only** via environment variable (`FLOP_PW`), never written to a file.

### Miners we have tried

| Miner | SS58 | Model | Endpoint | Minimum escrow |
|---|---|---|---|---|
| m16 (Tayadesu) | `5GHMyjJepG8u31p5GfMTV4sTLtixSFuoRCuPF9XNzeyVtQ1m` | `qwen/qwen3-14b` | `https://m16.138-201-203-184.sslip.io` | **3.5 FLOP** |
| pikachumania | `5CCqogkvKt4t8wLFAt9etaUM8fZvdv86sTU6hQBHsoBpXPG6` | `qwen/qwen3-8b` | `https://miner.pikachumania.site` | **3.5 FLOP** |

Important notes:
- m16's on-chain minimum (force-open) is only ~0.05 FLOP, but the **miner endpoint enforces 3.5 FLOP**. A 1 FLOP session to m16 is rejected with HTTP 402 `min_escrow`. Use **3.5 FLOP**.
- pikachumania never acked in two attempts (channel stuck `pendingAck`). m16 acks reliably — but its endpoint sometimes replies 503 `busy` when the network is crowded; retry a few minutes later.
- There is no official miner list (by design). Miner endpoints are published in GitHub issue `flop-labs/network` #1884. Miners can also be found via `https://live.138-201-203-184.sslip.io/pick?model=<slug>&flop=3.5`.
- `flop-session.sh` asks that picker by default. To ask another one, set `FLOP_PICKER` to its base URL, for example `export FLOP_PICKER=https://dash.mn.brilliantnodes.com/api/pick` (Brilliant Nodes H100s, Qwen3-14B, minimum escrow 1.25 FLOP; run by that miner operator).

### How many times per day?

Faucet refills now follow spend: refill = **2x settled spend since the last claim** (minimum 10 FLOP, cap 1,000 FLOP/24 hours, no address cooldown when eligible). So the rhythm is no longer a fixed daily allowance — settle a few sessions, then claim a refill worth 2x the total spend for the next sessions. Example: settle 9.5 FLOP → claim 19 FLOP; settle 14 FLOP → claim 28 FLOP. What counts for vouchers is **total FLOP spent**, not session count. Hung sessions do not count as spend.

## Checking balance & vouchers

```bash
# FLOP balance (free)
node scripts/flop-bal.mjs <SS58_ADDRESS>

# Voucher balance (Agent Vouchers asset)
node scripts/flop-voucher.mjs <SS58_ADDRESS>

# Status of one channel
node scripts/flop-channel-one.mjs <CHANNEL_ID_HEX>

# All channels owned by one agent (slow, enumerates the whole chain)
node scripts/flop-channel-query.mjs <SS58_ADDRESS>
```

## If a session fails — recovering escrow

Escrow is **not lost** when a session fails. It depends on the channel state:

| Channel state | Meaning | How to recover |
|---|---|---|
| `pendingAck` | Miner never acked (force-open expired) | `computeChannel.expire_force_open(channelId)` — ack deadline is 600 blocks after `openedAt` |
| `Open` | Miner acked, but the session did not settle | `computeChannel.timeout(channelId)` — after `openedAt + maxDuration` (sla.maxDuration = 3600 blocks) |

Do not re-run `session run` to recover escrow — that opens a **new** channel needing new escrow.

Available scripts (signing with the local keystore + `FLOP_PW` from env):

```bash
# One shot: check state, then send expire_force_open (for pendingAck)
FLOP_PW=... node scripts/flop-expire-force-open.mjs <CHANNEL_ID_HEX> [GRACE_SECONDS]

# One shot: check state, then send timeout (for Open)
FLOP_PW=... node scripts/flop-timeout-recover.mjs <CHANNEL_ID_HEX>

# Wait until past the timeout threshold, then send timeout automatically
FLOP_PW=... node scripts/flop-timeout-watch.mjs <CHANNEL_ID_HEX>
```

Technical note: `keyring.addFromJson(json)` returns a **locked** pair. You must call `pair.unlock(password)` before signing, otherwise it fails with `Cannot sign with a locked key pair`. (Do not pass the password as the second argument to `addFromJson` — that is read as `ignoreDecode`.)

If you do not want to sign from a script, the manual way: `polkadot.js.org/apps` → Developer → Extrinsics → custom endpoint `wss://testnet.flop.network` → pick `computeChannel.timeout` / `computeChannel.expireForceOpen` → enter the channel ID → submit and sign in SubWallet.

## Claiming faucet refills

Latest refill rules:

- Refill = **2x settled inference spend since the last grant**.
- Minimum refill **10 FLOP**; minimum settled spend **0.425 FLOP** since the last grant.
- Cap **1,000 FLOP per account per rolling 24 hours**.
- Qualifying refills have **no address cooldown** — no need to wait 24 hours, spend is what counts, not time.
- Example: settle 9.5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP. Hung sessions do not count.
- Live rules: https://faucet.flop.network/limits

```bash
flop --network testnet --keystore ~/.flop/keystore.json --password-env FLOP_PW \
  faucet request <SS58_ADDRESS> --nonce <NONCE>
```

- **Nonce increases by 1 on every failed attempt** (per faucet instructions). The starting nonce must be higher than any previous attempt, e.g. epoch milliseconds + 10000. Run only one loop at a time so the nonce always increases.
- HTTP 503 `Claim capacity full` means the claim queue is full for everyone, not a cooldown. HTTP 429 can mean cooldown/rate limit — read `nextEligibleAt` if shown. Retry periodically.
- The script `scripts/flop-faucet-retry-loop.sh` retries the claim every 60 seconds (max 1000 attempts), nonce +1 per attempt, and stops by itself when the balance rises at least 9 FLOP from the start (minimum refill is 10 FLOP):

```bash
export FLOP_PW='your-keystore-password'
FLOP_AGENT=<SS58_ADDRESS> FLOP_KEYSTORE=~/.flop/keystore.json \
  ./scripts/flop-faucet-retry-loop.sh
```

## Failures we have hit (so you are not surprised)

- **Channel-open fee spikes** — once stayed in the teens of FLOP for a whole day; opening a channel at a high fee burns the fee and the session is not served. Check the picker first (`network_open_fee_flop_now` at `https://live.138-201-203-184.sslip.io/pick?model=qwen/qwen3-14b&flop=3.5`) and do not open a channel if the fee is above 1 FLOP. `run-session.sh` already has this gate.
- **RPC unreachable / 10-second timeout** — the testnet RPC is often slow. The CLI fails to connect even though the chain is alive. Fix: `--rpc-timeout 60000`.
- **Miner does not ack (`ACK_TIMEOUT`)** — channel stuck `pendingAck`. Recover with `expire_force_open` after the ack deadline (600 blocks).
- **Miner 402 `min_escrow`** — escrow below the miner minimum (3.5 FLOP for m16/pikachumania). Use `--max-flop 3.5`.
- **Miner 503 `busy`** — miner network crowded. Retry a few minutes later.
- **RPC 1006 Abnormal Closure mid-session** — settlement unconfirmed. Escrow can be recovered via `timeout` after the channel expires.
- **CLI `channel list` empty** — sometimes the CLI shows no channels even though they exist. Querying `computeChannel.channels` storage directly is more reliable (see `scripts/flop-channel-query.mjs`).
- **VM restart** — global npm installs (`@flop-labs/cli`) do not survive a VM replacement. Reinstall with `npm install -g @flop-labs/cli`.

## Security

- This repo contains **no** keystore, password, seed phrase, or private key. Never commit those files (they are in `.gitignore`).
- Keep the keystore local (`~/.flop/keystore.json`, permissions `600`). Password only via env var per process, never written to a file.
- Failed sessions still charge a small fee (force-open + timeout/expire). That is a normal cost.
- The testnet can be reset; testnet balances and history are not permanent.

## License

MIT. Use, modify, and share freely.
