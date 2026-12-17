# Panduan Kontribusi

## 1. Pemilik folder

| Anggota | Peran | Folder |
|---|---|---|
| A | Server dan API | `server/` |
| B | Data dan state | `bimbingan_ku/lib/main.dart`, `lib/app/` (kecuali `tema.dart`), `lib/data/models/`, `lib/data/services/` (kecuali notifikasi), `lib/state/` (kecuali pengaturan) |
| C | Layar mahasiswa | `lib/ui/beranda/`, `lib/ui/form/`, `lib/ui/detail/`, `lib/ui/riwayat/`, `lib/ui/catatan/` |
| D | Layar dosen | `lib/ui/dosen/` |
| E | Komponen bersama, notifikasi, pengaturan, pengujian | `lib/app/tema.dart`, `lib/ui/widgets/`, `lib/ui/profil/`, `lib/data/services/notifikasi.dart`, `lib/state/pengaturan.dart`, `test/` |

**Hari pertama:** E menerbitkan `tema.dart` dan komponen bersama (chip status, kartu, header, navigasi bawah, keadaan memuat, error, kosong), dan B menerbitkan model serta store dengan data contoh, supaya C dan D dapat langsung mengerjakan layar.

Mengubah berkas milik anggota lain dilakukan lewat diskusi dan pull request, bukan langsung.

## 2. Alur Git

0. **Wajib sekali di awal (aktifkan aturan commit):**
   - Windows (PowerShell): `.\scripts\setup-hooks.ps1`
   - macOS / Linux / Git Bash: `sh scripts/setup-hooks.sh`
   *(Ini mengaktifkan `.githooks/commit-msg` sehingga commit tanpa format dan penjelasan otomatis ditolak. Pemeriksaan `analyze` dan `test` dijalankan oleh GitHub Actions CI pada setiap push/PR.)*
1. Pastikan `main` terbaru: `git checkout main && git pull`.
2. Buat atau pakai cabang peranmu: `git checkout -b fitur/<nama>` (lihat tabel di README).
3. Commit kecil dan sering.
4. Sebelum push: `dart format .`, `flutter analyze`, `flutter test` (dan `npm test` di `server/`).
5. Push, lalu buka **pull request** ke `main`. Isi template yang tersedia.
6. Minta **satu anggota lain** meninjau. PR digabung setelah disetujui.
7. `main` harus selalu dapat dijalankan. Jangan push langsung ke `main` setelah awal.

**Mengaktifkan perlindungan `main`** (sekali, oleh pemilik repo): Settings → Branches → Add rule →
`main` → centang *Require a pull request before merging* dan *Require approvals (1)*.

## 3. Pesan commit

Format **wajib** (diperiksa otomatis oleh hook `commit-msg`):

```text
jenis(area): ringkasan singkat

- Penjelasan apa saja yang dikerjakan (WAJIB diisi, minimal 10 karakter)
- Jika memakai agent AI, tuliskan bagian mana yang dikerjakan/diubah AI
```

| Jenis | Dipakai untuk |
|---|---|
| `fitur` | Fitur baru |
| `perbaikan` | Memperbaiki bug |
| `uji` | Menambah atau mengubah test |
| `refaktor` | Merapikan kode tanpa mengubah perilaku |
| `dok` | Dokumentasi |

Contoh:
```bash
git commit -m "fitur(ui-mahasiswa): tambah form ajukan dengan validasi topik" \
  -m "- Menambahkan validasi topik minimal 5 karakter dan tanggal
- Dibantu agent AI untuk menyusun widget form dan pesan error"
```

## 4. Aturan kode (dari PDF P13)

- Struktur folder per fitur: `app/`, `data/`, `state/`, `ui/`.
- Impor memakai `package:bimbingan_ku/...` (bukan impor relatif), diurutkan abjad sesuai aturan `directives_ordering`. `dart fix --apply` merapikannya otomatis.
- Satu file sekitar **150 baris**. Pecah jika lebih. Widget yang dipakai lintas file harus **publik** (tanpa garis bawah).
- `analysis_options.yaml` memuat `directives_ordering: true`. Jalankan `dart fix --apply` dan `flutter analyze`.
- State lewat `provider` dan `ChangeNotifier`. Tidak ada *prop drilling*.
- Setiap daftar punya keadaan **memuat**, **error** (dengan tombol Coba lagi), dan **kosong**.
- Tema, warna, dan font konsisten. Pakai `app/tema.dart`.
- Fitur MVP **maksimal 5**. Fitur di luar daftar ditunda.

## 5. Kontrak antaranggota

Bentuk model, store, dan API ada di [`docs/kontrak.md`](docs/kontrak.md). **Jangan mengubah kontrak sepihak.**
Jika perlu berubah, buat issue atau pesan di grup, sepakati, lalu perbarui `docs/kontrak.md` dalam PR yang sama.

## 6. Definisi selesai

Sebuah tugas selesai jika: berjalan di emulator atau HP, lolos `flutter analyze` dan `flutter test`,
tiap daftar punya tiga keadaan, form punya validasi dengan pesan jelas, dan PR sudah ditinjau serta digabung.

## 7. Jadwal integrasi

Penggabungan ke `main` dilakukan **setiap minggu**. Tahap kerja: (1) kerangka dan semua layar dengan data contoh,
(2) server dan integrasi API, (3) notifikasi, hak akses token (P14), dan pengujian di HP.
