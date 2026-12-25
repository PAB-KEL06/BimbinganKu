import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:flutter/foundation.dart';

class SlotStore extends ChangeNotifier {
  SlotStore([this._service]);

  final SlotService? _service;

  List<Slot> _daftar = const [];
  bool _memuat = false;
  bool _menyimpan = false;
  bool _disposed = false;
  String? _error;

  List<Slot> get daftar => _daftar;
  Iterable<Slot> get slotTerbuka => _daftar.where((item) => !item.terisi);
  bool get memuat => _memuat;
  bool get menyimpan => _menyimpan;
  String? get error => _error;

  /// SCRUM-20: Mengisi state awal dengan data contoh untuk pengembangan & pengujian UI.
  void muatDataContoh() {
    _daftar = List.unmodifiable(const [
      Slot(
        id: 1,
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-17',
        jamMulai: '10.00',
        jamSelesai: '11.00',
        lokasi: 'Ruang Dosen IS-204',
        terisi: false,
      ),
      Slot(
        id: 2,
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-18',
        jamMulai: '13.00',
        jamSelesai: '14.00',
        lokasi: 'Online (tautan dari dosen)',
        terisi: false,
      ),
      Slot(
        id: 3,
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-21',
        jamMulai: '10.00',
        jamSelesai: '11.00',
        lokasi: 'Ruang Dosen IS-204',
        terisi: true,
      ),
    ]);
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> muat({String? dosen, bool? terbuka}) async {
    final service = _service;
    if (service == null) {
      muatDataContoh();
      return;
    }
    if (_memuat || _menyimpan) return;
    _memuat = true;
    _error = null;
    notifyListeners();

    try {
      final hasil = await service.daftarSlot(dosen: dosen, terbuka: terbuka);
      _daftar = List.unmodifiable(hasil);
    } on ApiException catch (e) {
      _error = e.pesan;
    } finally {
      _memuat = false;
      if (!_disposed) notifyListeners();
    }
  }

  /// Penyegaran latar: tanpa indikator muat dan galat; dibuang bila daftar berubah di tengahnya.
  Future<void> periksa() async {
    final service = _service;
    if (service == null || _disposed || _memuat || _menyimpan) return;
    final sebelum = _daftar;
    try {
      final hasil = await service.daftarSlot();
      if (_disposed || _memuat || _menyimpan || !identical(sebelum, _daftar)) return;
      _daftar = List.unmodifiable(hasil);
      notifyListeners();
    } on ApiException {
      return;
    }
  }

  Future<bool> buka({
    required String dosen,
    required String tanggal,
    required String jamMulai,
    required String jamSelesai,
    required String lokasi,
  }) => _simpan((service) async {
    final baru = await service.bukaSlot(
      dosen: dosen,
      tanggal: tanggal,
      jamMulai: jamMulai,
      jamSelesai: jamSelesai,
      lokasi: lokasi,
    );
    _daftar = List.unmodifiable([..._daftar, baru]);
  });

  Future<bool> ubah({
    required int id,
    required String dosen,
    required String tanggal,
    required String jamMulai,
    required String jamSelesai,
    required String lokasi,
  }) => _simpan((service) async {
    final diperbarui = await service.ubahSlot(
      id: id,
      dosen: dosen,
      tanggal: tanggal,
      jamMulai: jamMulai,
      jamSelesai: jamSelesai,
      lokasi: lokasi,
    );
    _daftar = List.unmodifiable([
      for (final item in _daftar) item.id == id ? diperbarui : item,
    ]);
  });

  Future<bool> hapus(int id) => _simpan((service) async {
    await service.hapusSlot(id);
    _daftar = List.unmodifiable([
      for (final item in _daftar)
        if (item.id != id) item,
    ]);
  });

  Future<bool> _simpan(Future<void> Function(SlotService service) aksi) async {
    final service = _service;
    if (service == null) return false;
    if (_memuat || _menyimpan) {
      _error = 'Tunggu hingga proses sebelumnya selesai.';
      if (!_disposed) notifyListeners();
      return false;
    }
    _menyimpan = true;
    _error = null;
    notifyListeners();

    try {
      await aksi(service);
      return true;
    } on ApiException catch (e) {
      _error = e.pesan;
      return false;
    } finally {
      _menyimpan = false;
      if (!_disposed) notifyListeners();
    }
  }

  @override
  void dispose() {
    _disposed = true;
    _service?.tutup();
    super.dispose();
  }
}
