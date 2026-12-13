#!/bin/bash
# FLOP faucet refill retry loop — latest refill rules.
#
# REFILL RULES:
#   Refill = 2x settled inference spend since the last grant.
#   Minimum refill 10 FLOP, minimum settled spend 0.425 FLOP,
#   cap 1,000 FLOP per account per rolling 24 hours, and
#   qualifying refills have no address cooldown (no need to wait 24 hours).
#   Example: settle 9.5 FLOP -> refill 19 FLOP.
#   Live rules: https://faucet.flop.network/limits
#
# HOW TO USE (in Terminal):
#   export FLOP_PW='your-keystore-password'
#   FLOP_AGENT=<your-SS58-address> FLOP_KEYSTORE=~/.flop/keystore.json \
#     ./scripts/flop-faucet-retry-loop.sh
#
# One combined command:
#   export FLOP_PW='REPLACE_PASSWORD_HERE' && FLOP_AGENT=<your-SS58-address> \
#     FLOP_KEYSTORE=~/.flop/keystore.json ./scripts/flop-faucet-retry-loop.sh
#
# Starting nonce from FLOP_NONCE, or auto-computed as epoch ms + 10000.
# Nonce increases by 1 on every failed attempt (per faucet instructions).
# Only one loop at a time so the nonce always increases.
# Default interval 60 seconds (FLOP_RETRY_INTERVAL), default max 1000
# attempts (FLOP_RETRY_MAX). Auto-stop: stops by itself (exit 0)
# when the balance rises >= 9 FLOP from the start (minimum refill 10 FLOP).
# Password is ONLY read from the FLOP_PW env — never written in this file.
set -u
ADDR=${FLOP_AGENT:?set FLOP_AGENT to your agent SS58 address}
KEYSTORE=${FLOP_KEYSTORE:-$HOME/.flop/keystore.json}
MAX_ATTEMPTS=${FLOP_RETRY_MAX:-1000}
INTERVAL=${FLOP_RETRY_INTERVAL:-60}
NONCE=${FLOP_NONCE:-$(( $(date +%s) * 1000 + 10000 ))}

if [ ! -f "$KEYSTORE" ]; then
  echo "KEYSTORE NOT FOUND: $KEYSTORE"
  echo "Export it from Polkadot.js first, save the .json file, then set FLOP_KEYSTORE to that file path."
  exit 1
fi
if [ -z "${FLOP_PW:-}" ]; then
  echo "FLOP_PW is not exported yet. Run first:"
  echo "  export FLOP_PW='your-keystore-password'"
  exit 1
fi

# Read free balance (FLOP) via flop balance --json + node (without python3,
# because /usr/bin/python3 on Mac is only a stub without Command Line Tools).
read_balance() {
  flop --network testnet --rpc-timeout 60000 balance --json "$ADDR" 2>/dev/null \
    | node -e "let s=''; process.stdin.on('data', d => s += d).on('end', () => { try { console.log(JSON.parse(s).free / 1e18); } catch (e) { process.exit(1); } });" 2>/dev/null
}

START_BAL="$(read_balance)"
echo "Starting balance: ${START_BAL:-unreadable} FLOP"
if [ -n "$START_BAL" ]; then
  STOP_AT="$(awk -v b="$START_BAL" 'BEGIN{print b+9}')"
  echo "Auto-stop active: loop stops by itself when balance >= $STOP_AT FLOP (start $START_BAL + 9; minimum refill 10, or 2x settled spend)."
else
  echo "WARNING: starting balance unreadable — auto-stop off, stop manually with Ctrl+C."
fi
echo "Starting nonce: $NONCE (+1 per failed attempt), interval ${INTERVAL} seconds, max $MAX_ATTEMPTS attempts"

for i in $(seq 1 $MAX_ATTEMPTS); do
  echo "=== PERCOBAAN $i/$MAX_ATTEMPTS ($(date '+%H:%M:%S')) nonce=$NONCE ==="
  OUT=$(flop --network testnet --keystore "$KEYSTORE" --password-env FLOP_PW faucet request "$ADDR" --nonce "$NONCE" 2>&1)
  echo "$OUT" | grep -v "RPC-CORE\|subscribeRuntimeVersion\|API/INIT"
  if ! echo "$OUT" | grep -qi "failed\|error"; then
    echo ">>> POSSIBLE SUCCESS — check balance:"
    flop --network testnet balance "$ADDR" 2>/dev/null | tail -3
  fi
  if [ -n "$START_BAL" ]; then
    NOW_BAL="$(read_balance)"
    if [ -n "$NOW_BAL" ] && awk -v n="$NOW_BAL" -v s="$STOP_AT" 'BEGIN{exit !(n>=s)}'; then
      DELTA="$(awk -v n="$NOW_BAL" -v b="$START_BAL" 'BEGIN{printf "%.4f", n-b}')"
      echo ">>> REFILL RECEIVED (+$DELTA FLOP). Balance $START_BAL -> $NOW_BAL FLOP. Loop stops."
      exit 0
    fi
  fi
  NONCE=$((NONCE + 1))
  if [ "$i" -lt "$MAX_ATTEMPTS" ]; then
    echo "Belum. Tunggu ${INTERVAL} detik (nonce berikutnya $NONCE)..."
    sleep $INTERVAL
  fi
done
echo "FAILED: refill did not arrive after $MAX_ATTEMPTS attempts."
exit 1
