part of 'bimbingan_store.dart';

/// Aksi pengajuan, keputusan dosen, dan pembatalan pada [BimbinganStore].
extension AksiBimbinganStore on BimbinganStore {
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
    _siarkan();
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

    if (status == StatusBimbingan.tidakHadir && !sudahMulai(target)) {
      _setError('Bimbingan belum dimulai.');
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

  /// Benar bila jam mulai slot [b] sudah lewat menurut jam store.
  bool sudahMulai(Bimbingan b) => !waktuMulai(b.slot.tanggal, b.slot.jamMulai).isAfter(_sekarang());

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
}
