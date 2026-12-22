# Threat model quick (API), terbatas pada diff yang belum di-commit

Ini analisis quick pada diff, bukan enam tahap mendalam. Tidak dijalankan: metode bernama, tinjauan mendalam, pembacaan sisa aplikasi Flutter, `bimbingan.db`, dan konfigurasi deployment. Status laporan: partial.

## Inspection coverage
Dibaca penuh: `server/src/{rute_slot,autentikasi,penyimpanan,validasi,rute_bimbingan,app}.js` dan `bimbingan_ku/lib/ui/form/form_ajukan.dart` (revisi 3b014f8 plus perubahan belum di-commit). Tidak dibaca: sisa `bimbingan_ku/lib`, `bimbingan.db`, deployment. Bukti dibaca segar pada run ini.

## Temuan
| ID | Skenario | Status |
|---|---|---|
| T-001 | Draf perbaikan membuat ulang akun seed berkata sandi publik (`bimbingan123`, ada di README) pada database yang tabel penggunanya kosong. | Selesai: draf dibatalkan, `penyimpanan.js` kembali ke HEAD. |
| T-002 | Dosen pemilik mengubah tanggal/lokasi slot yang sudah punya bimbingan, termasuk yang `selesai`, sehingga riwayat berubah. | Selesai: PUT dijawab 409; tes merah lalu hijau (208 lolos). |
| T-003 | Dua dosen bernama sama saling dianggap pemilik slot, karena `sebagaiDosen` mencocokkan nama dan `pengguna.nama` tidak UNIQUE. | Terbuka, keyakinan rendah (G1: data nyata belum diperiksa). |

## Perlindungan yang teramati
Pemeriksaan pemilik slot jalan sebelum pemeriksaan 409. Cek dan tulis sinkron, tanpa celah balapan. Galat klien yang tak terduga hanya menampilkan pesan umum tanpa membocorkan isi.

## Usulan (belum diterapkan)
TR-001: kepemilikan memakai `pengguna.id` atau `username`, bukan nama tampilan. Alternatif: UNIQUE pada nama dosen. Verifikasi V-002 `not_run`. Keputusan D-001 menunggu pemilik; tidak ada pemilik atau tanggal yang diisi.

## Batas analisis
Risiko tidak diberi peringkat (tanpa rubrik). Tidak ada klaim jaminan keamanan. Paket secure-coding tidak tersedia (G2).
