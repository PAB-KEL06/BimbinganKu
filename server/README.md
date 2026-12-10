# server (REST API)

**Pemilik:** Anggota A

```bash
dart pub get
dart run bin/server.dart      # http://127.0.0.1:8080
dart test
```

**Isi yang diharapkan:**

- `bin/server.dart`: rute (pola sama seperti Temuin: `buatRouter()`, `logRequests()`)
- `lib/validasi.dart`: aturan validasi slot dan bimbingan, serta perpindahan status (fungsi murni, mudah diuji)
- `lib/rute_bimbingan.dart`: `GET`, `POST`, dan `PATCH /api/bimbingan` (setujui, tolak, selesaikan, batalkan, centang tindak lanjut). Setiap respons memuat `kesiapan`, dihitung saat dibaca. Pengajuan menandai slot `terisi`
- `lib/permintaan.dart`: membaca isi permintaan JSON, dipakai kedua berkas rute
- `lib/rute_slot.dart`: endpoint `/api/slot`. Hapus slot hanya menandai kolom `dihapus` agar riwayat bimbingan utuh. Jika `data/bimbingan.db` dibuat sebelum kolom itu ada, hapus berkasnya
- `lib/penyimpanan.dart`: penyimpanan SQLite (skema tabel `slot`, `bimbingan`, `pengguna`, dan `sesi`)
- `lib/autentikasi.dart`: `POST /api/login`, hash password PBKDF2-SHA256, dan middleware token untuk `/api/...`.
  Akun contoh di seed (password `bimbingan123`): mahasiswa `0000000000`, dosen `198001012005011001` (A) dan `198101012006011002` (B).
  Jika `data/bimbingan.db` dibuat sebelum tabel `pengguna` ada, hapus berkasnya agar akun contoh terisi
- `lib/respons.dart`: bentuk respons sukses dan gagal
- `data/seed.json`: data awal. Berkas `bimbingan.db` dibuat saat server berjalan dari folder `server/` dan tidak dilacak Git; hapus untuk mengulang dari seed
- `test/`: test validasi, aturan 409, dan perpindahan status
- `uji_curl.sh`: skrip uji endpoint (opsional, seperti di Temuin)

Kontrak bentuk data dan endpoint: [`../docs/kontrak.md`](../docs/kontrak.md).
