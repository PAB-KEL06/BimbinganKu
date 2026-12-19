import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:flutter/foundation.dart';

class BimbinganStore extends ChangeNotifier {
  BimbinganStore(
    this._api, {
    this.mahasiswa = 'Aulia Rahman',
    this.nim = '4522210001',
    String? dosen,
    this.saatDimuat,
  }) : dosen = dosen ?? _dosenBawaan;

  /// Konstruktor tanpa server untuk pengembangan UI dan pengujian dengan data contoh.
  BimbinganStore.contoh({
    this.mahasiswa = 'Aulia Rahman',
    this.nim = '4522210001',
    String? dosen,
    this.saatDimuat,
  }) : _api = null,
       dosen = dosen ?? _dosenBawaan;

  static const _dosenBawaan = 'Dr. Rina Amelia';

  final ApiBimbingan? _api;
  final String mahasiswa;
  final String nim;
  final String dosen;

  /// Dipanggil setelah pemuatan berhasil, dengan daftar bimbingan terbaru.
  ///
  /// Dipakai pengawas notifikasi. Tidak dipanggil saat pemuatan gagal.
  final Future<void> Function(List<Bimbingan> daftar)? saatDimuat;

  List<Bimbingan> _daftar = const [];
  List<Slot> _slot = const [];
  bool _memuat = false;
  bool _menyimpan = false;
  bool _disposed = false;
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
        if (bimbingan.status == StatusBimbingan.diajukan ||
            bimbingan.status == StatusBimbingan.disetujui ||
            bimbingan.status == StatusBimbingan.selesai)
          bimbingan.slotId,
    };
    return _slot.where((item) => !item.terisi && !slotTerisi.contains(item.id));
  }

  /// Mengisi store dengan data contoh (5 status bimbingan + kesiapan) tanpa server.
  void muatDataContoh() {
    _slot = List.unmodifiable(buatSlotContoh(dosen: dosen));
    _daftar = List.unmodifiable(buatBimbinganContoh(mahasiswa: mahasiswa, nim: nim));
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Future<void> muat() async {
    final api = _api;
    if (api == null) {
      muatDataContoh();
      await _beritahu();
      return;
    }
    if (_memuat || _menyimpan) return;
    _memuat = true;
    _error = null;
    notifyListeners();
    try {
      final hasil = await api.daftarBimbingan(mahasiswa);
      _slot = List.unmodifiable(await api.daftarSlot());
      _daftar = List.unmodifiable(hasil.where((bimbingan) => bimbingan.nim == nim));
    } on ApiException catch (e) {
      _error = e.pesan;
    } finally {
      _memuat = false;
      if (!_disposed) notifyListeners();
    }
    if (!_disposed && _error == null) {
      await _beritahu();
    }
  }

  /// Galat notifikasi tidak boleh menggagalkan pemuatan yang sudah berhasil.
  Future<void> _beritahu() async {
    try {
      await saatDimuat?.call(_daftar);
    } catch (e) {
      debugPrint('Notifikasi gagal diproses: $e');
    }
  }

  Future<void> muatPermintaanDosen() async {
    if (_memuatPermintaanDosen || _disposed) return;
    _memuatPermintaanDosen = true;
    _errorPermintaanDosen = null;
    notifyListeners();
    try {
      final api = _api;
      final hasil = api == null
          ? buatBimbinganContoh(mahasiswa: mahasiswa, nim: nim)
          : await api.daftarPermintaanDosen(dosen);
      _permintaanDosen = List.unmodifiable(hasil);
    } on ApiException catch (e) {
      _errorPermintaanDosen = e.pesan;
    } finally {
      _memuatPermintaanDosen = false;
      if (!_disposed) notifyListeners();
    }
  }

  Future<void> ajukan({required int slotId, required String topik, String? tautanDokumen}) async {
    final api = _api;
    if (api != null) {
      await _kirimKeApi(
        () => api.ajukan(
          slotId: slotId,
          mahasiswa: mahasiswa,
          nim: nim,
          topik: topik,
          tautanDokumen: tautanDokumen,
        ),
        lemparError: true,
      );
      return;
    }

    final topikBersih = topik.trim();
    if (topikBersih.isEmpty) {
      _gagalLokal('Topik bimbingan wajib diisi.', lemparStatus: 400);
    }
    final slotDipilih = _cariSlot(slotId);
    if (slotDipilih == null) {
      _gagalLokal('Slot tidak ditemukan.', lemparStatus: 404);
    }
    final sudahTerisi = slotDipilih.terisi ||
        _daftar.any(
          (b) =>
              b.slotId == slotId &&
              (b.status == StatusBimbingan.diajukan ||
                  b.status == StatusBimbingan.disetujui ||
                  b.status == StatusBimbingan.selesai),
        );
    if (sudahTerisi) {
      _gagalLokal('Slot sudah terisi.', lemparStatus: 409);
    }

    final idBaru = _daftar.isEmpty ? 1 : _daftar.map((b) => b.id).reduce((a, b) => a > b ? a : b) + 1;
    final waktu = DateTime.now().toUtc().toIso8601String();
    final jadwal = JadwalBimbingan(
      tanggal: slotDipilih.tanggal,
      jamMulai: slotDipilih.jamMulai,
      jamSelesai: slotDipilih.jamSelesai,
      lokasi: slotDipilih.lokasi,
    );
    final baru = Bimbingan(
      id: idBaru,
      slotId: slotId,
      slot: jadwal,
      mahasiswa: mahasiswa,
      nim: nim,
      topik: topikBersih,
      tautanDokumen: tautanDokumen,
      status: StatusBimbingan.diajukan,
      alasanTolak: null,
      catatan: null,
      tindakLanjut: const [],
      dibuat: waktu,
      diubah: waktu,
      kesiapan: _hitungKesiapanUntuk(nim: nim, jadwal: jadwal, idTarget: idBaru),
    );

    _slot = List.unmodifiable([
      for (final s in _slot)
        if (s.id == slotId)
          Slot(
            id: s.id,
            dosen: s.dosen,
            tanggal: s.tanggal,
            jamMulai: s.jamMulai,
            jamSelesai: s.jamSelesai,
            lokasi: s.lokasi,
            terisi: true,
          )
        else
          s,
    ]);
    _daftar = List.unmodifiable([baru, ..._daftar]);
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Future<bool> ubahStatus({
    required int id,
    required StatusBimbingan status,
    String? alasanTolak,
    String? catatan,
    List<String> tindakLanjut = const [],
  }) async {
    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return false;
    }

    final validasi = _validasiTransisi(
      target.status,
      status,
      alasanTolak: alasanTolak,
      catatan: catatan,
    );
    if (validasi != null) {
      _setError(validasi);
      return false;
    }

    final api = _api;
    if (api != null) {
      return _kirimKeApi(
        () => api.ubahStatus(
          id: id,
          status: status,
          dosen: status == StatusBimbingan.dibatalkan ? null : dosen,
          nim: status == StatusBimbingan.dibatalkan ? nim : null,
          alasanTolak: alasanTolak?.trim(),
          catatan: catatan?.trim(),
          tindakLanjut: tindakLanjut,
        ),
      );
    }

    final butirBaru = status == StatusBimbingan.selesai
        ? [for (final teks in tindakLanjut) TindakLanjut(teks: teks, selesai: false)]
        : target.tindakLanjut;
    final diperbarui = _salinBimbingan(
      target,
      status: status,
      alasanTolak: status == StatusBimbingan.ditolak ? alasanTolak!.trim() : target.alasanTolak,
      catatan: status == StatusBimbingan.selesai ? catatan!.trim() : target.catatan,
      tindakLanjut: butirBaru,
    );

    _perbaruiDaftarDanSlot(diperbarui);
    return true;
  }

  Future<bool> batalkan(int id) {
    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return Future.value(false);
    }
    if (target.nim != nim) {
      _setError('Hanya mahasiswa pengaju yang dapat membatalkan.');
      return Future.value(false);
    }
    return ubahStatus(id: id, status: StatusBimbingan.dibatalkan);
  }

  Future<bool> simpanCatatan({
    required int id,
    required String catatan,
    List<String> tindakLanjut = const [],
  }) async {
    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return false;
    }
    final catatanBersih = catatan.trim();
    if (catatanBersih.isEmpty) {
      _setError('Catatan bimbingan wajib diisi.');
      return false;
    }
    if (target.status == StatusBimbingan.disetujui) {
      return ubahStatus(
        id: id,
        status: StatusBimbingan.selesai,
        catatan: catatanBersih,
        tindakLanjut: tindakLanjut,
      );
    }
    if (target.status != StatusBimbingan.selesai) {
      _setError('Catatan hanya dapat disimpan untuk bimbingan disetujui atau selesai.');
      return false;
    }

    final api = _api;
    if (api != null) {
      return _kirimKeApi(
        () => api.simpanCatatan(
          id: id,
          dosen: dosen,
          catatan: catatanBersih,
          tindakLanjut: tindakLanjut,
        ),
      );
    }

    final butir = tindakLanjut.isEmpty
        ? target.tindakLanjut
        : [for (final teks in tindakLanjut) TindakLanjut(teks: teks, selesai: false)];
    _perbaruiDaftarDanSlot(_salinBimbingan(target, catatan: catatanBersih, tindakLanjut: butir));
    return true;
  }

  Future<bool> centangTindakLanjut({
    required int id,
    required int butir,
    required bool selesai,
  }) async {
    final api = _api;
    if (api != null) {
      return _kirimKeApi(
        () => api.centangTindakLanjut(id: id, nim: nim, butir: butir, selesai: selesai),
      );
    }

    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return false;
    }
    if (target.status != StatusBimbingan.selesai) {
      _setError('Tindak lanjut hanya dapat dicentang pada bimbingan selesai.');
      return false;
    }
    if (butir < 0 || butir >= target.tindakLanjut.length) {
      _setError('Nomor butir tindak lanjut tidak valid.');
      return false;
    }

    final daftarButir = [
      for (var i = 0; i < target.tindakLanjut.length; i++)
        if (i == butir)
          TindakLanjut(teks: target.tindakLanjut[i].teks, selesai: selesai)
        else
          target.tindakLanjut[i],
    ];
    _perbaruiDaftarDanSlot(_salinBimbingan(target, tindakLanjut: daftarButir));
    return true;
  }

  Future<bool> _kirimKeApi(Future<Bimbingan> Function() kirim, {bool lemparError = false}) async {
    if (_memuat || _menyimpan) {
      const err = ApiException('Tunggu hingga proses sebelumnya selesai.');
      _setError(err.pesan);
      if (lemparError) throw err;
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
      return true;
    } on ApiException catch (e) {
      _error = e.pesan;
      if (lemparError) rethrow;
      return false;
    } finally {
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
        _salinBimbingan(
          b,
          kesiapan: _hitungKesiapanUntuk(
            nim: b.nim,
            jadwal: b.slot,
            idTarget: b.id,
            sumber: daftarSementara,
          ),
        ),
    ]);
    _permintaanDosen = List.unmodifiable([
      for (final b in _permintaanDosen)
        if (b.id == diperbarui.id) diperbarui else b,
    ]);

    final bebaskanSlot =
        diperbarui.status == StatusBimbingan.ditolak ||
        diperbarui.status == StatusBimbingan.dibatalkan;
    _slot = List.unmodifiable([
      for (final s in _slot)
        if (s.id == diperbarui.slotId)
          Slot(
            id: s.id,
            dosen: s.dosen,
            tanggal: s.tanggal,
            jamMulai: s.jamMulai,
            jamSelesai: s.jamSelesai,
            lokasi: s.lokasi,
            terisi: !bebaskanSlot,
          )
        else
          s,
    ]);
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Kesiapan? _hitungKesiapanUntuk({
    required String nim,
    required JadwalBimbingan jadwal,
    required int idTarget,
    List<Bimbingan>? sumber,
  }) {
    final kandidat = (sumber ?? _daftar).where(
      (b) =>
          b.nim == nim &&
          b.status == StatusBimbingan.selesai &&
          b.tindakLanjut.isNotEmpty &&
          _lebihAwal(b.slot, b.id, jadwal, idTarget),
    );
    if (kandidat.isEmpty) return null;
    final terbaru = kandidat.reduce((a, b) => _lebihAwal(a.slot, a.id, b.slot, b.id) ? b : a);
    return Kesiapan(
      selesai: terbaru.tindakLanjut.where((t) => t.selesai).length,
      total: terbaru.tindakLanjut.length,
      dariBimbinganId: terbaru.id,
    );
  }

  bool _lebihAwal(JadwalBimbingan a, int idA, JadwalBimbingan b, int idB) {
    final cmpTanggal = a.tanggal.compareTo(b.tanggal);
    if (cmpTanggal != 0) return cmpTanggal < 0;
    final cmpJam = a.jamMulai.compareTo(b.jamMulai);
    if (cmpJam != 0) return cmpJam < 0;
    return idA < idB;
  }

  String? _validasiTransisi(
    StatusBimbingan dari,
    StatusBimbingan ke, {
    String? alasanTolak,
    String? catatan,
  }) {
    final sah = switch ((dari, ke)) {
      (StatusBimbingan.diajukan, StatusBimbingan.disetujui) => true,
      (StatusBimbingan.diajukan, StatusBimbingan.ditolak) => true,
      (StatusBimbingan.diajukan, StatusBimbingan.dibatalkan) => true,
      (StatusBimbingan.disetujui, StatusBimbingan.selesai) => true,
      _ => false,
    };
    if (!sah) {
      return 'Perpindahan status dari ${dari.name} ke ${ke.name} tidak sah.';
    }
    if (ke == StatusBimbingan.ditolak && (alasanTolak == null || alasanTolak.trim().isEmpty)) {
      return 'Alasan penolakan wajib diisi.';
    }
    if (ke == StatusBimbingan.selesai && (catatan == null || catatan.trim().isEmpty)) {
      return 'Catatan bimbingan wajib diisi.';
    }
    return null;
  }

  Bimbingan _salinBimbingan(
    Bimbingan b, {
    StatusBimbingan? status,
    String? alasanTolak,
    String? catatan,
    List<TindakLanjut>? tindakLanjut,
    Kesiapan? kesiapan,
  }) => Bimbingan(
    id: b.id,
    slotId: b.slotId,
    slot: b.slot,
    mahasiswa: b.mahasiswa,
    nim: b.nim,
    topik: b.topik,
    tautanDokumen: b.tautanDokumen,
    status: status ?? b.status,
    alasanTolak: alasanTolak ?? b.alasanTolak,
    catatan: catatan ?? b.catatan,
    tindakLanjut: tindakLanjut ?? b.tindakLanjut,
    dibuat: b.dibuat,
    diubah: DateTime.now().toUtc().toIso8601String(),
    kesiapan: kesiapan ?? b.kesiapan,
  );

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
