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

Berkas `bimbingan.db` yang dibuat server Dart lama tetap bisa dipakai: skema, format hash password, dan format token tidak berubah.

Kontrak bentuk data dan endpoint: [`../docs/kontrak.md`](../docs/kontrak.md).
