import 'dart:async';

import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:flutter/foundation.dart';

part 'bimbingan_store_aksi.dart';
part 'bimbingan_store_catatan.dart';

class BimbinganStore extends ChangeNotifier {
  BimbinganStore(
    this._api, {
    this.mahasiswa = 'Aulia Rahman',
    this.nim = '4522210001',
    String? dosen,
    this.saatDimuat,
    this.akunDosen = false,
    DateTime Function()? sekarang,
  }) : dosen = dosen ?? _dosenBawaan,
       _sekarang = sekarang ?? DateTime.now;

  /// Konstruktor tanpa server untuk pengembangan UI dan pengujian dengan data contoh.
  BimbinganStore.contoh({
    this.mahasiswa = 'Aulia Rahman',
    this.nim = '4522210001',
    String? dosen,
    this.saatDimuat,
    this.akunDosen = false,
    DateTime Function()? sekarang,
  }) : _api = null,
       dosen = dosen ?? _dosenBawaan,
       _sekarang = sekarang ?? DateTime.now;

  static const _dosenBawaan = 'Dr. Rina Amelia';

  final ApiBimbingan? _api;
  final DateTime Function() _sekarang;
  final String mahasiswa;
  final String nim;
  final String dosen;

  /// Akun dosen: notifikasi berasal dari permintaan masuk, bukan dari [daftar].
  final bool akunDosen;

  /// Dipanggil setelah pemuatan atau penyimpanan berhasil, dengan daftar bimbingan terbaru.
  ///
  /// Dipakai pengawas notifikasi. Tidak dipanggil saat pemuatan gagal.
  final Future<void> Function(List<Bimbingan> daftar)? saatDimuat;

  List<Bimbingan> _daftar = const [];
  List<Slot> _slot = const [];
  bool _memuat = false;
  bool _menyimpan = false;
  bool _disposed = false;

  /// Bertambah tiap simpan, agar penyegaran latar yang basi dibuang.
  int _versi = 0;

  /// Pengawas notifikasi sudah menerima daftar lengkap, jadi hasil simpan boleh diteruskan.
  bool _sudahDiberitahu = false;
  bool _memeriksa = false;
  String? _error;
  List<Bimbingan> _permintaanDosen = const [];
  bool _memuatPermintaanDosen = false;
  String? _errorPermintaanDosen;

  List<Bimbingan> get daftar => _daftar;
  List<Slot> get slot => _slot;
  bool get memuat => _memuat;
  bool get menyimpan => _menyimpan;
  String? get error => _error;
  List<Bimbingan> get permintaanDosen => _permintaanDosen;
  bool get memuatPermintaanDosen => _memuatPermintaanDosen;
  String? get errorPermintaanDosen => _errorPermintaanDosen;

  Iterable<Slot> get slotTersedia {
    final slotTerisi = {
      for (final bimbingan in _daftar)
        if (menempatiSlot(bimbingan.status)) bimbingan.slotId,
    };
    return _slot.where((item) => !item.terisi && !slotTerisi.contains(item.id));
  }

  /// Mengisi store dengan data contoh (5 status bimbingan + kesiapan) tanpa server.
  void muatDataContoh() {
    _slot = List.unmodifiable(buatSlotContoh(dosen: dosen));
    _daftar = List.unmodifiable(buatBimbinganContoh(dosen: dosen, mahasiswa: mahasiswa, nim: nim));
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> muat() async {
    final api = _api;
    if (api == null) {
      muatDataContoh();
      await _beritahu(_daftar);
      return;
    }
    if (_memuat || _menyimpan) return;
    _memuat = true;
    _versi++;
    _error = null;
    notifyListeners();
    try {
      final hasil = await api.daftarBimbingan(mahasiswa);
      _daftar = List.unmodifiable(hasil.where((bimbingan) => bimbingan.nim == nim));
    } on ApiException catch (e) {
      _error = e.pesan;
    } finally {
      _memuat = false;
      if (!_disposed) notifyListeners();
    }
    if (!_disposed && _error == null && !akunDosen) {
      await _beritahu(_daftar);
    }
  }

  /// Galat notifikasi tidak boleh menggagalkan pemuatan yang sudah berhasil.
  Future<void> _beritahu(List<Bimbingan> daftar) async {
    if (_disposed) return;
    _sudahDiberitahu = true;
    try {
      await saatDimuat?.call(daftar);
    } catch (e) {
      debugPrint('Notifikasi gagal diproses: $e');
    }
  }

  /// Meneruskan data terakhir ke pengawas notifikasi tanpa server, bila sudah pernah dimuat.
  Future<void> beritahuUlang() async {
    if (_sudahDiberitahu) await _beritahu(akunDosen ? _permintaanDosen : _daftar);
  }

  Future<void> muatPermintaanDosen() async {
    if (_memuatPermintaanDosen || _disposed) return;
    _memuatPermintaanDosen = true;
    _versi++;
    _errorPermintaanDosen = null;
    notifyListeners();
    try {
      final api = _api;
      List<Bimbingan> hasil;
      int versi;
      do {
        versi = _versi;
        hasil = api == null
            ? buatBimbinganContoh(mahasiswa: mahasiswa, nim: nim)
            : await api.daftarPermintaanDosen(dosen);
        // Data yang dibaca sebelum simpan selesai bisa basi, jadi diambil ulang.
      } while (versi != _versi);
      _permintaanDosen = List.unmodifiable(hasil);
      if (akunDosen) await _beritahu(_permintaanDosen);
    } on ApiException catch (e) {
      _errorPermintaanDosen = e.pesan;
    } finally {
      _memuatPermintaanDosen = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Penyegaran latar untuk notifikasi: tanpa indikator muat dan tanpa pesan galat.
  Future<void> periksaNotifikasi() async {
    final api = _api;
    if (api == null || _disposed || _memeriksa) return;
    if (_memuat || _memuatPermintaanDosen || _menyimpan) return;
    _memeriksa = true;
    final versi = _versi;
    final List<Bimbingan> hasil;
    try {
      hasil = akunDosen
          ? await api.daftarPermintaanDosen(dosen)
          : await api.daftarBimbingan(mahasiswa);
    } on ApiException {
      return;
    } finally {
      _memeriksa = false;
    }
    if (_disposed || _memuat || _menyimpan || versi != _versi) return;
    final daftarBaru = List<Bimbingan>.unmodifiable(
      akunDosen ? hasil : hasil.where((bimbingan) => bimbingan.nim == nim),
    );
    if (akunDosen) {
      _permintaanDosen = daftarBaru;
    } else {
      _daftar = daftarBaru;
    }
    notifyListeners();
    await _beritahu(daftarBaru);
  }

  Future<bool> _kirimKeApi(Future<Bimbingan> Function() kirim, {bool lemparError = false}) async {
    if (_memuat || _menyimpan) {
      const err = ApiException('Tunggu hingga proses sebelumnya selesai.');
      if (lemparError) throw err;
      _setError(err.pesan);
      return false;
    }
    _menyimpan = true;
    _error = null;
    notifyListeners();
    try {
      final hasil = await kirim();
      final milikDosen = _permintaanDosen.any((item) => item.id == hasil.id);
      if (milikDosen) {
        _permintaanDosen = List.unmodifiable([
          for (final item in _permintaanDosen)
            if (item.id == hasil.id) hasil else item,
        ]);
      }
      if (!milikDosen || _daftar.any((item) => item.id == hasil.id)) {
        _daftar = List.unmodifiable([hasil, ..._daftar.where((item) => item.id != hasil.id)]);
      }
      // Tidak ditunggu: permintaan izin notifikasi tidak boleh menahan layar.
      unawaited(beritahuUlang());
      return true;
    } on ApiException catch (e) {
      // Galat yang dilempar ditampilkan pemanggil, jadi tidak ikut muncul di layar lain.
      if (lemparError) rethrow;
      _error = e.pesan;
      return false;
    } finally {
      _versi++;
      _menyimpan = false;
      if (!_disposed) notifyListeners();
    }
  }

  void _perbaruiDaftarDanSlot(Bimbingan diperbarui) {
    final daftarSementara = [
      for (final b in _daftar)
        if (b.id == diperbarui.id) diperbarui else b,
    ];
    _daftar = List.unmodifiable([
      for (final b in daftarSementara)
        salinBimbingan(
          b,
          kesiapan: hitungKesiapan(daftarSementara, nim: b.nim, jadwal: b.slot, idTarget: b.id),
        ),
    ]);
    _permintaanDosen = List.unmodifiable([
      for (final b in _permintaanDosen)
        if (b.id == diperbarui.id) diperbarui else b,
    ]);

    final bebaskanSlot =
        diperbarui.status == StatusBimbingan.ditolak ||
        diperbarui.status == StatusBimbingan.dibatalkan;
    _slot = tandaiSlot(_slot, diperbarui.slotId, terisi: !bebaskanSlot);
    _error = null;
    if (!_disposed) notifyListeners();
  }

  /// Dipakai bagian-bagian store di berkas lain: [notifyListeners] hanya boleh dipanggil dari kelas ini.
  void _siarkan() {
    if (!_disposed) notifyListeners();
  }

  /// Pengajuan yang belum diputuskan sampai jam mulainya; server menolak menyetujuinya.
  bool pengajuanLewat(Bimbingan b) =>
      b.status == StatusBimbingan.diajukan &&
      !waktuMulai(b.slot.tanggal, b.slot.jamMulai).isAfter(_sekarang());

  Bimbingan? _cariBimbingan(int id) {
    for (final b in [..._daftar, ..._permintaanDosen]) {
      if (b.id == id) return b;
    }
    return null;
  }

  Slot? _cariSlot(int id) {
    for (final s in _slot) {
      if (s.id == id) return s;
    }
    return null;
  }

  void _setError(String pesan) {
    _error = pesan;
    if (!_disposed) notifyListeners();
  }

  Never _gagalLokal(String pesan, {required int lemparStatus}) {
    _setError(pesan);
    throw ApiException(pesan, statusCode: lemparStatus);
  }

  @override
  void dispose() {
    _disposed = true;
    _api?.tutup();
    super.dispose();
  }
}
