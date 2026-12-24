import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';

Bimbingan? sumberKesiapan(BimbinganStore store, {required String? dosen, Slot? jadwal}) {
  if (dosen == null) return null;
  final kandidat =
      [
        for (final bimbingan in store.daftar)
          if (bimbingan.nim == store.nim &&
              bimbingan.dosen == dosen &&
              bimbingan.status == StatusBimbingan.selesai &&
              (jadwal == null || _sebelum(bimbingan.slot, jadwal)))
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
