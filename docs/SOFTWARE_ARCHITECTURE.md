# Software Architecture BimbinganKu

Kelompok 06 · S1 Sistem Informasi, Telkom University. Dokumen ini menjelaskan susunan sistem seperti yang ada di kode
saat ini. Bentuk data dan endpoint yang mengikat tim ada di [`kontrak.md`](kontrak.md) dan tidak diulang di sini.

## 1. Gambaran sistem

BimbinganKu terdiri dari dua bagian yang berkomunikasi lewat REST API: aplikasi mobile Flutter dan server Node.js.
Tidak ada layanan pihak ketiga. Notifikasi dibuat di perangkat (lokal), bukan dikirim server.

```mermaid
flowchart LR
  subgraph HP["Perangkat (Flutter)"]
    UI["ui/ (layar per fitur)"] --> ST["state/ (ChangeNotifier)"]
    ST --> SV["data/services/ (http, notifikasi)"]
    ST --> MD["data/models/"]
    PF[("shared_preferences, flutter_secure_storage (token)")]
    NL["Notifikasi lokal Android"]
  end
  subgraph SRV["Server (Node.js 22 + Express 5)"]
    MW["wajibToken (middleware)"] --> RT["rute_slot, rute_bimbingan, login"]
    RT --> VL["validasi.js"]
    RT --> DB[("SQLite node:sqlite")]
  end
  SV -- "HTTP JSON + Bearer token" --> MW
  ST -.-> PF
  SV --> NL
```

## 2. Gaya arsitektur

| Sisi | Gaya | Alasan |
|---|---|---|
| Aplikasi | Berlapis: `ui` → `state` → `data`, satu arah | Layar tidak memanggil HTTP langsung; mudah diuji dengan store contoh |
| Server | Rute tipis + fungsi validasi murni + satu database | Aturan bisnis (status, bentrok) bisa diuji tanpa HTTP |
| Komunikasi | REST JSON, respons seragam `{data}` atau `{error, detail}` | Satu bentuk untuk semua layar |

## 3. Aplikasi Flutter

```text
lib/
├── main.dart              titik awal: notifikasi, pengaturan, sesi login
├── app/                   tema, format jadwal, kerangka navigasi
├── data/
│   ├── models/            Bimbingan, Slot, StatusBimbingan, TindakLanjut
│   └── services/          ApiBimbingan, SlotService (HTTP), notifikasi, pengawas_notifikasi
├── state/                 BimbinganStore, SlotStore, Pengaturan, SesiLogin, aturan_bimbingan
└── ui/                    login, beranda, form, detail, catatan, riwayat, profil, dosen, widgets
```

**State.** `provider` dengan `ChangeNotifier`. `MultiProvider` dibuat di `main.dart` setelah login berhasil, dan dibuat ulang
tiap token berganti (`KeyedSubtree` dengan `ValueKey(token)`), sehingga data akun lama tidak bocor ke akun baru.

| Kelas | Tanggung jawab |
|---|---|
| `SesiLogin` | Login, menyimpan token (`flutter_secure_storage`) dan identitas (`shared_preferences`), keluar. Token tidak sah (401) memicu keluar otomatis |
| `BimbinganStore` | Daftar bimbingan dan permintaan dosen; ajukan, setujui, tolak, selesaikan, batalkan, centang tindak lanjut |
| `SlotStore` | Buka, ubah, hapus, dan muat slot |
| `Pengaturan` | Peran, nama, dan dua preferensi notifikasi (status, pengingat H-1) di `shared_preferences` |
| `aturan_bimbingan.dart` | Fungsi murni: validasi perpindahan status, hitungan kesiapan, salinan model |

**Mode contoh.** `BimbinganStore.contoh()` bekerja tanpa server dengan data contoh. Ini yang dipakai tes widget dan
pengembangan layar sebelum server siap.

**Notifikasi.** `LayananNotifikasi` adalah kontrak; `NotifikasiLokal` memakai `flutter_local_notifications`, dan
`NotifikasiCatat` dipakai tes. `PengawasNotifikasiBimbingan` dipanggil setiap pemuatan berhasil (`saatDimuat`):

- membandingkan status terbaru dengan status sebelumnya, lalu memberi notifikasi jika berubah;
- pemuatan pertama hanya mencatat, supaya pengguna tidak dibanjiri notifikasi saat membuka aplikasi;
- bimbingan `disetujui` yang jadwalnya besok dibuatkan pengingat H-1 satu kali, berisi tindak lanjut yang belum selesai;
- keduanya mengikuti saklar di `Pengaturan`.

Izin `POST_NOTIFICATIONS` (Android 13+) dideklarasikan di manifest; core library desugaring aktif di gradle.

## 4. Server

| Berkas | Isi |
|---|---|
| `server.js` | Titik masuk: buka `data/bimbingan.db`, seed dari `data/seed.json` bila kosong |
| `app.js` | `buatApp(db)`: middleware token, pembaca isi, rute, penanganan 404 dan galat |
| `autentikasi.js` | `POST /api/login`, hash PBKDF2-SHA256, sesi, pembatas percobaan gagal |
| `rute_slot.js`, `rute_bimbingan.js` | Endpoint dan otorisasi per peran |
| `validasi.js` | Aturan slot, bimbingan, dan perpindahan status (fungsi murni) |
| `penyimpanan.js` | Skema SQLite dan `transaksi()` |

**Basis data.** Empat tabel: `slot`, `bimbingan`, `pengguna`, `sesi`.

```mermaid
erDiagram
  pengguna ||--o{ sesi : memiliki
  slot ||--o{ bimbingan : "dipesan oleh"
  pengguna { text username "NIM atau NIP" text peran "mahasiswa|dosen" }
  slot { text dosen text nip "dosen pemilik" text tanggal int terisi int dihapus }
  bimbingan { text nim text status text tindakLanjut "JSON" }
```

Slot yang dihapus hanya ditandai `dihapus` agar riwayat bimbingan tetap merujuk. `kesiapan` tidak disimpan; server
menghitungnya setiap bimbingan dibaca.

## 5. Alur utama

```mermaid
sequenceDiagram
  actor M as Mahasiswa
  actor D as Dosen
  participant A as Aplikasi
  participant S as Server
  M->>A: pilih slot, isi topik
  A->>S: POST /api/bimbingan (Bearer)
  S->>S: cek peran, NIM, slot terisi (409)
  S-->>A: 201 diajukan + kesiapan
  D->>A: buka permintaan
  A->>S: PATCH status=disetujui
  S-->>A: 200
  M->>A: tarik muat ulang
  A->>S: GET /api/bimbingan
  S-->>A: status disetujui
  A-->>M: notifikasi "Status bimbingan berubah"
```

Mahasiswa mengetahui perubahan status saat daftar dimuat ulang, bukan lewat push. Ini batas yang disengaja
(push lintas perangkat di luar lingkup).

## 6. Keamanan

| Kontrol | Implementasi |
|---|---|
| Autentikasi | Token Bearer acak 32 byte, berlaku 24 jam; database hanya menyimpan hash SHA-256 token |
| Kata sandi | PBKDF2-SHA256, 100.000 iterasi, salt acak; pembanding waktu-konstan |
| Otorisasi | Di server, dari token: peran dan identitas pelaku tidak dipercaya dari isi permintaan (403) |
| Isolasi data | `GET /api/bimbingan` hanya memuat milik pemanggil |
| Brute force | 5 login gagal per username dalam 15 menit dijawab 429 |
| Pencocokan rute | `case sensitive routing` dan `strict routing` agar `/API/slot` tidak lolos dari pemeriksaan token |

## 7. Keputusan dan batasan

| Keputusan | Alasan | Batas |
|---|---|---|
| Notifikasi lokal, bukan push | Tidak perlu layanan pihak ketiga | Pemberitahuan baru muncul saat aplikasi memuat data |
| Hitungan login gagal di memori proses | Cukup untuk satu proses | Hilang saat restart; pindah ke tabel bila lebih dari satu proses |
| SQLite lewat `node:sqlite` | Tanpa dependensi tambahan | Perlu Node 22.13 atau lebih baru |
| Kesiapan dihitung saat dibaca | Angka dosen selalu terbaru | Dihitung ulang tiap pembacaan |
| Tautan dokumen, bukan unggah berkas | Menjaga lingkup | Tidak ada penyimpanan berkas |

## 8. Pengujian dan CI

| Bagian | Alat | Jumlah |
|---|---|---|
| Aplikasi | `flutter test` (unit store dan widget, termasuk layar 360x760 dan 800x1200) | 134 |
| Server | `node --test` dengan server dan database memori per tes | 206 |

GitHub Actions (`.github/workflows/ci.yml`) menjalankan `flutter analyze`, `flutter test`, dan tes server pada push dan PR ke `main`.
