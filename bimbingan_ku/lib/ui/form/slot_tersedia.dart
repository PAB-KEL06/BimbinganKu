import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';

/// Slot terbuka yang belum dipakai pengajuan aktif atau selesai dan belum lewat jadwalnya.
List<Slot> slotTersedia({
  required Iterable<Bimbingan> daftar,
  required Iterable<Slot> terbuka,
  required DateTime sekarang,
}) {
  final terpakai = {
    for (final bimbingan in daftar)
      if (switch (bimbingan.status) {
        StatusBimbingan.diajukan ||
        StatusBimbingan.disetujui ||
        StatusBimbingan.selesai ||
        StatusBimbingan.tidakHadir => true,
        _ => false,
      })
        bimbingan.slotId,
  };
  return terbuka
      .where(
        (slot) =>
            !terpakai.contains(slot.id) &&
            jadwalBelumBerakhir(slot.tanggal, slot.jamMulai, sekarang),
      )
      .toList();
}

/// Slot milik [dosen], terurut menurut tanggal lalu jam mulai.
List<Slot> jadwalDosen(Iterable<Slot> tersedia, String? dosen) =>
    tersedia.where((slot) => slot.dosen == dosen).toList()..sort((a, b) {
      final tanggal = a.tanggal.compareTo(b.tanggal);
      return tanggal != 0 ? tanggal : a.jamMulai.compareTo(b.jamMulai);
    });
