import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Peran pengguna aktif di aplikasi (docs/kontrak.md Bagian 5).
enum PeranPengguna { mahasiswa, dosen }

/// State pengaturan lokal pengguna: peran, nama, dan preferensi notifikasi.
class Pengaturan extends ChangeNotifier {
  Pengaturan({
    PeranPengguna peran = PeranPengguna.mahasiswa,
    String nama = 'Mahasiswa Contoh',
    bool notifikasiStatus = true,
    bool pengingatH1 = true,
    SharedPreferences? prefs,
  }) : _peran = peran,
       _nama = nama,
       _notifikasiStatus = notifikasiStatus,
       _pengingatH1 = pengingatH1,
       _prefs = prefs;

  static const kunciPeran = 'pengaturan.peran';
  static const kunciNama = 'pengaturan.nama';
  static const kunciNotifikasiStatus = 'pengaturan.notifikasiStatus';
  static const kunciPengingatH1 = 'pengaturan.pengingatH1';

  /// Memuat state [Pengaturan] dari [SharedPreferences] jika tersedia.
  static Future<Pengaturan> muat({
    PeranPengguna peranDefault = PeranPengguna.mahasiswa,
    String namaDefault = 'Mahasiswa Contoh',
    SharedPreferences? prefs,
  }) async {
    final penyimpanan = prefs ?? await SharedPreferences.getInstance();
    final peranTersimpan = penyimpanan.getString(kunciPeran);
    final peran = switch (peranTersimpan) {
      'dosen' => PeranPengguna.dosen,
      'mahasiswa' => PeranPengguna.mahasiswa,
      _ => peranDefault,
    };
    final namaTersimpan = penyimpanan.getString(kunciNama)?.trim();
    final nama = (namaTersimpan == null || namaTersimpan.isEmpty) ? namaDefault : namaTersimpan;
    return Pengaturan(
      peran: peran,
      nama: nama,
      notifikasiStatus: penyimpanan.getBool(kunciNotifikasiStatus) ?? true,
      pengingatH1: penyimpanan.getBool(kunciPengingatH1) ?? true,
      prefs: penyimpanan,
    );
  }

  PeranPengguna _peran;
  String _nama;
  bool _notifikasiStatus;
  bool _pengingatH1;
  SharedPreferences? _prefs;

  PeranPengguna get peran => _peran;
  String get nama => _nama;
  bool get notifikasiStatus => _notifikasiStatus;
  bool get pengingatH1 => _pengingatH1;

  void ubahPeran(PeranPengguna peranBaru) {
    if (_peran == peranBaru) return;
    _peran = peranBaru;
    notifyListeners();
    _simpanKePrefs((p) => p.setString(kunciPeran, peranBaru.name));
  }

  void ubahNama(String namaBaru) {
    final bersih = namaBaru.trim();
    if (bersih.isEmpty || _nama == bersih) return;
    _nama = bersih;
    notifyListeners();
    _simpanKePrefs((p) => p.setString(kunciNama, bersih));
  }

  /// Menyimpan peran dan nama pengguna sekaligus.
  Future<void> simpanProfil({
    required PeranPengguna peran,
    required String nama,
  }) async {
    final bersih = nama.trim();
    var berubah = false;
    if (_peran != peran) {
      _peran = peran;
      berubah = true;
    }
    if (bersih.isNotEmpty && _nama != bersih) {
      _nama = bersih;
      berubah = true;
    }
    if (berubah) notifyListeners();
    await _simpanKePrefs((p) async {
      await p.setString(kunciPeran, _peran.name);
      await p.setString(kunciNama, _nama);
    });
  }

  void aturNotifikasiStatus(bool aktif) {
    if (_notifikasiStatus == aktif) return;
    _notifikasiStatus = aktif;
    notifyListeners();
    _simpanKePrefs((p) => p.setBool(kunciNotifikasiStatus, aktif));
  }

  void aturPengingatH1(bool aktif) {
    if (_pengingatH1 == aktif) return;
    _pengingatH1 = aktif;
    notifyListeners();
    _simpanKePrefs((p) => p.setBool(kunciPengingatH1, aktif));
  }

  Future<void> _simpanKePrefs(Future<void> Function(SharedPreferences prefs) tulis) async {
    try {
      final prefs = _prefs ?? await SharedPreferences.getInstance();
      _prefs = prefs;
      await tulis(prefs);
    } catch (_) {
      // Diabaikan jika plugin SharedPreferences belum tersedia di environment test.
    }
  }
}
