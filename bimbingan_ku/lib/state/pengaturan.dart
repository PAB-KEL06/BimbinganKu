import 'package:flutter/foundation.dart';

/// Peran pengguna aktif di aplikasi (docs/kontrak.md Bagian 5).
enum PeranPengguna { mahasiswa, dosen }

/// State pengaturan lokal pengguna: peran, nama, dan preferensi notifikasi.
class Pengaturan extends ChangeNotifier {
  Pengaturan({
    this._peran = PeranPengguna.mahasiswa,
    this._nama = 'Mahasiswa Contoh',
    this._notifikasiStatus = true,
    this._pengingatH1 = true,
  });

  PeranPengguna _peran;
  String _nama;
  bool _notifikasiStatus;
  bool _pengingatH1;

  PeranPengguna get peran => _peran;
  String get nama => _nama;
  bool get notifikasiStatus => _notifikasiStatus;
  bool get pengingatH1 => _pengingatH1;

  void ubahPeran(PeranPengguna peranBaru) {
    if (_peran == peranBaru) return;
    _peran = peranBaru;
    notifyListeners();
  }

  void ubahNama(String namaBaru) {
    final bersih = namaBaru.trim();
    if (bersih.isEmpty || _nama == bersih) return;
    _nama = bersih;
    notifyListeners();
  }

  void aturNotifikasiStatus(bool aktif) {
    if (_notifikasiStatus == aktif) return;
    _notifikasiStatus = aktif;
    notifyListeners();
  }

  void aturPengingatH1(bool aktif) {
    if (_pengingatH1 == aktif) return;
    _pengingatH1 = aktif;
    notifyListeners();
  }
}
