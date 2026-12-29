# BimbinganKu

Aplikasi mobile untuk menjadwalkan dan mencatat bimbingan antara mahasiswa tingkat akhir dan dosen pembimbing.

Tugas Besar **Pengembangan Aplikasi Bergerak (PAB)** · Kelompok 06 · S1 Sistem Informasi, Telkom University.

## Masalah

Bimbingan tugas akhir umumnya diatur lewat chat pribadi. Jadwal bertabrakan, mahasiswa tidak tahu status pengajuannya,
dan arahan hasil bimbingan tidak tercatat sehingga mudah terlupa.

| Pengguna | Kebutuhan |
|---|---|
| Mahasiswa tingkat akhir | Mengajukan jadwal, mengetahui status, mengingat arahan dosen |
| Dosen pembimbing | Membuka slot, menyetujui atau menolak, mencatat hasil bimbingan |

## Fitur

| Fitur | Pengguna | Status |
|---|---|---|
| Login dengan NIM atau NIP, token Bearer | Keduanya | Selesai |
| Ajukan bimbingan: pilih slot, isi topik dan tautan dokumen | Mahasiswa | Selesai |
| Beranda, detail, pembatalan, riwayat | Mahasiswa | Selesai |
| Catatan hasil bimbingan dan tindak lanjut yang dapat dicentang | Keduanya | Selesai |
| Notifikasi lokal untuk perubahan status dan pengingat H-1, bisa dimatikan di Profil | Keduanya | Selesai |
| Kelola slot bimbingan; slot bentrok ditolak server (409) | Dosen | Selesai |
| Persetujuan: setujui atau tolak dengan alasan | Dosen | Selesai |
| Logbook: rekap otomatis bimbingan yang selesai, ekspor PDF (SCRUM-41) | Mahasiswa | Selesai |
| Daftar semua tindak lanjut dari seluruh bimbingan (SCRUM-42) | Mahasiswa | Selesai |
| Riwayat dosen dengan perkembangan per mahasiswa (SCRUM-43) | Dosen | Selesai |
| Profil sesuai akun login: identitas (NIM atau NIP), sakelar notifikasi, keluar | Keduanya | Selesai |

Fitur pembeda: catatan hasil bimbingan dengan daftar tindak lanjut, sehingga riwayat menjadi "ingatan" progres tugas akhir.
Di luar lingkup: obrolan, unggah berkas langsung, sinkronisasi kalender, notifikasi push lintas perangkat.

## Tampilan

Desain mencakup 18 layar. Layar 01 sampai 12 dibuat di Figma (29 varian status); gambarnya diekspor dari frame prototype
dan tersimpan di [`docs/figma/`](docs/figma/).
Layar 13 sampai 18 dibuat di luar Figma, lihat [Layar tambahan](#layar-tambahan).

### Mahasiswa

<table>
  <tr>
    <td align="center"><img src="docs/figma/01_beranda_mahasiswa.png" width="220" alt="Beranda mahasiswa"><br><sub>01 Beranda</sub></td>
    <td align="center"><img src="docs/figma/02_form_ajukan.png" width="220" alt="Form ajukan bimbingan"><br><sub>02 Form ajukan</sub></td>
    <td align="center"><img src="docs/figma/03_detail_bimbingan.png" width="220" alt="Detail bimbingan"><br><sub>03 Detail bimbingan</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/figma/04_riwayat.png" width="220" alt="Riwayat bimbingan"><br><sub>04 Riwayat</sub></td>
    <td align="center"><img src="docs/figma/05_catatan_tindak_lanjut.png" width="220" alt="Catatan dan tindak lanjut"><br><sub>05 Catatan dan tindak lanjut</sub></td>
    <td align="center"><img src="docs/figma/06_profil.png" width="220" alt="Pengaturan dan profil"><br><sub>06 Profil dan pengaturan</sub></td>
  </tr>
</table>

### Dosen

<table>
  <tr>
    <td align="center"><img src="docs/figma/07_beranda_dosen.png" width="220" alt="Beranda dosen"><br><sub>07 Beranda dosen</sub></td>
    <td align="center"><img src="docs/figma/08_kelola_slot.png" width="220" alt="Kelola slot bimbingan"><br><sub>08 Kelola slot</sub></td>
    <td align="center"><img src="docs/figma/09_permintaan.png" width="220" alt="Permintaan bimbingan"><br><sub>09 Permintaan</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/figma/10_detail_permintaan.png" width="220" alt="Detail permintaan"><br><sub>10 Detail permintaan</sub></td>
    <td align="center"><img src="docs/figma/11_catatan_dosen.png" width="220" alt="Catatan bimbingan oleh dosen"><br><sub>11 Catatan bimbingan</sub></td>
    <td align="center"><img src="docs/figma/12_riwayat_dosen.png" width="220" alt="Riwayat bimbingan dosen"><br><sub>12 Riwayat dosen</sub></td>
  </tr>
</table>

### Layar tambahan

Desain 13 sampai 18 (22 gambar, termasuk keadaan kosong, memuat, dan galat) dirender dari
[`docs/figma/sumber_13-18.html`](docs/figma/sumber_13-18.html).

<table>
  <tr>
    <td align="center"><img src="docs/figma/13_login.png" width="220" alt="Login"><br><sub>13 Login</sub></td>
    <td align="center"><img src="docs/figma/14_semua_tindak_lanjut.png" width="220" alt="Semua tindak lanjut mahasiswa"><br><sub>14 Semua tindak lanjut</sub></td>
    <td align="center"><img src="docs/figma/15_logbook.png" width="220" alt="Logbook bimbingan"><br><sub>15 Logbook</sub></td>
  </tr>
  <tr>
    <td align="center"><img src="docs/figma/16_pratinjau_logbook.png" width="220" alt="Pratinjau logbook PDF"><br><sub>16 Pratinjau logbook</sub></td>
    <td align="center"><img src="docs/figma/17_perkembangan_mahasiswa.png" width="220" alt="Perkembangan mahasiswa untuk dosen"><br><sub>17 Perkembangan mahasiswa (dosen)</sub></td>
    <td align="center"><img src="docs/figma/18_ubah_pengajuan.png" width="220" alt="Dialog ubah pengajuan"><br><sub>18 Ubah pengajuan</sub></td>
  </tr>
</table>

Wireframe awal ada di [`docs/wireframe_01-08.png`](docs/wireframe_01-08.png) dan [`docs/wireframe_09-12.png`](docs/wireframe_09-12.png).

## Teknologi

| Bagian | Teknologi |
|---|---|
| Aplikasi | Flutter, Dart, Provider (`ChangeNotifier`), `http`, `shared_preferences`, `flutter_secure_storage`, `flutter_local_notifications`, `timezone`, `pdf`, `printing` |
| Server | Node.js 22, Express 5, SQLite (`node:sqlite`), `node:crypto` |
| Keamanan | Login dengan token Bearer (sesi 24 jam, token disimpan sebagai hash SHA-256), kata sandi PBKDF2-SHA256 |
| Pengujian | `flutter_test`, `node:test`, tes E2E aplikasi ke server nyata |

## Arsitektur

![Software architecture BimbinganKu](docs/software_architecture.png)

Aplikasi Flutter berlapis `ui` → `state` (Provider) → `data/services`, dan hanya `services` yang memanggil server lewat
HTTP/JSON dengan header `Authorization: Bearer`. Server Node.js (Express) menyimpan data di SQLite. Notifikasi dan PDF Logbook
dibuat di perangkat. Penjelasan lengkap: [`docs/SOFTWARE_ARCHITECTURE.md`](docs/SOFTWARE_ARCHITECTURE.md).

### Cara kerja dan bahasa pemrograman

![Cara kerja dan bahasa BimbinganKu](docs/cara_kerja_dan_bahasa.png)

Satu ketukan di layar melewati lima langkah: UI, state, services, REST ke server Express, lalu SQL ke SQLite.
Bahasa yang dipakai: Dart (aplikasi Flutter, tes), JavaScript (server dan tesnya), Kotlin (bagian Android), dan SQL (skema SQLite).

## Cara Kerja

Status bimbingan: `diajukan` → `disetujui`, `ditolak`, atau `dibatalkan` (oleh mahasiswa pengaju); `disetujui` → `selesai` atau `dibatalkan` (oleh mahasiswa pengaju atau dosen pemilik slot, wajib dengan alasan).
Pembatalan memakai `PATCH`, bukan `DELETE`, agar riwayat tetap utuh.

| Endpoint | Fungsi | Kode khusus |
|---|---|---|
| `POST /api/login` | Masuk, mengembalikan token | 400 jika kosong, 401 jika salah |
| `GET /api/slot?dosen=&terbuka=true` | Daftar slot | |
| `POST` `PUT` `DELETE` `/api/slot/{id}` | Buka, ubah, hapus slot | 409 jika bentrok, mengubah slot yang sudah pernah diajukan, atau menghapus slot yang punya pengajuan aktif |
| `GET /api/bimbingan?mahasiswa=&dosen=&status=` | Daftar bimbingan | |
| `POST /api/bimbingan` | Mahasiswa mengajukan; satu mahasiswa hanya boleh punya satu pengajuan aktif (`diajukan` atau `disetujui`, jadwal belum dimulai) | 409 jika slot terisi atau masih ada pengajuan aktif |
| `PATCH /api/bimbingan/{id}` | Setujui, tolak, selesaikan, batalkan, ubah topik atau tautan pengajuan, centang tindak lanjut | 400 jika status tidak sah |

Semua endpoint `/api/*` kecuali login mewajibkan header `Authorization: Bearer <token>`.
Rincian bentuk data ada di [`docs/kontrak.md`](docs/kontrak.md).

## Menjalankan

Prasyarat: Flutter SDK, Node.js 22.13 atau lebih baru, dan emulator Android (atau HP dengan USB debugging).

### Akun contoh

Semua akun memakai kata sandi `bimbingan123`. Akun ini hanya untuk demo lokal dan dibuat dari `server/data/seed.json`.

| Peran | Username (NIM atau NIP) | Nama |
|---|---|---|
| Mahasiswa | `0000000000` | Mahasiswa Contoh |
| Dosen | `198001012005011001` | Dosen Contoh A |
| Dosen | `198101012006011002` | Dosen Contoh B |

### 1. Jalankan server

```bash
cd server
npm install
npm start          # http://127.0.0.1:8080, ubah port dengan variabel PORT
```

Database `server/data/bimbingan.db` dibuat saat server pertama berjalan dan tidak dilacak Git. Hapus berkasnya untuk mengulang dari seed.

### 2. Buka slot bimbingan

Saat database dibuat, tanggal slot seed digeser: slot paling awal jatuh besok, dua lainnya menyusul. Database lama masih berisi
tanggal seed asli (14 sampai 16 Desember 2026) yang sudah lewat, jadi form ajukan kosong; hapus `bimbingan.db` untuk membuatnya ulang.
Untuk menambah slot dengan akun dosen, pakai aplikasi (menu Slot Saya) atau PowerShell berikut dengan server yang sedang berjalan:

```powershell
$h = @{ 'Content-Type' = 'application/json' }
$t = (Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8080/api/login -Headers $h -Body '{"username":"198001012005011001","password":"bimbingan123"}').data.token
$h['Authorization'] = "Bearer $t"
$tgl = (Get-Date).AddDays(7).ToString('yyyy-MM-dd')
Invoke-RestMethod -Method Post -Uri http://127.0.0.1:8080/api/slot -Headers $h -Body (@{ dosen = 'Dosen Contoh A'; tanggal = $tgl; jamMulai = '10.00'; jamSelesai = '11.00'; lokasi = 'Ruang 301' } | ConvertTo-Json)
```

Nama dosen harus persis `Dosen Contoh A`.

### 3. Jalankan aplikasi di emulator Android

Biarkan server tetap berjalan di terminal lain.

```bash
flutter emulators --launch Pixel_7         # ganti dengan nama dari `flutter emulators`
flutter devices                            # harus ada emulator-5554

cd bimbingan_ku
flutter pub get
flutter run -d emulator-5554               # build pertama bisa 3 sampai 5 menit
```

Di emulator, alamat server otomatis `10.0.2.2:8080` (alias `localhost` laptop), jadi tidak perlu pengaturan tambahan.

Coba alur utamanya:

1. Masuk sebagai mahasiswa, ketuk **Ajukan Bimbingan**, pilih slot, isi topik, kirim.
2. Keluar (Profil), masuk sebagai dosen, buka **Beranda** atau **Riwayat**, lalu setujui permintaan.
3. Masuk lagi sebagai mahasiswa, tarik layar untuk memuat ulang; status berubah dan notifikasi muncul.
4. Dosen menyelesaikan bimbingan dengan catatan; mahasiswa melihatnya di tab **Logbook** dan bisa mengekspor PDF.

Pada Android 13 ke atas, pilih **Allow** saat izin notifikasi muncul. Saat `flutter run` berjalan: `r` hot reload, `R` restart penuh, `q` keluar.

### Jika gagal

| Gejala | Penyebab dan perbaikan |
|---|---|
| "Tidak dapat terhubung ke server" | Server mati. Jalankan lagi `npm start` di folder `server/`. APK rilis hanya bisa memakai server HTTPS; untuk server lokal pakai `flutter run` atau APK `--debug`. |
| Form ajukan tidak menampilkan slot | Semua slot sudah lewat tanggalnya. Buka slot baru (langkah 2). |
| Build gagal dengan `checkDebugAarMetadata` atau `compileSdk` | Pakai `main` terbaru, yang sudah memuat `compileSdk = 37`. |
| Port 8080 sudah dipakai | Matikan proses lama, atau jalankan server dengan `PORT` (PowerShell: `$env:PORT = 8090`) dan beri `--dart-define=BIMBINGAN_API_URL=http://10.0.2.2:8090` pada `flutter run`. |

### HP fisik

```bash
adb reverse tcp:8080 tcp:8080
flutter run --dart-define=BIMBINGAN_API_URL=http://127.0.0.1:8080
```

### Pengujian dan kualitas kode

```bash
cd bimbingan_ku && dart format . && flutter analyze && flutter test
cd ../server && npm test
```

Tes E2E menyalakan server dengan database sementara dan menjalankan alur mahasiswa
(login, ajukan, batal) dan dosen (setuju, tolak, isi catatan) lewat HTTP nyata
(butuh `npm install` di `server/` dan `node` di PATH):

```bash
cd bimbingan_ku && flutter test test_e2e
```

### Build rilis

Kunci rilis (`.jks`) dibuat sekali dengan `keytool -genkey -v -keystore <jalur>.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload`
dan disimpan di luar repositori. Buat `bimbingan_ku/android/key.properties` (sudah diabaikan Git) berisi
`storePassword`, `keyPassword`, `keyAlias`, dan `storeFile` (jalur lengkap). Tanpa berkas itu build rilis memakai kunci debug dan tidak bisa
diunggah ke Google Play.

```bash
cd bimbingan_ku
flutter build apk --release --split-per-abi --obfuscate --split-debug-info=build/symbols --dart-define=BIMBINGAN_API_URL=https://bimbinganku-production.up.railway.app
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols --dart-define=BIMBINGAN_API_URL=https://bimbinganku-production.up.railway.app
```

Hasilnya di `build/app/outputs/flutter-apk/` dan `build/app/outputs/bundle/release/`. Simpan `build/symbols` tiap rilis untuk
membaca stack trace (`flutter symbolize`). Naikkan angka setelah `+` di `pubspec.yaml` sebelum setiap unggahan ke Google Play.

## Struktur Folder

```text
BimbinganKu/
├── bimbingan_ku/                 # Aplikasi Flutter
│   ├── lib/
│   │   ├── main.dart                    # titik awal, MultiProvider, sesi login
│   │   ├── app/                         # aplikasi, kerangka navigasi, tema, format
│   │   ├── data/
│   │   │   ├── models/                  # slot, bimbingan, tindak lanjut, status
│   │   │   └── services/                # klien API, slot, notifikasi
│   │   ├── state/                       # stores, pengaturan, sesi login
│   │   └── ui/                          # satu fitur = satu folder
│   │       ├── login/  beranda/  form/  detail/  riwayat/  catatan/
│   │       ├── dosen/  profil/  widgets/
│   ├── test/                            # widget test dan test unit
│   └── test_e2e/                        # E2E aplikasi ke server nyata
├── server/                       # REST API (Node.js, Express, SQLite)
│   ├── src/                             # server, rute, validasi, autentikasi, penyimpanan
│   ├── data/                            # seed.json
│   └── test/                            # tes node:test
├── docs/                         # kontrak API, laporan rancangan, wireframe, gambar Figma
├── scripts/                      # pemasangan hook Git
├── screenshots/                  # tangkapan layar dari HP untuk laporan
├── CONTRIBUTING.md               # alur Git dan aturan kode
└── README.md
```

Setiap folder fitur berisi `README.md` kecil yang menyebut pemilik dan isi yang diharapkan.

## Tim

| Peran | Nama | GitHub | NIM |
|---|---|---|---|
| A: Server dan API | Arthur Budi Maharesi | [@aturrr62](https://github.com/aturrr62) | 102022300304 |
| B: Data, state, dan layar riwayat mahasiswa | Muhammad Althaf Arrajab | - | 102022300422 |
| C: Layar mahasiswa dan komponen bersama | Rezka Dwi Anggoro | [@Rezka12](https://github.com/Rezka12) | 102022300254 |
| D: Layar dosen | Bahaa Azzikra Azhar Arma | - | 102022300404 |
| E: Notifikasi, pengaturan, tema, dan pengujian gabungan | Muhammad Rasyadan Agung Sedayu | [@Rasyadan1](https://github.com/Rasyadan1) | 102022300312 |

## Alur Kerja

Satu cabang per tiket Jira, dengan nama `feat/SCRUM-<nomor>-<judul-singkat>`, digabung lewat pull request ke `main`
setelah ditinjau satu anggota lain. Aktifkan aturan commit sekali di awal:

```bash
./scripts/setup-hooks.ps1        # Windows PowerShell
sh scripts/setup-hooks.sh        # macOS, Linux, Git Bash
```

Format commit: `jenis(area): ringkasan` dengan jenis `fitur`, `perbaikan`, `uji`, `refaktor`, atau `dok`, diikuti isi penjelasan.
Aturan lengkap ada di [`CONTRIBUTING.md`](CONTRIBUTING.md).

## Status

- Alur mahasiswa (login, ajukan, detail, batal, riwayat, catatan) dan alur dosen (kelola slot, permintaan, setuju atau tolak, catatan) lengkap di aplikasi dan server, dengan tes unit dan widget. Tes E2E ke server nyata mencakup alur mahasiswa dan dosen.
- Di HP fisik (OPPO A79 5G lewat Firebase Test Lab) baru teruji sampai layar login; alur setelah login dan notifikasi teruji di emulator.
- Token login disimpan terenkripsi di `flutter_secure_storage`; penyimpanan ini belum diuji di emulator atau HP fisik.
- Laporan rancangan (`docs/LAPORAN_RANCANGAN_TUGAS_BESAR_PAB_revisi.docx`) belum diringkas ke PDF maksimal 5 halaman.

## Lisensi

MIT. Lihat [`LICENSE`](LICENSE).
