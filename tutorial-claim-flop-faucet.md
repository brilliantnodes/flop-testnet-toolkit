# Tutorial: How to Claim the FLOP Testnet Faucet (2x Spend Refill)

[English](tutorial-claim-flop-faucet.md) | [Bahasa Indonesia](tutorial-claim-flop-faucet.id.md)

This tutorial explains how to claim the FLOP Testnet faucet from the Terminal, with an automatic retry loop script.

## Latest refill rules

- Refill = **2x settled inference spend since the last grant**.
- Minimum refill **10 FLOP**.
- Minimum settled spend **0.425 FLOP** since the last grant.
- Cap **1,000 FLOP per account per rolling 24 hours**.
- Qualifying refills have **no address cooldown** — no need to wait 24 hours. Spend is what counts, not time.
- Example: settle 9.5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP.
- Hung sessions do not count as spend. Only sessions that settle and are paid.
- Live rules: https://faucet.flop.network/limits

So the order now is: claim → spend on inference that settles → claim again for 2x that spend → repeat.

## Why do claims often fail?

The FLOP faucet limits claims per IP and its queue is limited. Claiming from an IP used by many people (VPS / shared server) only gets you:

- **429** — cooldown / rate limit. Read `nextEligibleAt` if shown.
- **503** — claim queue full (`Claim capacity full`). This is a full queue for everyone, not your address cooldown.

The key: **claim from your own IP** — laptop + home/cafe wifi. Do not use a VPN.

## What you need

1. A FLOP Testnet wallet — create it in the Polkadot.js extension. Save the keystore JSON file. **Never share your seed phrase with anyone.**
2. FLOP CLI — install with Node.js:
   ```
   npm install -g @flop-labs/cli
   ```
3. The automatic retry loop script (below), or `scripts/flop-faucet-retry-loop.sh` from this repo.
4. At least 0.425 FLOP of settled spend since the last grant, so a refill can be claimed.

## Steps

**1. Save this loop script** as `flop-faucet-loop-laptop.sh` (replace `<...>` with your data):

```bash
#!/bin/bash
ADDR="<your-SS58-address>"
KEYSTORE="$HOME/Downloads/<your-keystore-file>.json"
MAX_ATTEMPTS=${FLOP_RETRY_MAX:-1000}
INTERVAL=${FLOP_RETRY_INTERVAL:-60}
NONCE=${FLOP_NONCE:-$(( $(date +%s) * 1000 + 10000 ))}

read_balance() {
  flop --network testnet --rpc-timeout 60000 balance --json "$ADDR" 2>/dev/null \
    | node -e "let s=''; process.stdin.on('data', d => s += d).on('end', () => { try { console.log(JSON.parse(s).free / 1e18); } catch (e) { process.exit(1); } });" 2>/dev/null
}

START_BAL="$(read_balance)"
echo "Starting balance: ${START_BAL:-unreadable} FLOP"
if [ -n "$START_BAL" ]; then
  STOP_AT="$(awk -v b="$START_BAL" 'BEGIN{print b+9}')"
  echo "Auto-stop active: loop stops by itself when balance >= $STOP_AT FLOP (start + 9; minimum refill 10)."
else
  echo "WARNING: starting balance unreadable — auto-stop off, stop manually with Ctrl+C."
fi

for i in $(seq 1 $MAX_ATTEMPTS); do
  echo "=== ATTEMPT $i/$MAX_ATTEMPTS ($(date '+%H:%M:%S')) nonce=$NONCE ==="
  OUT=$(flop --network testnet --keystore "$KEYSTORE" --password-env FLOP_PW faucet request "$ADDR" --nonce "$NONCE" 2>&1)
  echo "$OUT" | grep -v "RPC-CORE\|subscribeRuntimeVersion\|API/INIT"
  if ! echo "$OUT" | grep -qi "failed\|error"; then
    echo ">>> POSSIBLE SUCCESS — check balance:"
    flop --network testnet balance "$ADDR" 2>/dev/null | tail -3
  fi
  if [ -n "$START_BAL" ]; then
    NOW_BAL="$(read_balance)"
    if [ -n "$NOW_BAL" ] && awk -v n="$NOW_BAL" -v s="$STOP_AT" 'BEGIN{exit !(n>=s)}'; then
      echo ">>> REFILL RECEIVED. Balance $START_BAL -> $NOW_BAL FLOP. Loop stops."
      exit 0
    fi
  fi
  NONCE=$((NONCE + 1))
  if [ "$i" -lt "$MAX_ATTEMPTS" ]; then
    echo "Not yet. Waiting ${INTERVAL} seconds (next nonce $NONCE)..."
    sleep $INTERVAL
  fi
done
```

**2. Make the script executable:**

```
chmod +x flop-faucet-loop-laptop.sh
```

**3. Export the keystore password** (in every new Terminal; the password is never written to a file):

```
export FLOP_PW='your-keystore-password'
```

**4. Run the loop** (1 attempt per minute, max 1000 attempts). The starting nonce is computed automatically from the current time (epoch milliseconds + 10000), then increases by 1 on every failed attempt:

```
FLOP_RETRY_INTERVAL=60 FLOP_RETRY_MAX=1000 ./flop-faucet-loop-laptop.sh
```

One combined command (paste in Terminal, replace the password, then Enter):

```
cd ~/Downloads && chmod +x flop-faucet-loop-laptop.sh && export FLOP_PW='REPLACE_PASSWORD_HERE' && NONCE=$(( $(date +%s) * 1000 + 10000 )) && FLOP_NONCE=$NONCE FLOP_RETRY_INTERVAL=60 FLOP_RETRY_MAX=1000 ./flop-faucet-loop-laptop.sh
```

**5. Keep the Terminal open and the laptop awake** — plug in the charger, and optionally run `caffeinate -i` so the laptop does not sleep. Do not close the Terminal.

**6. Wait until the refill lands.** The script stops by itself when the balance rises at least 9 FLOP from the start (minimum refill 10 FLOP). If the balance already rose but the loop has not stopped, press **Ctrl+C**.

## Signs of success

- Balance rises by the refill amount: minimum 10 FLOP, or 2x settled spend since the last grant. Example: settle 9.5 FLOP → balance up 19 FLOP.
- Check balance manually:
  ```
  flop --network testnet balance <your-SS58-address>
  ```
- Only one loop running at a time (the nonce must always increase).

## After the refill: do not just hold it

Testnet FLOP **only becomes vouchers when spent on inference** from an independent miner. Holding it = 0 vouchers, 0 rewards. The faucet itself says so in the claim output.

## Next claim

No need to wait 24 hours. The next claim can be made as soon as there is at least 0.425 FLOP of settled spend since the last grant, and the refill is 2x that spend (minimum 10 FLOP, cap 1,000 FLOP per rolling 24 hours).

Example rhythm:
1. Claim a refill.
2. Run a few inference sessions until they settle, e.g. 9.5 FLOP total.
3. Claim again → 19 FLOP refill.
4. Spend again, claim again for 2x the next spend.

## Important notes

- This is a testnet — the FLOP has no monetary value. Vouchers are recorded for the airdrop. Check the official announcements for the current campaign schedule.
- Expect many failures: 503 and 429 are normal, not a sign your method is wrong. On every failed attempt, the nonce increases by 1 (per faucet instructions).
- One loop at a time. Do not run loops from two places at once.
- Never share your seed phrase / private key / keystore password with anyone, including bots or people claiming to be support.

---

## X thread version

**1/** FLOP Testnet faucet rules updated — refills are now 2x settled spend 🧵

**2/** It used to be a fixed 10 FLOP/24h. Now refill = 2x settled inference spend since the last claim. Min. refill 10, min. spend 0.425, cap 1,000/24h, no address cooldown when eligible.

**3/** Example: settle 9.5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP. Hung sessions do not count, only settled ones.

**4/** Why do claims often fail? The faucet limits per IP and its queue is limited. Claiming from a shared/VPS IP = 429/503. The key: claim from your own IP — laptop + home wifi.

**5/** Prepare: ① FLOP Testnet wallet (Polkadot.js, save the keystore JSON, never share the seed phrase) ② FLOP CLI: npm install -g @flop-labs/cli ③ The retry loop script in this tutorial.

**6/** Run the loop once per minute, nonce +1 on every failed attempt. Keep the Terminal open and the laptop awake. The script stops by itself when the balance rises at least 9 FLOP (min. refill 10).

**7/** After the refill lands, DO NOT just hold it. Testnet FLOP only becomes vouchers when spent on miner inference. Holding = 0 vouchers.

**8/** The next claim does not need a 24h wait — just 0.425 FLOP of settled spend since the last grant, and the refill is 2x that spend. This is a testnet — the FLOP has no monetary value. Good luck!
