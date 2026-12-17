# bimbingan_ku (aplikasi Flutter)

Folder ini berisi `lib/`, `test/`, `pubspec.yaml`, dan `analysis_options.yaml`. Folder platform (`android/`) dibuat sekali:

```bash
flutter create --project-name bimbingan_ku --platforms=android .
git checkout -- lib test pubspec.yaml analysis_options.yaml   # jika berkas template tertimpa
flutter pub get
flutter run
```

Beranda memakai API Node.js dari folder `server/`. Jalankan server sebelum membuka aplikasi.
Emulator Android memakai `http://10.0.2.2:8080` dan akun seed `Mahasiswa Contoh`.
Untuk memakai alamat atau akun lain, jalankan `flutter run` dengan `--dart-define=BIMBINGAN_API_URL=...`,
`--dart-define=BIMBINGAN_MAHASISWA=...`, dan `--dart-define=BIMBINGAN_NIM=...` sesuai kebutuhan.

**Notifikasi lokal (tugas anggota E).** Paket belum ada di `pubspec.yaml`. Pasang dengan `flutter pub add flutter_local_notifications`,
lalu ikuti konfigurasi pada PDF P13: aktifkan core library desugaring di `android/app/build.gradle.kts` dan tambahkan izin
`POST_NOTIFICATIONS` di `AndroidManifest.xml`. Setelah itu E meng-commit perubahan `pubspec.yaml` dan `pubspec.lock`.
