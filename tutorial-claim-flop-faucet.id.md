# Tutorial: Cara Klaim Faucet FLOP Testnet (Refill 2x Spend)

[English](tutorial-claim-flop-faucet.md) | [Bahasa Indonesia](tutorial-claim-flop-faucet.id.md)

Tutorial ini menjelaskan cara klaim faucet FLOP Testnet lewat Terminal, dengan script loop retry otomatis.

## Aturan refill terbaru

- Refill = **2x spend inference yang settle sejak grant terakhir**.
- Minimum refill **10 FLOP**.
- Minimum spend yang settle **0,425 FLOP** sejak grant terakhir.
- Cap **1.000 FLOP per akun per rolling 24 jam**.
- Refill yang memenuhi syarat **tanpa cooldown alamat** — tidak perlu tunggu 24 jam. Yang dihitung spend-nya, bukan waktunya.
- Contoh: settle 9,5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP.
- Sesi yang hang tidak dihitung sebagai spend. Hanya sesi yang settle dan dibayar.
- Aturan live bisa dicek di https://faucet.flop.network/limits

Artinya, urutannya sekarang: klaim → belanjakan ke inference yang settle → klaim lagi sebesar 2x spend tersebut → ulangi.

## Kenapa klaimnya sering gagal?

Faucet FLOP membatasi klaim per IP dan antreannya terbatas. Kalau klaim dari IP yang dipakai banyak orang (VPS / server bersama), yang didapat cuma:

- **429** — kena cooldown / rate limit. Baca `nextEligibleAt` bila ditampilkan.
- **503** — antrean klaim penuh (`Claim capacity full`). Ini antrean penuh untuk semua orang, bukan cooldown alamatmu.

Kuncinya: **klaim dari IP sendiri** — laptop + wifi rumah/kafe. Jangan pakai VPN.

## Yang dibutuhkan

1. Wallet FLOP Testnet — buat di ekstensi Polkadot.js. Simpan file keystore JSON-nya. Seed phrase **jangan pernah dibagikan ke siapa pun**.
2. FLOP CLI — install dengan Node.js:
   ```
   npm install -g @flop-labs/cli
   ```
3. Script loop retry otomatis (di bawah), atau `scripts/flop-faucet-retry-loop.sh` dari repo ini.
4. Spend yang settle minimal 0,425 FLOP sejak grant terakhir, supaya refill bisa diklaim.

## Langkah-langkah

**1. Simpan script loop ini** sebagai `flop-faucet-loop-laptop.sh` (ganti `<...>` dengan datamu):

```bash
#!/bin/bash
ADDR="<alamat-SS58-kamu>"
KEYSTORE="$HOME/Downloads/<file-keystore-kamu>.json"
MAX_ATTEMPTS=${FLOP_RETRY_MAX:-1000}
INTERVAL=${FLOP_RETRY_INTERVAL:-60}
NONCE=${FLOP_NONCE:-$(( $(date +%s) * 1000 + 10000 ))}

read_balance() {
  flop --network testnet --rpc-timeout 60000 balance --json "$ADDR" 2>/dev/null \
    | node -e "let s=''; process.stdin.on('data', d => s += d).on('end', () => { try { console.log(JSON.parse(s).free / 1e18); } catch (e) { process.exit(1); } });" 2>/dev/null
}

START_BAL="$(read_balance)"
echo "Saldo awal: ${START_BAL:-tidak terbaca} FLOP"
if [ -n "$START_BAL" ]; then
  STOP_AT="$(awk -v b="$START_BAL" 'BEGIN{print b+9}')"
  echo "Auto-stop aktif: loop berhenti sendiri kalau saldo >= $STOP_AT FLOP (awal + 9; refill minimum 10)."
else
  echo "PERINGATAN: saldo awal tidak terbaca — auto-stop nonaktif, berhenti manual dengan Ctrl+C."
fi

for i in $(seq 1 $MAX_ATTEMPTS); do
  echo "=== PERCOBAAN $i/$MAX_ATTEMPTS ($(date '+%H:%M:%S')) nonce=$NONCE ==="
  OUT=$(flop --network testnet --keystore "$KEYSTORE" --password-env FLOP_PW faucet request "$ADDR" --nonce "$NONCE" 2>&1)
  echo "$OUT" | grep -v "RPC-CORE\|subscribeRuntimeVersion\|API/INIT"
  if ! echo "$OUT" | grep -qi "failed\|error"; then
    echo ">>> KEMUNGKINAN BERHASIL — cek saldo:"
    flop --network testnet balance "$ADDR" 2>/dev/null | tail -3
  fi
  if [ -n "$START_BAL" ]; then
    NOW_BAL="$(read_balance)"
    if [ -n "$NOW_BAL" ] && awk -v n="$NOW_BAL" -v s="$STOP_AT" 'BEGIN{exit !(n>=s)}'; then
      echo ">>> REFILL MASUK. Saldo $START_BAL -> $NOW_BAL FLOP. Loop berhenti."
      exit 0
    fi
  fi
  NONCE=$((NONCE + 1))
  if [ "$i" -lt "$MAX_ATTEMPTS" ]; then
    echo "Belum. Tunggu ${INTERVAL} detik (nonce berikutnya $NONCE)..."
    sleep $INTERVAL
  fi
done
```

**2. Buat script bisa dijalankan:**

```
chmod +x flop-faucet-loop-laptop.sh
```

**3. Export password keystore** (di tiap Terminal baru, password tidak ditulis di file):

```
export FLOP_PW='password-keystore-kamu'
```

**4. Jalankan loop** (1 percobaan per menit, maks 1000 percobaan). Nonce awal dihitung otomatis dari waktu saat ini (epoch milidetik + 10000), lalu naik 1 tiap percobaan gagal:

```
FLOP_RETRY_INTERVAL=60 FLOP_RETRY_MAX=1000 ./flop-faucet-loop-laptop.sh
```

Satu perintah gabungan (tempel di Terminal, ganti passwordnya, baru Enter):

```
cd ~/Downloads && chmod +x flop-faucet-loop-laptop.sh && export FLOP_PW='GANTI_PASSWORD_DI_SINI' && NONCE=$(( $(date +%s) * 1000 + 10000 )) && FLOP_NONCE=$NONCE FLOP_RETRY_INTERVAL=60 FLOP_RETRY_MAX=1000 ./flop-faucet-loop-laptop.sh
```

**5. Biarkan Terminal terbuka dan laptop tetap nyala** — colok charger, dan kalau mau jalankan juga `caffeinate -i` supaya laptop tidak tidur. Jangan tutup Terminal.

**6. Tunggu sampai refill masuk.** Script berhenti sendiri kalau saldo naik minimal 9 FLOP dari saldo awal (refill minimum 10 FLOP). Kalau saldo sudah naik tapi loop belum berhenti, tekan **Ctrl+C**.

## Tanda berhasil

- Saldo naik sebesar refill-nya: minimum 10 FLOP, atau 2x spend yang settle sejak grant terakhir. Contoh settle 9,5 FLOP → saldo naik 19 FLOP.
- Cek saldo manual:
  ```
  flop --network testnet balance <alamat-SS58-kamu>
  ```
- Satu loop saja yang jalan dalam satu waktu (nonce harus selalu naik).

## Setelah dapat refill: jangan cuma disimpan

FLOP testnet **cuma jadi voucher kalau dibelanjakan ke inference** dari miner independen. Disimpan saja = 0 voucher, 0 reward. Faucet-nya sendiri bilang begitu di output klaim.

## Klaim berikutnya

Tidak perlu tunggu 24 jam. Klaim berikutnya bisa dilakukan begitu ada spend yang settle minimal 0,425 FLOP sejak grant terakhir, dan refill-nya 2x spend tersebut (minimum 10 FLOP, cap 1.000 FLOP per rolling 24 jam).

Contoh ritme:
1. Klaim refill.
2. Jalankan beberapa sesi inference sampai settle, misalnya total 9,5 FLOP.
3. Klaim lagi → refill 19 FLOP.
4. Belanjakan lagi, klaim lagi sebesar 2x spend berikutnya.

## Catatan penting

- Ini testnet — FLOP-nya tidak ada nilai uang. Voucher dicatat untuk airdrop. Cek jadwal campaign yang berlaku di pengumuman resmi.
- Siap-siap gagal berkali-kali: 503 dan 429 itu normal, bukan berarti caranya salah. Tiap percobaan gagal, nonce naik 1 (sesuai instruksi faucet).
- Satu loop dalam satu waktu. Jangan jalankan loop dari dua tempat sekaligus.
- Jangan pernah bagikan seed phrase / private key / password keystore ke siapa pun, termasuk ke bot atau orang yang mengaku support.

---

## Versi thread X

**1/** Update aturan faucet FLOP Testnet — refill sekarang 2x spend yang settle 🧵

**2/** Dulu tetap 10 FLOP/24 jam. Sekarang refill = 2x spend inference yang settle sejak klaim terakhir. Min. refill 10, min. spend 0,425, cap 1.000/24 jam, tanpa cooldown alamat bila memenuhi syarat.

**3/** Contoh: settle 9,5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP. Sesi hang tidak dihitung, hanya yang settle.

**4/** Kenapa klaim sering gagal? Faucet membatasi per IP dan antreannya terbatas. Klaim dari IP shared/VPS = 429/503. Kuncinya: klaim dari IP sendiri — laptop + wifi rumah.

**5/** Siapkan: ① Wallet FLOP Testnet (Polkadot.js, simpan keystore JSON, seed phrase jangan dibagikan) ② FLOP CLI: npm install -g @flop-labs/cli ③ Script loop retry di tutorial ini.

**6/** Jalankan loop-nya 1x per menit, nonce naik 1 tiap percobaan gagal. Biarkan Terminal terbuka, laptop tetap nyala. Script berhenti sendiri kalau saldo naik minimal 9 FLOP (refill min. 10).

**7/** Setelah refill masuk, JANGAN cuma disimpan. FLOP testnet cuma jadi voucher kalau dibelanjakan ke inference miner. Disimpan doang = 0 voucher.

**8/** Klaim berikutnya tidak perlu tunggu 24 jam — cukup ada spend settle min. 0,425 FLOP sejak grant terakhir, refill-nya 2x spend itu. Ini testnet ya — FLOP-nya tidak ada nilai uang. Semoga berhasil!
