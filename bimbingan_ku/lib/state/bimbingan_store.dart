import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:flutter/foundation.dart';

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

  /// Dipanggil setelah pemuatan berhasil, dengan daftar bimbingan terbaru.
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
    _daftar = List.unmodifiable(buatBimbinganContoh(mahasiswa: mahasiswa, nim: nim));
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
      _slot = List.unmodifiable(await api.daftarSlot());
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
    try {
      await saatDimuat?.call(daftar);
    } catch (e) {
      debugPrint('Notifikasi gagal diproses: $e');
    }
  }

  Future<void> muatPermintaanDosen() async {
    if (_memuatPermintaanDosen || _disposed) return;
    _memuatPermintaanDosen = true;
    _versi++;
    _errorPermintaanDosen = null;
    notifyListeners();
    try {
      final api = _api;
      final hasil = api == null
          ? buatBimbinganContoh(mahasiswa: mahasiswa, nim: nim)
          : await api.daftarPermintaanDosen(dosen);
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
    final sudahTerisi =
        slotDipilih.terisi || _daftar.any((b) => b.slotId == slotId && menempatiSlot(b.status));
    if (sudahTerisi) {
      _gagalLokal('Slot sudah terisi.', lemparStatus: 409);
    }
    // Sama dengan server: satu mahasiswa hanya boleh punya satu pengajuan aktif yang belum dimulai.
    final sudahAda = _daftar.any(
      (b) =>
          b.nim == nim &&
          (b.status == StatusBimbingan.diajukan || b.status == StatusBimbingan.disetujui) &&
          waktuMulai(b.slot.tanggal, b.slot.jamMulai).isAfter(_sekarang()),
    );
    if (sudahAda) {
      _gagalLokal(
        'Masih ada pengajuan bimbingan yang aktif. Selesaikan atau batalkan dulu sebelum mengajukan lagi',
        lemparStatus: 409,
      );
    }

    final idBaru = _daftar.isEmpty
        ? 1
        : _daftar.map((b) => b.id).reduce((a, b) => a > b ? a : b) + 1;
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
      kesiapan: hitungKesiapan(_daftar, nim: nim, jadwal: jadwal, idTarget: idBaru),
    );

    _slot = tandaiSlot(_slot, slotId, terisi: true);
    _daftar = List.unmodifiable([baru, ..._daftar]);
    _error = null;
    if (!_disposed) notifyListeners();
  }

  Future<bool> ubahStatus({
    required int id,
    required StatusBimbingan status,
    String? alasanTolak,
    String? alasanBatal,
    bool olehDosen = false,
    String? catatan,
    List<String> tindakLanjut = const [],
  }) async {
    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return false;
    }

    final validasi = validasiTransisi(
      target.status,
      status,
      alasanTolak: alasanTolak,
      alasanBatal: alasanBatal,
      catatan: catatan,
    );
    if (validasi != null) {
      _setError(validasi);
      return false;
    }

    final batalMahasiswa = status == StatusBimbingan.dibatalkan && !olehDosen;
    final api = _api;
    if (api != null) {
      return _kirimKeApi(
        () => api.ubahStatus(
          id: id,
          status: status,
          dosen: batalMahasiswa ? null : dosen,
          nim: batalMahasiswa ? nim : null,
          alasanTolak: alasanTolak?.trim(),
          alasanBatal: alasanBatal?.trim(),
          catatan: catatan?.trim(),
          tindakLanjut: tindakLanjut,
        ),
      );
    }

    final butirBaru = status == StatusBimbingan.selesai
        ? [for (final teks in tindakLanjut) TindakLanjut(teks: teks, selesai: false)]
        : target.tindakLanjut;
    final diperbarui = salinBimbingan(
      target,
      status: status,
      alasanTolak: status == StatusBimbingan.ditolak ? alasanTolak!.trim() : target.alasanTolak,
      alasanBatal: alasanBatal?.trim(),
      dibatalkanOleh: status != StatusBimbingan.dibatalkan
          ? null
          : (olehDosen ? 'dosen' : 'mahasiswa'),
      catatan: status == StatusBimbingan.selesai ? catatan!.trim() : target.catatan,
      tindakLanjut: butirBaru,
    );

    _perbaruiDaftarDanSlot(diperbarui);
    return true;
  }

  /// Pembatalan oleh mahasiswa; [alasan] wajib bila sudah disetujui.
  Future<bool> batalkan(int id, {String? alasan}) {
    final target = _cariBimbingan(id);
    if (target == null) {
      _setError('Bimbingan tidak ditemukan.');
      return Future.value(false);
    }
    if (target.nim != nim) {
      _setError('Hanya mahasiswa pengaju yang dapat membatalkan.');
      return Future.value(false);
    }
    return ubahStatus(id: id, status: StatusBimbingan.dibatalkan, alasanBatal: alasan);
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
    _perbaruiDaftarDanSlot(salinBimbingan(target, catatan: catatanBersih, tindakLanjut: butir));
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
    _perbaruiDaftarDanSlot(salinBimbingan(target, tindakLanjut: daftarButir));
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
