part of 'bimbingan_store.dart';

/// Catatan hasil bimbingan dan centang tindak lanjut pada [BimbinganStore].
extension CatatanBimbinganStore on BimbinganStore {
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
}
