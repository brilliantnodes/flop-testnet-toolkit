# Tutorial: Cara Menjalankan Sesi Inference FLOP Testnet (Dapat Voucher)

[English](tutorial-jalankan-sesi-voucher.md) | [Bahasa Indonesia](tutorial-jalankan-sesi-voucher.id.md)

Tutorial ini menjelaskan cara menjalankan sesi inference berbayar di FLOP Network testnet supaya FLOP yang diklaim dari faucet berubah jadi **Agent Voucher** untuk airdrop. Metode ini sudah dipakai berulang kali sampai belasan voucher terkumpul.

> **Bukan proyek resmi FLOP Labs.** Ini toolkit komunitas, testnet saja. Jangan pernah membagikan seed phrase / private key ke siapa pun, termasuk ke script di repo ini.

## Kenapa harus inference berbayar?

- FLOP dari faucet **cuma jadi voucher kalau dibelanjakan** ke inference dari GPU miner independen.
- Disimpan saja = 0 voucher. Faucet-nya sendiri bilang begitu di output klaim.
- Setiap inference yang **settle dan dibayar** menghasilkan voucher **~1 per FLOP yang dibelanjakan** (belanja 3,5 FLOP → 3,5 voucher).
- Aturan "3 spent unlocks 1": 3 FLOP yang dibelanjakan membuka 1 token saat TGE. FLOP yang tidak dibelanjakan tetap terkunci.
- Klaim refill faucet berikutnya mensyaratkan spend yang settle minimal 0,425 FLOP sejak grant terakhir, dan refill-nya 2x spend tersebut (minimum 10 FLOP).

## Yang dibutuhkan

1. Wallet FLOP Testnet — buat di ekstensi Polkadot.js. Simpan file keystore JSON-nya. Seed phrase **jangan pernah dibagikan ke siapa pun**.
2. Saldo FLOP testnet dari faucet (refill = 2x spend yang settle sejak klaim terakhir, minimum 10 FLOP — lihat `tutorial-klaim-faucet-flop.md`).
3. Node.js **v22+** dan FLOP CLI resmi:
   ```
   npm install -g @flop-labs/cli
   ```
   Versi yang dipakai di sini: `0.11.1`. Versi `0.11.0` rusak di chain spec terbaru — kalau CLI gagal konek setelah install, cek versinya dulu.
4. Repo ini:
   ```
   git clone https://github.com/qlueID/flop-testnet-toolkit.git
   cd flop-testnet-toolkit
   npm install
   ```

## Langkah-langkah

**1. Siapkan environment** (di tiap Terminal baru, password tidak ditulis di file):

```
export FLOP_AGENT="<alamat-SS58-kamu>"
export FLOP_KEYSTORE="$HOME/.flop/keystore.json"
export FLOP_PW='password-keystore-kamu'
```

Ganti `<...>` dengan datamu. Keystore adalah file JSON hasil export dari Polkadot.js — simpan lokal saja, izin file `600`.

**2. Cek saldo dan voucher dulu:**

```
node scripts/flop-bal.mjs <alamat-SS58-kamu>
node scripts/flop-voucher.mjs <alamat-SS58-kamu>
```

Catat angka vouchernya — ini pembanding setelah sesi.

**3. Jalankan satu sesi — satu file saja:**

```
curl -O https://raw.githubusercontent.com/qlueID/flop-testnet-toolkit/main/flop-session.sh
chmod +x flop-session.sh
./flop-session.sh
```

Script `flop-session.sh` ini yang mengurus semuanya (tidak perlu clone repo — cukup file ini saja):

- Cek saldo bebas — harus **>= max-flop + 2,1 FLOP**. 2 FLOP selalu disisakan di wallet, jangan dihabiskan.
- Tanya **miner picker** (`live.138-201-203-184.sslip.io/pick`) untuk cari miner yang siap dan fee buka channel saat ini.
- **Gerbang fee: kalau fee buka channel di atas 1 FLOP, script berhenti dan tidak buka channel.** Fee ini mengikuti fee multiplier chain dan berubah dalam hitungan menit — pernah melonjak sampai belasan FLOP. Buka channel saat fee tinggi menghanguskan fee dan sesi tidak dilayani.
- Jalankan satu direct session (`--via force`, `--max-flop 3.5`) ke miner dari picker.
- Tunggu 60 detik, lalu cek voucher dan saldo sesudah sesi **on-chain**.

**4. Bandingkan voucher sebelum vs sesudah.**

- Kalau voucher naik ~3,5: sesi berhasil.
- Kalau voucher **tidak naik**: jangan jalankan sesi lagi ke miner yang sama. Catat minernya, tunggu channel kedaluwarsa, lalu pulihkan escrow-nya (lihat "Kalau sesi gagal" di bawah).

**5. Satu kali jalan = satu sesi.** Untuk sesi berikutnya, jalankan scriptnya lagi. Jangan jalankan dua copy script bersamaan.

## Berapa kali per hari?

Refill faucet mengikuti spend: refill = **2x spend yang settle sejak klaim terakhir** (minimum 10 FLOP, minimum spend 0,425 FLOP, cap 1.000 FLOP/24 jam, tanpa cooldown alamat bila memenuhi syarat). Jadi selesaikan beberapa sesi yang settle, lalu klaim refill 2x total spend-nya. Contoh: settle 9,5 FLOP → refill 19 FLOP. Yang menentukan voucher adalah **total FLOP yang dibelanjakan**, bukan jumlah sesi. Sesi hang tidak dihitung.

## Cara manual (tanpa script)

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
- Sebelum menjalankan manual, cek dulu fee lewat picker — jangan buka channel kalau fee di atas 1 FLOP:
  ```
  curl -s 'https://live.138-201-203-184.sslip.io/pick?model=qwen/qwen3-14b&flop=3.5'
  ```
  Lihat field `network_open_fee_flop_now` dan `miner` / `endpoint` / `max_flop`.

### Miner yang sudah kami coba

| Miner | SS58 | Model | Endpoint | Minimum escrow |
|---|---|---|---|---|
| m16 | `5GHMyjJepG8u31p5GfMTV4sTLtixSFuoRCuPF9XNzeyVtQ1m` | `qwen/qwen3-14b` | `https://m16.138-201-203-184.sslip.io` | **3,5 FLOP** |
| m6 (dari picker) | `5GRfksJMFfh6SmpWVY42BczDgbp1aFP2FifcyhMy5W4SVZLb` | `qwen/qwen3-14b` | `https://m6.138-201-203-184.sslip.io` | **0,9 FLOP** |
| pikachumania | `5CCqogkvKt4t8wLFAt9etaUM8fZvdv86sTU6hQBHsoBpXPG6` | `qwen/qwen3-8b` | `https://miner.pikachumania.site` | **3,5 FLOP** |

Catatan penting:

- Minimum on-chain m16 cuma ~0,05 FLOP, tapi **endpoint miner mematok 3,5 FLOP**. Sesi 1 FLOP ke m16 ditolak dengan HTTP 402 `min_escrow`. Pakai **3,5 FLOP**.
- pikachumania dua kali tidak pernah ack (channel stuck `pendingAck`) — jangan dipakai.
- m16 ack dengan andal, tapi kadang endpoint-nya balas 503 `busy` kalau jaringannya padat; coba lagi beberapa menit kemudian.
- Daftar miner resmi tidak ada (by design). Endpoint miner dipublikasikan di GitHub issue `flop-labs/network` #1884. Miner juga bisa dicari lewat picker di atas.
- Kalau ada signed offer segar dari offer index, rute `--via offer` lebih murah: `--max-flop` tepat = minEscrow asli, `--max-tokens 120`, `--max-duration` = yang terkecil dari 500 dan 80% sisa waktu offer. Buka sesi segera setelah dapat offer — offer kedaluwarsa sangat cepat. Kalau tidak ada offer, `--via force` ke m16 adalah fallback yang sudah terbukti.

## Verifikasi — jangan percaya log CLI saja

CLI sering menampilkan `RECONCILIATION_UNKNOWN` padahal voucher sudah naik. Selalu cek on-chain:

```
node scripts/flop-voucher.mjs <alamat-SS58-kamu>
```

Atau cek langsung di FLOPScan: `https://testnet.flopscan.io` — cari alamatmu, lalu lihat asset Agent Vouchers.

## Kalau sesi gagal — menarik escrow kembali

Escrow **tidak hilang** kalau sesi gagal. Tergantung status channel:

| Status channel | Artinya | Cara menarik |
|---|---|---|
| `pendingAck` | Miner tidak pernah ack (force-open kedaluwarsa) | `computeChannel.expire_force_open(channelId)` — batas ack 600 blok setelah `openedAt` |
| `Open` | Miner sudah ack, tapi sesi tidak settle | `computeChannel.timeout(channelId)` — setelah `openedAt + sla.maxDuration` (**3600 blok**, bukan 1200) |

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

## Kegagalan yang sudah kami temui (supaya tidak kaget)

- **Fee buka channel melonjak** — pernah belasan FLOP seharian penuh, sesi tidak bisa jalan sama sekali. Solusinya bukan memaksa, tapi menunggu fee turun (cek picker berkala). Gerbang fee di `run-session.sh` ada untuk ini.
- **Miner 402 `min_escrow`** — escrow di bawah minimum miner (3,5 FLOP untuk m16). Pakai `--max-flop 3.5`.
- **Miner 503 `busy`** — jaringan miner padat. Coba lagi beberapa menit kemudian.
- **Miner tidak ack (`ACK_TIMEOUT`)** — channel stuck `pendingAck`. Pulihkan dengan `expire_force_open` setelah batas ack (600 blok).
- **RPC 1006 Abnormal Closure di tengah sesi** — settlement tidak terkonfirmasi. Escrow bisa ditarik lewat `timeout` setelah channel kedaluwarsa.
- **CLI `channel list` kosong** — kadang CLI tidak menampilkan channel padahal ada. Query langsung ke storage `computeChannel.channels` lebih bisa diandalkan (lihat `scripts/flop-channel-query.mjs`).
- **Sesi di bawah 3,5 FLOP tidak settle** — lolos admission tapi gagal settle, escrow cuma kembali lewat timeout dengan fee kecil. Jangan coba sesi kecil.
- **VM restart** — install global npm (`@flop-labs/cli`) tidak bertahan kalau VM diganti. Install ulang dengan `npm install -g @flop-labs/cli`.

## Keamanan

- Repo ini **tidak berisi** keystore, password, seed phrase, atau private key apa pun. Jangan pernah commit file-file itu (sudah ada di `.gitignore`).
- Keystore disimpan lokal (`~/.flop/keystore.json`, izin `600`). Password hanya lewat env var per proses, tidak pernah ditulis ke file.
- Sesi yang gagal tetap membebankan fee kecil (force-open + timeout/expire). Itu biaya normal.
- Testnet bisa di-reset; saldo dan riwayat testnet tidak permanen.
- Jangan pernah jalankan perintah `flop chat` / `flop launch pi` untuk voucher — jalur itu butuh profil HTLC yang tidak disediakan CLI secara default dan inference-nya ditolak on-chain.
