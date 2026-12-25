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
      dosen: slotDipilih.dosen,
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

  /// Pengaju mengubah topik dan tautan selama pengajuan masih berstatus diajukan.
  Future<bool> ubahPengajuan({required int id, required String topik, String? tautanDokumen}) {
    final target = _cariBimbingan(id);
    final salah = target == null
        ? 'Bimbingan tidak ditemukan.'
        : target.nim != nim
        ? 'Hanya mahasiswa pengaju yang dapat mengubah pengajuan.'
        : target.status != StatusBimbingan.diajukan
        ? 'Hanya pengajuan berstatus diajukan yang dapat diubah.'
        : validasiUbahPengajuan(topik: topik, tautanDokumen: tautanDokumen);
    if (target == null || salah != null) {
      _setError(salah!);
      return Future.value(false);
    }

    final topikBersih = topik.trim();
    final tautan = tautanDokumen?.trim();
    final tautanBersih = tautan == null || tautan.isEmpty ? null : tautan;
    final api = _api;
    if (api != null) {
      return _kirimKeApi(
        () => api.ubahPengajuan(id: id, nim: nim, topik: topikBersih, tautanDokumen: tautanBersih),
      );
    }
    _perbaruiDaftarDanSlot(
      salinBimbingan(
        target,
        topik: topikBersih,
        tautanDokumen: tautanBersih,
        kosongkanTautan: tautanBersih == null,
      ),
    );
    return Future.value(true);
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
}
