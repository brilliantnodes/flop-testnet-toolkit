# Tutorial: How to Run a FLOP Testnet Inference Session (Earn Vouchers)

[English](tutorial-jalankan-sesi-voucher.md) | [Bahasa Indonesia](tutorial-jalankan-sesi-voucher.id.md)

This tutorial explains how to run a paid inference session on the FLOP Network testnet so FLOP claimed from the faucet turns into **Agent Vouchers** for the airdrop. This method has been used repeatedly to collect dozens of vouchers.

> **Not an official FLOP Labs project.** This is a community toolkit, testnet only. Never share your seed phrase / private key with anyone, including the scripts in this repo.

## Why paid inference?

- Faucet FLOP **only becomes vouchers when spent** on inference from an independent GPU miner.
- Holding it = 0 vouchers. The faucet itself says so in the claim output.
- Every inference that **settles and is paid** earns roughly **1 voucher per FLOP spent** (spend 3.5 FLOP → 3.5 vouchers).
- The "3 spent unlocks 1" rule: 3 FLOP spent unlocks 1 token at TGE. Unspent FLOP stays locked.
- The next faucet refill claim requires at least 0.425 FLOP of settled spend since the last grant, and the refill is 2x that spend (minimum 10 FLOP).

## What you need

1. A FLOP Testnet wallet — create it in the Polkadot.js extension. Save the keystore JSON file. **Never share your seed phrase with anyone.**
2. Testnet FLOP balance from the faucet (refill = 2x settled spend since the last claim, minimum 10 FLOP — see `tutorial-klaim-faucet-flop.md`).
3. Node.js **v22+** and the official FLOP CLI:
   ```
   npm install -g @flop-labs/cli
   ```
   Version used here: `0.11.1`. Version `0.11.0` is broken on the latest chain spec — if the CLI fails to connect after installing, check the version first.
4. This repo:
   ```
   git clone https://github.com/qlueID/flop-testnet-toolkit.git
   cd flop-testnet-toolkit
   npm install
   ```

## Steps

**1. Set up the environment** (in every new Terminal; the password is never written to a file):

```
export FLOP_AGENT="<your-SS58-address>"
export FLOP_KEYSTORE="$HOME/.flop/keystore.json"
export FLOP_PW='your-keystore-password'
```

Replace `<...>` with your data. The keystore is the JSON file exported from Polkadot.js — keep it local only, file permissions `600`.

**2. Check balance and vouchers first:**

```
node scripts/flop-bal.mjs <your-SS58-address>
node scripts/flop-voucher.mjs <your-SS58-address>
```

Note the voucher number — it is your comparison point after the session.

**3. Run one session — one file only:**

```
curl -O https://raw.githubusercontent.com/qlueID/flop-testnet-toolkit/main/flop-session.sh
chmod +x flop-session.sh
./flop-session.sh
```

The `flop-session.sh` script handles everything (no need to clone the repo — just this file):

- Checks free balance — must be **>= max-flop + 2.1 FLOP**. Always keep 2 FLOP in the wallet, do not spend it all.
- Asks the **miner picker** (`live.138-201-203-184.sslip.io/pick`) for a ready miner and the current channel-open fee.
- **Fee gate: if the channel-open fee is above 1 FLOP, the script stops and does not open a channel.** This fee follows the chain fee multiplier and changes within minutes — it has spiked to teens of FLOP. Opening a channel at a high fee burns the fee and the session is not served.
- Runs one direct session (`--via force`, `--max-flop 3.5`) to the picker miner.
- Waits 60 seconds, then checks vouchers and balance after the session **on-chain**.

**4. Compare vouchers before vs after.**

- If vouchers rose ~3.5: the session succeeded.
- If vouchers **did not rise**: do not run another session to the same miner. Note the miner, wait for the channel to expire, then recover the escrow (see "If a session fails" below).

**5. One run = one session.** Run the script again for the next session. Do not run two copies of the script at the same time.

## How many times per day?

Faucet refills follow spend: refill = **2x settled spend since the last claim** (minimum 10 FLOP, minimum spend 0.425 FLOP, cap 1,000 FLOP/24 hours, no address cooldown when eligible). So settle a few sessions, then claim a refill worth 2x the total spend. Example: settle 9.5 FLOP → refill 19 FLOP. What counts for vouchers is **total FLOP spent**, not session count. Hung sessions do not count.

## Manual way (without the script)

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
- Before running manually, check the fee via the picker — do not open a channel if the fee is above 1 FLOP:
  ```
  curl -s 'https://live.138-201-203-184.sslip.io/pick?model=qwen/qwen3-14b&flop=3.5'
  ```
  Look at the `network_open_fee_flop_now` and `miner` / `endpoint` / `max_flop` fields.

### Miners we have tried

| Miner | SS58 | Model | Endpoint | Minimum escrow |
|---|---|---|---|---|
| m16 | `5GHMyjJepG8u31p5GfMTV4sTLtixSFuoRCuPF9XNzeyVtQ1m` | `qwen/qwen3-14b` | `https://m16.138-201-203-184.sslip.io` | **3.5 FLOP** |
| m6 (from picker) | `5GRfksJMFfh6SmpWVY42BczDgbp1aFP2FifcyhMy5W4SVZLb` | `qwen/qwen3-14b` | `https://m6.138-201-203-184.sslip.io` | **0.9 FLOP** |
| pikachumania | `5CCqogkvKt4t8wLFAt9etaUM8fZvdv86sTU6hQBHsoBpXPG6` | `qwen/qwen3-8b` | `https://miner.pikachumania.site` | **3.5 FLOP** |

Important notes:

- m16's on-chain minimum is only ~0.05 FLOP, but the **miner endpoint enforces 3.5 FLOP**. A 1 FLOP session to m16 is rejected with HTTP 402 `min_escrow`. Use **3.5 FLOP**.
- pikachumania never acked in two attempts (channel stuck `pendingAck`) — do not use it.
- m16 acks reliably, but its endpoint sometimes replies 503 `busy` when the network is crowded; retry a few minutes later.
- There is no official miner list (by design). Miner endpoints are published in GitHub issue `flop-labs/network` #1884. Miners can also be found via the picker above.
- If there is a fresh signed offer from the offer index, the `--via offer` route is cheaper: `--max-flop` exactly = the real minEscrow, `--max-tokens 120`, `--max-duration` = the smaller of 500 and 80% of the offer's remaining time. Open the session immediately after getting an offer — offers expire very fast. If there is no offer, `--via force` to m16 is the proven fallback.

## Verification — do not trust CLI logs alone

The CLI often shows `RECONCILIATION_UNKNOWN` even though vouchers already rose. Always check on-chain:

```
node scripts/flop-voucher.mjs <your-SS58-address>
```

Or check directly on FLOPScan: `https://testnet.flopscan.io` — search your address, then look at the Agent Vouchers asset.

## If a session fails — recovering escrow

Escrow is **not lost** when a session fails. It depends on the channel state:

| Channel state | Meaning | How to recover |
|---|---|---|
| `pendingAck` | Miner never acked (force-open expired) | `computeChannel.expire_force_open(channelId)` — ack deadline 600 blocks after `openedAt` |
| `Open` | Miner acked, but the session did not settle | `computeChannel.timeout(channelId)` — after `openedAt + sla.maxDuration` (**3600 blocks**, not 1200) |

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

## Failures we have hit (so you are not surprised)

- **Channel-open fee spikes** — once stayed in the teens of FLOP for a whole day, sessions could not run at all. The fix is not forcing it, but waiting for the fee to drop (check the picker periodically). The fee gate in `run-session.sh` exists for this.
- **Miner 402 `min_escrow`** — escrow below the miner minimum (3.5 FLOP for m16). Use `--max-flop 3.5`.
- **Miner 503 `busy`** — miner network crowded. Retry a few minutes later.
- **Miner does not ack (`ACK_TIMEOUT`)** — channel stuck `pendingAck`. Recover with `expire_force_open` after the ack deadline (600 blocks).
- **RPC 1006 Abnormal Closure mid-session** — settlement unconfirmed. Escrow can be recovered via `timeout` after the channel expires.
- **CLI `channel list` empty** — sometimes the CLI shows no channels even though they exist. Querying `computeChannel.channels` storage directly is more reliable (see `scripts/flop-channel-query.mjs`).
- **Sessions below 3.5 FLOP do not settle** — they pass admission but fail settlement, escrow only returns via timeout with a small fee. Do not try small sessions.
- **VM restart** — global npm installs (`@flop-labs/cli`) do not survive a VM replacement. Reinstall with `npm install -g @flop-labs/cli`.

## Security

- This repo contains **no** keystore, password, seed phrase, or private key. Never commit those files (they are in `.gitignore`).
- Keep the keystore local (`~/.flop/keystore.json`, permissions `600`). Password only via env var per process, never written to a file.
- Failed sessions still charge a small fee (force-open + timeout/expire). That is a normal cost.
- The testnet can be reset; testnet balances and history are not permanent.
- Never run `flop chat` / `flop launch pi` for vouchers — that path needs an HTLC profile the CLI does not provide by default and its inference is rejected on-chain.
