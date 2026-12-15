import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';

Bimbingan? sumberKesiapan(
  BimbinganStore store,
  List<Slot> slot, {
  required String? dosen,
  Slot? jadwal,
}) {
  if (dosen == null) return null;
  final pemilikSlot = {
    for (final item in store.slot) item.id: item.dosen,
    for (final item in slot) item.id: item.dosen,
  };
  final riwayat = store.daftar.where((bimbingan) => bimbingan.nim == store.nim);
  final referensi = {
    for (final bimbingan in riwayat)
      if (bimbingan.kesiapan case final kesiapan? when pemilikSlot[bimbingan.slotId] == dosen)
        kesiapan.dariBimbinganId,
  };
  final kandidat =
      [
        for (final bimbingan in riwayat)
          if (bimbingan.status == StatusBimbingan.selesai &&
              (jadwal == null || _sebelum(bimbingan.slot, jadwal)) &&
              (pemilikSlot[bimbingan.slotId] == dosen ||
                  (pemilikSlot[bimbingan.slotId] == null && referensi.contains(bimbingan.id))))
            bimbingan,
      ]..sort((a, b) {
        final tanggal = b.slot.tanggal.compareTo(a.slot.tanggal);
        if (tanggal != 0) return tanggal;
        final jam = b.slot.jamMulai.compareTo(a.slot.jamMulai);
        return jam != 0 ? jam : b.id.compareTo(a.id);
      });
  final terakhir = kandidat.firstOrNull;
  return terakhir != null && terakhir.tindakLanjut.isNotEmpty ? terakhir : null;
}

bool _sebelum(JadwalBimbingan sebelumnya, Slot jadwal) {
  final tanggal = sebelumnya.tanggal.compareTo(jadwal.tanggal);
  return tanggal < 0 || (tanggal == 0 && sebelumnya.jamMulai.compareTo(jadwal.jamMulai) <= 0);
}
