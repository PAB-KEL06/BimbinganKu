# server (REST API)

**Pemilik:** Anggota A

Node.js 22.13 atau lebih baru, Express 5, SQLite lewat `node:sqlite` bawaan Node. Satu-satunya dependensi adalah Express.

```bash
npm install
npm start          # http://127.0.0.1:8080 (ubah dengan variabel PORT); jalankan dari folder server/
npm test
```

**Isi:**

- `src/server.js`: titik masuk. Membuka `data/bimbingan.db` (seed dari `data/seed.json` saat tabel `slot` kosong, tanggal slot digeser mulai besok) dan menyalakan server
- `src/konfigurasi.js`: membaca dan memeriksa variabel lingkungan (lihat "Hosting")
- `src/akun.js`: menyamakan tabel `pengguna` dengan `BIMBINGAN_AKUN`
- `src/app.js`: `buatApp(db)` merakit Express: pemeriksaan token, pembaca isi, rute, dan penanganan 404 dan galat
- `src/validasi.js`: aturan validasi slot dan bimbingan, serta perpindahan status (fungsi murni, mudah diuji)
- `src/rute_bimbingan.js`: `GET`, `POST`, dan `PATCH /api/bimbingan` (setujui, tolak, selesaikan, batalkan, centang tindak lanjut). Setiap respons memuat `kesiapan`, dihitung saat dibaca. Pengajuan menandai slot `terisi`
- `src/permintaan.js`: membaca isi permintaan JSON, parameter kueri, dan id dari jalur
- `src/rute_slot.js`: endpoint `/api/slot`. Hapus slot hanya menandai kolom `dihapus` agar riwayat bimbingan utuh. Jika `data/bimbingan.db` dibuat sebelum kolom itu ada, hapus berkasnya
- `src/penyimpanan.js`: penyimpanan SQLite (skema tabel `slot`, `bimbingan`, `pengguna`, dan `sesi`)
- `src/autentikasi.js`: `POST /api/login`, hash password PBKDF2-SHA256, dan middleware token untuk `/api/...`.
  Akun contoh di seed (password `bimbingan123`): mahasiswa `0000000000`, dosen `198001012005011001` (A) dan `198101012006011002` (B).
  Jika `data/bimbingan.db` dibuat sebelum tabel `pengguna` ada, hapus berkasnya agar akun contoh terisi
- `src/respons.js`: bentuk respons sukses dan gagal
- `data/seed.json`: data awal. Berkas `bimbingan.db` dibuat saat server berjalan dari folder `server/` dan tidak dilacak Git; hapus untuk mengulang dari seed
- `test/`: tes `node:test` (`npm test`) untuk validasi, aturan 409, perpindahan status, dan login. Tiap tes menyalakan server di port bebas dengan database memori

Berkas `bimbingan.db` yang dibuat server Dart lama tetap bisa dipakai: kolom baru ditambahkan otomatis, format hash password dan format token tidak berubah.

## Hosting

| Variabel | Isi |
|---|---|
| `PORT` | Port server, bawaan `8080`. Railway mengisinya sendiri |
| `BIMBINGAN_DB` | Lokasi berkas SQLite, bawaan `data/bimbingan.db`. Di hosting harus berada di penyimpanan tetap |
| `BIMBINGAN_AKUN` | Daftar akun dalam JSON. Jika diisi, akun demo dan data contoh tidak dipakai, dan `BIMBINGAN_DB` wajib diisi |

Di Railway, server menolak menyala jika `BIMBINGAN_AKUN` atau `BIMBINGAN_DB` belum diisi, karena kata sandi akun demo tertulis di repo publik.

Contoh bentuk `BIMBINGAN_AKUN` (ganti semua nilainya, password minimal 8 karakter):

```json
[
  {"username": "NIM", "nama": "Nama mahasiswa", "peran": "mahasiswa", "password": "GANTI"},
  {"username": "NIP", "nama": "Nama dosen", "peran": "dosen", "password": "GANTI"}
]
```

Daftar ini dibaca setiap server menyala dan menjadi satu-satunya sumber akun:

- Akun yang dihapus dari daftar tidak bisa masuk lagi. Riwayat bimbingannya tetap ada, tetapi slotnya tidak lagi ditawarkan.
- Slot dan catatan bimbingan mengikuti NIP dosen (`username`), bukan namanya: dosen lain yang bernama sama tidak mendapat aksesnya, dan mengganti NIP berarti membuat akun baru tanpa slot lama. Mendaftarkan lagi NIP yang sama mengembalikan aksesnya.
- Database lama yang belum mencatat NIP dilengkapi otomatis sekali. Slot dari dosen yang akunnya sudah dihapus sebelum itu tidak punya pemilik, dan jumlahnya ditulis di log. Untuk memulihkannya, jalankan `UPDATE slot SET nip = 'NIP' WHERE nip IS NULL AND dosen = 'Nama dosen'` di database.
- Mahasiswa yang masih punya pengajuan ke dosen yang dihapus perlu membatalkannya sebelum mengajukan ke dosen lain.
- Mengganti `password`, `peran`, atau `nama` dosen mencabut sesi lama akun itu.
- Jangan menyimpan isi variabel ini di Git, tiket, atau obrolan.

### Langkah di Railway

1. Buat proyek dari repo GitHub ini, lalu isi **Root Directory** layanan dengan `/server`.
2. Tambahkan volume dengan mount path `/data`.
3. Di **Variables**, isi `BIMBINGAN_DB` dengan `/data/bimbingan.db`, lalu isi `BIMBINGAN_AKUN`.
4. Deploy, lalu buat domain publik di **Settings > Networking**.
5. Buka domainnya. Server siap jika menjawab `{"data":{"pesan":"BimbinganKu API berjalan", ...}}`.
6. Buat APK dengan alamat itu, dari folder `bimbingan_ku/`:

```bash
flutter build apk --release --dart-define=BIMBINGAN_API_URL=https://NAMA.up.railway.app
```

APK rilis selalu memakai HTTPS. Untuk demo dengan server HTTP di jaringan lokal, buat APK dengan `--debug`.

Login yang gagal 30 kali dalam 15 menit dari satu alamat IP dijawab 429, di samping batas 5 kali per username.

Kontrak bentuk data dan endpoint: [`../docs/kontrak.md`](../docs/kontrak.md).
