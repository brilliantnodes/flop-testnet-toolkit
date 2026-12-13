#!/bin/bash
# run-session.sh — run ONE paid FLOP testnet inference session that earns vouchers.
#
# How to use (from the repo root):
#   export FLOP_AGENT="<your-SS58-address>"
#   export FLOP_KEYSTORE="$HOME/.flop/keystore.json"   # Polkadot.js keystore JSON file, local only
#   export FLOP_PW='your-keystore-password'          # never write it to a file
#   ./scripts/run-session.sh
#
# What this script does, in order:
#   1. Check free balance (must be >= max-flop + 2.1 FLOP — always keep 2 FLOP aside).
#   2. Record vouchers before the session (on-chain).
#   3. Ask the miner picker: which miner is ready + the current channel-open fee.
#      If the picker is busy OR fee > 1 FLOP, the script STOPS — no channel opened.
#      (The channel-open fee has spiked to teens of FLOP; opening a channel at a
#      high fee burns the fee and the session is not served.)
#   4. Run one direct session (--via force) to the picker miner.
#   5. Wait ~60 seconds, then check vouchers + balance after the session (on-chain).
#
# One run = ONE session. Run it again for the next session.
# Do not run two copies of this script at the same time.
#
# Optional variables:
#   FLOP_MODEL      default: qwen/qwen3-14b
#   FLOP_PROMPT     default: a short question (see below)
#   FLOP_MAX_FLOP   default: 3.5 (follow the picker max_flop; do not go below
#                   the miner minimum escrow — m16 rejects below 3.5 FLOP with HTTP 402)
#   FLOP_FEE_MAX    default: 1 (channel-open fee limit, in FLOP)
#   FLOP_MINER / FLOP_ENDPOINT
#                   if set, the picker is skipped and this miner is used directly.
#                   Only set this to a miner you already know from issue #1884
#                   or from a previous picker result.
#
# Security: this script does NOT read seed phrases / private keys and does NOT write
# the password anywhere. FLOP_PW is only read from the environment by the official CLI.

set -u
SCRIPT_DIR="$(cd "$(dirname "$0")" && pwd)"
VOUCHER_ASSET="0x9eeb574d95c5fec6786b691f65a4b78ca519c5241883113a15418f44f7f076ee"

MODEL="${FLOP_MODEL:-qwen/qwen3-14b}"
PROMPT="${FLOP_PROMPT:-Explain in two sentences: what is photosynthesis?}"
MAX_FLOP="${FLOP_MAX_FLOP:-3.5}"
FEE_MAX="${FLOP_FEE_MAX:-1}"
PICKER_URL="https://live.138-201-203-184.sslip.io/pick?model=${MODEL}&flop=${MAX_FLOP}"

die() { echo "ERROR: $*" >&2; exit 1; }

# --- prerequisites ---
command -v flop >/dev/null 2>&1 || die "FLOP CLI not found. Install: npm install -g @flop-labs/cli"
command -v node >/dev/null 2>&1 || die "node not found (needs Node.js 22+)."
command -v curl >/dev/null 2>&1 || die "curl not found."
command -v jq >/dev/null 2>&1 || die "jq not found. Install jq first (e.g. apt/brew install jq)."
[ -n "${FLOP_AGENT:-}" ] || die "set FLOP_AGENT (your FLOP testnet wallet SS58 address)."
[ -n "${FLOP_KEYSTORE:-}" ] || die "set FLOP_KEYSTORE (path to your keystore JSON file)."
[ -f "$FLOP_KEYSTORE" ] || die "keystore not found: $FLOP_KEYSTORE"
[ -n "${FLOP_PW:-}" ] || die "set FLOP_PW (keystore password, via environment only)."

# --- check free balance ---
echo "== Checking balance =="
BAL_OUT="$(node "$SCRIPT_DIR/flop-bal.mjs" "$FLOP_AGENT" 2>&1)" || die "failed to check balance: $BAL_OUT"
echo "$BAL_OUT"
FREE_FLOP="$(echo "$BAL_OUT" | sed -n 's/^free: [0-9]* = \([0-9.]*\) FLOP$/\1/p')"
[ -n "$FREE_FLOP" ] || die "could not read free balance from the output above."
NEED="$(python3 -c "print(float('$MAX_FLOP') + 2.1)")"
ENOUGH="$(python3 -c "print(1 if float('$FREE_FLOP') >= float('$NEED') else 0)")"
[ "$ENOUGH" = "1" ] || die "free balance $FREE_FLOP FLOP is not enough — need >= $NEED FLOP (max-flop $MAX_FLOP + 2.1 reserve). Claim a refill first."

# --- vouchers before session ---
echo "== Vouchers before session =="
VOUCHER_BEFORE="$(node "$SCRIPT_DIR/flop-voucher.mjs" "$FLOP_AGENT" 2>/dev/null | grep "$VOUCHER_ASSET" || true)"
echo "${VOUCHER_BEFORE:-"(voucher not recorded / not found)"}"

# --- pick miner: picker, unless manually overridden ---
if [ -n "${FLOP_MINER:-}" ] && [ -n "${FLOP_ENDPOINT:-}" ]; then
  MINER="$FLOP_MINER"
  ENDPOINT="$FLOP_ENDPOINT"
  echo "== Manual miner: $MINER ($ENDPOINT) — picker skipped =="
else
  echo "== Asking picker: $PICKER_URL =="
  PICK="$(curl -s --max-time 20 "$PICKER_URL")" || die "picker unreachable."
  PICK_ERR="$(echo "$PICK" | jq -r '.error // empty')"
  [ -n "$PICK_ERR" ] && die "picker error ($PICK_ERR) — network/miners crowded. Try again in a few minutes, do not force a session."
  FEE_NOW="$(echo "$PICK" | jq -r '.network_open_fee_flop_now // empty')"
  [ -n "$FEE_NOW" ] || die "picker did not return a fee. Response: $PICK"
  echo "Current channel-open fee: $FEE_NOW FLOP (limit: $FEE_MAX)"
  FEE_OK="$(python3 -c "print(1 if float('$FEE_NOW') <= float('$FEE_MAX') else 0)")"
  [ "$FEE_OK" = "1" ] || die "fee $FEE_NOW FLOP is above the $FEE_MAX limit — session CANCELLED. Wait for the fee to drop, then run again."
  MINER="$(echo "$PICK" | jq -r '.miner // empty')"
  ENDPOINT="$(echo "$PICK" | jq -r '.endpoint // empty')"
  PICK_MAX="$(echo "$PICK" | jq -r '.max_flop // empty')"
  [ -n "$MINER" ] && [ -n "$ENDPOINT" ] || die "picker did not return a miner. Response: $PICK"
  [ -n "$PICK_MAX" ] && [ "$PICK_MAX" != "null" ] && MAX_FLOP="$PICK_MAX"
  echo "Miner from picker: $MINER"
  echo "Endpoint: $ENDPOINT | max-flop: $MAX_FLOP"
fi

# --- run one session ---
echo "== Running session (--via force, max-flop $MAX_FLOP) =="
echo "Prompt: $PROMPT"
flop --network testnet --rpc-timeout 60000 \
  --keystore "$FLOP_KEYSTORE" --password-env FLOP_PW \
  session run \
  --miner "$MINER" \
  --model "$MODEL" \
  --prompt "$PROMPT" \
  --max-flop "$MAX_FLOP" \
  --endpoint "$ENDPOINT" \
  --via force
SESSION_EXIT=$?
echo "Session exit code: $SESSION_EXIT"
if [ "$SESSION_EXIT" -ne 0 ]; then
  echo "Session failed / did not settle. Do NOT re-run immediately — escrow may still be"
  echo "locked in the channel. Check the channel on FLOPScan, then recover with the recovery script"
  echo "di repo ini (flop-expire-force-open.mjs / flop-timeout-recover.mjs) setelah"
  echo "timeout threshold has passed. See tutorial-jalankan-sesi-voucher.md."
  exit "$SESSION_EXIT"
fi

# --- on-chain verification (do not trust CLI logs alone) ---
echo "== Waiting 60 seconds, then verifying on-chain =="
sleep 60
echo "== Vouchers after session =="
VOUCHER_AFTER="$(node "$SCRIPT_DIR/flop-voucher.mjs" "$FLOP_AGENT" 2>/dev/null | grep "$VOUCHER_ASSET" || true)"
echo "${VOUCHER_AFTER:-"(voucher not recorded / not found)"}"
echo "== Balance after session =="
node "$SCRIPT_DIR/flop-bal.mjs" "$FLOP_AGENT" 2>&1 || true
echo
echo "Done. Compare vouchers before vs after above:"
echo "- If vouchers rose ~$MAX_FLOP: session succeeded, vouchers received."
echo "- If vouchers did NOT rise: do not run another session to the same miner."
echo "  Note the miner, wait for the channel to expire, then recover the escrow."
