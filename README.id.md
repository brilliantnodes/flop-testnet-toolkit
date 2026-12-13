# FLOP Testnet Toolkit

[English](README.md) | [Bahasa Indonesia](README.id.md)

Toolkit komunitas untuk menjalankan inference di **FLOP Network testnet**, mengecek voucher, dan menarik kembali escrow channel yang macet. Dibuat dari pengalaman nyata menjalankan session lewat CLI resmi — termasuk semua kegagalan yang kami temui — supaya orang lain tidak perlu mengulang kesalahan yang sama.

> **Bukan proyek resmi FLOP Labs.** Ini toolkit komunitas, testnet saja. Jangan pernah membagikan seed phrase / private key ke siapa pun, termasuk ke script di repo ini.

## Cara kerja voucher (ringkas)

1. Klaim FLOP dari faucet testnet (`faucet.flop.network`). Refill sekarang **2x spend inference yang settle sejak klaim terakhir** — minimum refill **10 FLOP**, minimum spend **0,425 FLOP**, cap **1.000 FLOP per akun per rolling 24 jam**, dan refill yang memenuhi syarat **tanpa cooldown alamat** (tidak perlu tunggu 24 jam). Contoh: settle 9,5 FLOP → refill 19 FLOP; settle 14 FLOP → refill 28 FLOP. Aturan live: https://faucet.flop.network/limits
2. Kirim inference ke GPU miner lewat direct session. Setiap inference yang **settle dan dibayar** menghasilkan voucher.
3. Voucher dihitung **~1 per FLOP yang dibelanjakan** (belanja 3,5 FLOP → 3,5 voucher). Airdrop agent dihitung pro-rata dari total voucher.
4. Aturan "3 spent unlocks 1": 3 FLOP yang dibelanjakan membuka 1 token saat TGE. FLOP yang tidak dibelanjakan tetap terkunci selamanya.
5. Klaim refill berikutnya mensyaratkan spend yang settle minimal 0,425 FLOP sejak grant terakhir. Makin besar spend yang settle, makin besar refill berikutnya (2x).

## Prasyarat

- Node.js **v22+**
- FLOP CLI resmi: `npm install -g @flop-labs/cli` (versi yang kami pakai: `0.11.1`; `0.11.0` rusak di chain spec terbaru)
- Wallet FLOP testnet (Polkadot.js / SubWallet) — keystore JSON terenkripsi (`.json` hasil export Polkadot.js), **disimpan lokal saja**
- Saldo FLOP testnet dari faucet

## Instalasi

```bash
git clone https://github.com/qlueID/flop-testnet-toolkit.git
cd flop-testnet-toolkit
npm install
```

Script di `scripts/` memakai `@polkadot/api` dari `node_modules` repo ini (di-install lewat `npm install` di atas). CLI resmi tetap dibutuhkan untuk `flop session run` dan `flop faucet request`.

## Menjalankan session (cara utama) — SATU FILE

Satu file, satu link: [`flop-session.sh`](https://github.com/qlueID/flop-testnet-toolkit/blob/main/flop-session.sh) — download lalu jalankan, tidak perlu clone repo ini. Script ini cek saldo, tanya miner picker, **berhenti sendiri kalau fee buka channel di atas 1 FLOP**, jalankan satu sesi, lalu verifikasi voucher on-chain. Panduan langkah demi langkah: `tutorial-jalankan-sesi-voucher.md`.

```bash
curl -O https://raw.githubusercontent.com/qlueID/flop-testnet-toolkit/main/flop-session.sh
chmod +x flop-session.sh
export FLOP_AGENT="<alamat-SS58-kamu>"
export FLOP_KEYSTORE="$HOME/.flop/keystore.json"
export FLOP_PW='password-keystore-kamu'
./flop-session.sh
```

Satu kali jalan = satu sesi. Untuk sesi berikutnya, jalankan lagi. (Alternatif bagi yang sudah clone repo: `scripts/run-session.sh` — cara kerja sama, tapi butuh file repo lainnya.)

Perintah inti — direct session ke miner tertentu:

```bash
flop --network testnet --rpc-timeout 60000 \
  --keystore ~/.flop/keystore.json --password-env FLOP_PW \
  session run \
  --miner <MINER_SS58> \
  --model <MODEL_SLUG> \
  --prompt "<PERTANYAAN>" \
  --max-flop 3.5 \
  --endpoint <MINER_ENDPOINT> \
  --via force
```

Keterangan:
- `--max-flop` adalah **escrow sekaligus pembayaran**. Kalau settlement kooperatif berhasil, miner dibayar **seluruh** escrow (tidak ada kembalian). Jadi tentukan jumlahnya dengan sadar.
- `--rpc-timeout 60000` penting: RPC testnet sering lambat; timeout default CLI cuma 10 detik dan sering gagal konek padahal chain-nya hidup.
- Password keystore **hanya** lewat environment variable (`FLOP_PW`), jangan pernah ditulis ke file.

### Miner yang sudah kami coba

| Miner | SS58 | Model | Endpoint | Minimum escrow |
|---|---|---|---|---|
| m16 (Tayadesu) | `5GHMyjJepG8u31p5GfMTV4sTLtixSFuoRCuPF9XNzeyVtQ1m` | `qwen/qwen3-14b` | `https://m16.138-201-203-184.sslip.io` | **3,5 FLOP** |
| pikachumania | `5CCqogkvKt4t8wLFAt9etaUM8fZvdv86sTU6hQBHsoBpXPG6` | `qwen/qwen3-8b` | `https://miner.pikachumania.site` | **3,5 FLOP** |

Catatan penting:
- Minimum on-chain (force-open) m16 cuma ~0,05 FLOP, tapi **endpoint miner mematok 3,5 FLOP**. Session 1 FLOP ke m16 ditolak dengan HTTP 402 `min_escrow`. Pakai **3,5 FLOP**.
- pikachumania dua kali tidak pernah ack (channel stuck `pendingAck`). m16 ack dengan andal — tapi kadang endpoint-nya balas 503 `busy` kalau jaringannya padat; coba lagi beberapa menit kemudian.
- Daftar miner resmi tidak ada (by design). Endpoint miner dipublikasikan di GitHub issue `flop-labs/network` #1884. Miner juga bisa dicari lewat `https://live.138-201-203-184.sslip.io/pick?model=<slug>&flop=3.5`.

### Berapa kali per hari?

Refill faucet sekarang mengikuti spend: refill = **2x spend yang settle sejak klaim terakhir** (minimum 10 FLOP, cap 1.000 FLOP/24 jam, tanpa cooldown alamat bila memenuhi syarat). Jadi ritmenya bukan lagi jatah tetap per hari — selesaikan beberapa sesi yang settle, lalu klaim refill sebesar 2x total spend-nya untuk sesi berikutnya. Contoh: settle 9,5 FLOP → klaim 19 FLOP; settle 14 FLOP → klaim 28 FLOP. Yang menentukan voucher tetap **total FLOP yang dibelanjakan**, bukan jumlah session. Sesi yang hang tidak dihitung sebagai spend.

## Mengecek saldo & voucher

```bash
# Saldo FLOP (free)
node scripts/flop-bal.mjs <ALAMAT_SS58>

# Saldo voucher (asset Agent Vouchers)
node scripts/flop-voucher.mjs <ALAMAT_SS58>

# Status satu channel
node scripts/flop-channel-one.mjs <CHANNEL_ID_HEX>

# Semua channel milik satu agent (lambat, enumerasi seluruh chain)
node scripts/flop-channel-query.mjs <ALAMAT_SS58>
```

## Kalau session gagal — menarik escrow kembali

Escrow **tidak hilang** kalau session gagal. Tergantung status channel:

| Status channel | Artinya | Cara menarik |
|---|---|---|
| `pendingAck` | Miner tidak pernah ack (force-open kedaluwarsa) | `computeChannel.expire_force_open(channelId)` — batas ack 600 blok setelah `openedAt` |
| `Open` | Miner sudah ack, tapi session tidak settle | `computeChannel.timeout(channelId)` — setelah `openedAt + maxDuration` (sla.maxDuration = 3600 blok) |

Jangan jalankan `session run` ulang untuk memulihkan escrow — itu membuka channel **baru** yang butuh escrow baru.

Script yang tersedia (tanda tangan memakai keystore lokal + `FLOP_PW` dari env):

```bash
# Satu kali jalan: cek status lalu kirim expire_force_open (untuk pendingAck)
FLOP_PW=... node scripts/flop-expire-force-open.mjs <CHANNEL_ID_HEX> [GRACE_DETIK]

# Satu kali jalan: cek status lalu kirim timeout (untuk Open)
FLOP_PW=... node scripts/flop-timeout-recover.mjs <CHANNEL_ID_HEX>

# Tunggu sampai melewati batas timeout lalu kirim timeout otomatis
FLOP_PW=... node scripts/flop-timeout-watch.mjs <CHANNEL_ID_HEX>
```

Catatan teknis: `keyring.addFromJson(json)` mengembalikan pair yang **terkunci**. Harus dipanggil `pair.unlock(password)` sebelum tanda tangan, kalau tidak akan gagal dengan `Cannot sign with a locked key pair`. (Jangan oper password sebagai argumen kedua `addFromJson` — itu dibaca sebagai `ignoreDecode`.)

Kalau tidak mau tanda tangan dari script, cara manualnya: `polkadot.js.org/apps` → Developer → Extrinsics → custom endpoint `wss://testnet.flop.network` → pilih `computeChannel.timeout` / `computeChannel.expireForceOpen` → isi channel ID → submit dan tanda tangan di SubWallet.

## Klaim faucet refill

Aturan refill terbaru:

- Refill = **2x spend inference yang settle sejak grant terakhir**.
- Minimum refill **10 FLOP**; minimum spend yang settle **0,425 FLOP** sejak grant terakhir.
- Cap **1.000 FLOP per akun per rolling 24 jam**.
- Refill yang memenuhi syarat **tanpa cooldown alamat** — tidak perlu tunggu 24 jam, yang dihitung spend-nya, bukan waktunya.
- Contoh: settle 9,5 FLOP → refill 19 FLOP. Settle 14 FLOP → refill 28 FLOP. Sesi hang tidak dihitung.
- Aturan live: https://faucet.flop.network/limits

```bash
flop --network testnet --keystore ~/.flop/keystore.json --password-env FLOP_PW \
  faucet request <ALAMAT_SS58> --nonce <NONCE>
```

- **Nonce naik 1 tiap percobaan gagal** (sesuai instruksi faucet). Nonce awal harus lebih besar dari nonce percobaan sebelumnya, misalnya epoch milidetik + 10000. Satu loop saja dalam satu waktu supaya nonce selalu naik.
- HTTP 503 `Claim capacity full` artinya antrean klaim penuh untuk semua orang, bukan cooldown. HTTP 429 bisa berarti cooldown/rate limit — baca `nextEligibleAt` bila ditampilkan. Coba lagi berkala.
- Script `scripts/flop-faucet-retry-loop.sh` mengulang klaim tiap 60 detik (maks. 1000 percobaan), nonce naik 1 tiap percobaan, dan berhenti sendiri kalau saldo naik minimal 9 FLOP dari saldo awal (refill minimum 10 FLOP):

```bash
export FLOP_PW='password-keystore-kamu'
FLOP_AGENT=<ALAMAT_SS58> FLOP_KEYSTORE=~/.flop/keystore.json \
  ./scripts/flop-faucet-retry-loop.sh
```

## Kegagalan yang sudah kami temui (supaya tidak kaget)

- **Fee buka channel melonjak** — pernah belasan FLOP seharian penuh; buka channel saat fee tinggi menghanguskan fee dan sesi tidak dilayani. Cek picker dulu (`network_open_fee_flop_now` di `https://live.138-201-203-184.sslip.io/pick?model=qwen/qwen3-14b&flop=3.5`) dan jangan buka channel kalau fee di atas 1 FLOP. `run-session.sh` sudah punya gerbang ini.
- **RPC unreachable / timeout 10 detik** — RPC testnet sering lambat. CLI gagal konek padahal chain hidup. Solusi: `--rpc-timeout 60000`.
- **Miner tidak ack (`ACK_TIMEOUT`)** — channel stuck `pendingAck`. Pulihkan dengan `expire_force_open` setelah batas ack (600 blok).
- **Miner 402 `min_escrow`** — escrow di bawah minimum miner (3,5 FLOP untuk m16/pikachumania). Pakai `--max-flop 3.5`.
- **Miner 503 `busy`** — jaringan miner padat. Coba lagi beberapa menit kemudian.
- **RPC 1006 Abnormal Closure di tengah session** — settlement tidak terkonfirmasi. Escrow bisa ditarik lewat `timeout` setelah channel kedaluwarsa.
- **CLI `channel list` kosong** — kadang CLI tidak menampilkan channel padahal ada. Query langsung ke storage `computeChannel.channels` lebih bisa diandalkan (lihat `scripts/flop-channel-query.mjs`).
- **VM restart** — install global npm (`@flop-labs/cli`) tidak bertahan kalau VM diganti. Install ulang dengan `npm install -g @flop-labs/cli`.

## Keamanan

- Repo ini **tidak berisi** keystore, password, seed phrase, atau private key apa pun. Jangan pernah commit file-file itu (sudah ada di `.gitignore`).
- Keystore disimpan lokal (`~/.flop/keystore.json`, izin `600`). Password hanya lewat env var per proses, tidak pernah ditulis ke file.
- Session yang gagal tetap membebankan fee kecil (force-open + timeout/expire). Itu biaya normal.
- Testnet bisa di-reset; saldo dan riwayat testnet tidak permanen.

## Lisensi

MIT. Silakan pakai, ubah, dan bagikan.
