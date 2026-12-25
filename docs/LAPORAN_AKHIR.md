# Laporan Akhir Tugas Besar

**BimbinganKu: Aplikasi Penjadwalan dan Pencatatan Bimbingan Mahasiswa dan Dosen**

Pengembangan Aplikasi Bergerak · Kelompok 06 · S1 Sistem Informasi, Fakultas Rekayasa Industri, Universitas Telkom · 2025/2026

| NIM | Nama |
|---|---|
| 102022300304 | Arthur Budi Maharesi |
| 102022300422 | Muhammad Althaf Arrajab |
| 102022300254 | Rezka Dwi Anggoro |
| 102022300404 | Bahaa Azzikra Azhar Arma |
| 102022300312 | Muhammad Rasyadan Agung Sedayu |

Tautan repositori: <https://github.com/PAB-KEL06/BimbinganKu>

## 1. Pendahuluan

Bimbingan tugas akhir umumnya diatur lewat aplikasi pesan umum. Akibatnya jadwal bisa bertabrakan, mahasiswa tidak tahu
status pengajuannya, dan arahan dosen tidak tercatat sehingga mudah terlupa. BimbinganKu menyelesaikan masalah itu dengan
tiga hal: jadwal dibuka dalam bentuk slot, pengajuan punya status yang jelas, dan hasil bimbingan tersimpan sebagai riwayat
dengan daftar tindak lanjut.

Tujuan yang dicapai:

1. Aplikasi mobile Flutter dengan server REST API untuk mengajukan, menyetujui, dan mencatat bimbingan.
2. Jadwal bentrok dicegah oleh aturan di server.
3. Riwayat bimbingan dengan tindak lanjut yang dapat dilacak, ditambah inovasi Cek Kesiapan Bimbingan.

## 2. Hasil dibanding rancangan

Lima fitur MVP pada laporan rancangan semuanya sudah berjalan.

| No | Fitur MVP | Pengguna | Hasil |
|---|---|---|---|
| 1 | Kelola slot bimbingan; slot bentrok ditolak (409) | Dosen | Selesai |
| 2 | Ajukan bimbingan: pilih slot, topik, tautan dokumen | Mahasiswa | Selesai |
| 3 | Persetujuan: setujui atau tolak dengan alasan | Dosen | Selesai |
| 4 | Catatan hasil bimbingan, tindak lanjut yang dapat dicentang, riwayat | Keduanya | Selesai |
| 5 | Notifikasi lokal: perubahan status dan pengingat H-1 | Keduanya | Selesai |

Login dengan token Bearer (NIM atau NIP) sudah tercantum di rancangan. Pada rancangan, identitas di isi permintaan
(`dosen`, `nim`) baru dicocokkan di server dan belum diikat ke token. Pada hasil akhir, server mengambil identitas dari
token dan menolak isi permintaan yang tidak cocok dengan 403. Detailnya ada di Bagian 5.

Lingkup yang sengaja tidak dikerjakan, sesuai rancangan: obrolan, unggah berkas langsung (memakai tautan), sinkronisasi
kalender, dan notifikasi push lintas perangkat.

## 3. Inovasi: Cek Kesiapan Bimbingan

Arahan dosen sering terlupa, sehingga arahan yang sama diulang pada pertemuan berikutnya. BimbinganKu membawa tindak
lanjut bimbingan terakhir ke pengajuan berikutnya:

- **Mahasiswa**: form ajukan menampilkan kartu tindak lanjut pertemuan lalu, misalnya 1 dari 2 selesai, dan butirnya bisa dicentang di sana.
- **Dosen**: kartu permintaan memuat lencana Kesiapan, dan detail permintaan memperlihatkan butir yang sudah dan belum selesai.
- **Notifikasi**: pengingat H-1 menyebut tindak lanjut yang belum selesai.

Aturannya: bimbingan sebelumnya adalah bimbingan berstatus `selesai` terbaru antara mahasiswa dan dosen yang sama.
Server menghitung kesiapan setiap data dibaca dan tidak menyimpannya, jadi angka dosen selalu terbaru. Fitur ini
informatif: pengajuan tetap bisa dikirim walau ada butir yang belum selesai.

## 4. Arsitektur dan struktur proyek

Rincian lengkap, diagram, dan keputusan desain ada di [`SOFTWARE_ARCHITECTURE.md`](SOFTWARE_ARCHITECTURE.md). Ringkasnya:

- Aplikasi berlapis `ui` → `state` → `data`, dengan `provider` (`ChangeNotifier`), `http`, `shared_preferences`, dan `flutter_local_notifications`.
- Server Node.js 22 dengan Express 5 dan SQLite bawaan (`node:sqlite`). Satu-satunya dependensi server adalah Express.
- Struktur folder per fitur (`app/`, `data/`, `state/`, `ui/`), semua impor memakai `package:`, dan aturan `directives_ordering` aktif.

**Penyesuaian dari rancangan.** Laporan rancangan menyebut server Dart Shelf. Server akhirnya ditulis ulang dengan
Node.js dan Express. Skema database, format hash kata sandi, dan format token tidak berubah, sehingga database lama tetap
terbaca. Bagian 5.1 laporan rancangan perlu diperbarui agar sama dengan ini.

## 5. Keamanan

| Kontrol | Penerapan |
|---|---|
| Autentikasi | Token Bearer acak, berlaku 24 jam; database hanya menyimpan hash token |
| Kata sandi | PBKDF2-SHA256 dengan salt acak |
| Otorisasi | Di server: hanya dosen pemilik slot yang boleh menyetujui, menolak, dan mencatat; hanya mahasiswa pengaju yang boleh membatalkan; selain itu 403 |
| Isolasi data | Daftar bimbingan hanya memuat milik pemanggil |
| Brute force | 5 login gagal per username dalam 15 menit dijawab 429 |

Batas yang diketahui: hitungan login gagal disimpan di memori proses, sehingga hilang saat server restart dan tidak
dibagi antar proses.

## 6. Pengujian

Hasil dijalankan pada cabang `perbaikan/pecah-file-besar-store-dan-slot-dosen`.

| Bagian | Perintah | Hasil |
|---|---|---|
| Aplikasi | `flutter analyze` | Tidak ada masalah |
| Aplikasi | `flutter test` | 134 tes lolos |
| Server | `npm test` | 206 tes lolos, 0 gagal |

Cakupan penting: perpindahan status yang sah dan tidak sah, slot bentrok dan terisi (409), alasan tolak dan catatan wajib
(400), otorisasi per peran (403), login dan pembatasan percobaan, perhitungan kesiapan, notifikasi dan pengingat H-1, serta
alur gabungan mahasiswa dan dosen pada layar 360x760 dan 800x1200. Pada CI, ketiga perintah di atas dijalankan setiap push
dan pull request ke `main`.

Pengujian di perangkat nyata dan tangkapan layar notifikasi: **[isi hasil uji di HP]**.

## 7. Pemenuhan checklist Tugas Besar (P13)

| Butir | Status |
|---|---|
| Semua layar MVP ada dan bisa dinavigasi | Terpenuhi (18 layar: 12 di Figma dengan 29 varian, 6 tambahan di `docs/figma/`) |
| Tema, warna, dan font konsisten | Terpenuhi (token di `app/tema.dart`) |
| Daftar punya keadaan memuat, error, kosong | Terpenuhi pada layar daftar; dicakup tes widget |
| Form punya validasi dengan pesan jelas | Terpenuhi (form ajukan dan form slot) |
| Struktur folder per fitur; `flutter analyze` bersih | Terpenuhi |
| Minimal satu fitur memakai notifikasi lokal | Terpenuhi (status dan pengingat H-1) |
| Berjalan di HP, dicoba di layar kecil dan besar | Layar kecil dan besar teruji di tes widget; uji HP: **[isi]** |
| Aturan satu file sekitar 150 baris | **Sebagian**: `bimbingan_store.dart` 434 baris dan `kelola_slot_bimbingan.dart` 325 baris setelah dipecah; beberapa file lain 150 sampai 275 baris |

## 8. Kendala dan batasan

1. Pemberitahuan status ke mahasiswa muncul saat aplikasi memuat data, bukan secara real time, karena push lintas perangkat di luar lingkup.
2. Beberapa file masih di atas sekitar 150 baris. Pemecahan lebih lanjut `BimbinganStore` (logika mode contoh dan state dosen) mengubah konstruktor dan pemasangan provider, sehingga ditunda.
3. Sekitar 14 berkas di `lib` dan `test` belum rapi menurut `dart format`; tidak memengaruhi fungsi.
4. Unggah berkas diganti tautan dokumen.

## 9. Pembagian tugas

| Peran | Tanggung jawab |
|---|---|
| A | Server: endpoint, validasi, kesiapan, autentikasi, tes backend |
| B | Model, `BimbinganStore`, `SlotStore`, service HTTP |
| C | Layar mahasiswa: form ajukan, detail, riwayat |
| D | Layar dosen: permintaan, detail permintaan, kelola slot, catatan |
| E | Tema, komponen bersama, `Pengaturan`, notifikasi lokal dan pengawasnya |

Pemetaan nama anggota ke peran: **[isi sesuai tim]**.

## 10. Penutup

BimbinganKu memenuhi lima fitur MVP, login berbasis token dengan otorisasi yang diikat ke token, dan inovasi Cek Kesiapan Bimbingan. Seluruh
tes otomatis lolos. Yang tersisa sebelum pengumpulan adalah pengujian di HP beserta tangkapan layar notifikasi, pengisian
tautan repositori dan pemetaan peran, pembaruan Bagian 5.1 laporan rancangan, dan, bila ingin memenuhi aturan ukuran file
sepenuhnya, pemecahan lanjutan pada dua file terbesar.

## Lampiran

- Desain Figma dan wireframe: [`docs/figma/`](figma/)
- Kontrak data dan API: [`kontrak.md`](kontrak.md)
- Arsitektur: [`SOFTWARE_ARCHITECTURE.md`](SOFTWARE_ARCHITECTURE.md)
- Cara menjalankan: [`../README.md`](../README.md) dan [`../server/README.md`](../server/README.md)
