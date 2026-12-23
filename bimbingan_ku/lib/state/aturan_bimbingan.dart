import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';

/// Aturan murni bimbingan (tanpa state), dipakai [BimbinganStore] pada mode contoh.

/// Status yang menahan slot sehingga tidak bisa diajukan lagi.
bool menempatiSlot(StatusBimbingan status) =>
    status == StatusBimbingan.diajukan ||
    status == StatusBimbingan.disetujui ||
    status == StatusBimbingan.selesai ||
    status == StatusBimbingan.tidakHadir;

String? validasiTransisi(
  StatusBimbingan dari,
  StatusBimbingan ke, {
  String? alasanTolak,
  String? alasanBatal,
  String? catatan,
}) {
  final sah = switch ((dari, ke)) {
    (StatusBimbingan.diajukan, StatusBimbingan.disetujui) => true,
    (StatusBimbingan.diajukan, StatusBimbingan.ditolak) => true,
    (StatusBimbingan.diajukan, StatusBimbingan.dibatalkan) => true,
    (StatusBimbingan.disetujui, StatusBimbingan.selesai) => true,
    (StatusBimbingan.disetujui, StatusBimbingan.dibatalkan) => true,
    (StatusBimbingan.disetujui, StatusBimbingan.tidakHadir) => true,
    _ => false,
  };
  if (!sah) {
    return 'Perpindahan status dari ${dari.name} ke ${ke.name} tidak sah.';
  }
  if (ke == StatusBimbingan.ditolak && (alasanTolak == null || alasanTolak.trim().isEmpty)) {
    return 'Alasan penolakan wajib diisi.';
  }
  if (dari == StatusBimbingan.disetujui &&
      ke == StatusBimbingan.dibatalkan &&
      (alasanBatal == null || alasanBatal.trim().isEmpty)) {
    return 'Alasan pembatalan wajib diisi.';
  }
  if (ke == StatusBimbingan.selesai && (catatan == null || catatan.trim().isEmpty)) {
    return 'Catatan bimbingan wajib diisi.';
  }
  return null;
}

bool lebihAwal(JadwalBimbingan a, int idA, JadwalBimbingan b, int idB) {
  final cmpTanggal = a.tanggal.compareTo(b.tanggal);
  if (cmpTanggal != 0) return cmpTanggal < 0;
  final cmpJam = a.jamMulai.compareTo(b.jamMulai);
  if (cmpJam != 0) return cmpJam < 0;
  return idA < idB;
}

Kesiapan? hitungKesiapan(
  List<Bimbingan> sumber, {
  required String nim,
  required JadwalBimbingan jadwal,
  required int idTarget,
}) {
  final kandidat = sumber.where(
    (b) =>
        b.nim == nim &&
        b.status == StatusBimbingan.selesai &&
        b.tindakLanjut.isNotEmpty &&
        lebihAwal(b.slot, b.id, jadwal, idTarget),
  );
  if (kandidat.isEmpty) return null;
  final terbaru = kandidat.reduce((a, b) => lebihAwal(a.slot, a.id, b.slot, b.id) ? b : a);
  return Kesiapan(
    selesai: terbaru.tindakLanjut.where((t) => t.selesai).length,
    total: terbaru.tindakLanjut.length,
    dariBimbinganId: terbaru.id,
  );
}

Bimbingan salinBimbingan(
  Bimbingan b, {
  StatusBimbingan? status,
  String? alasanTolak,
  String? alasanBatal,
  String? dibatalkanOleh,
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
  alasanBatal: alasanBatal ?? b.alasanBatal,
  dibatalkanOleh: dibatalkanOleh ?? b.dibatalkanOleh,
  catatan: catatan ?? b.catatan,
  tindakLanjut: tindakLanjut ?? b.tindakLanjut,
  dibuat: b.dibuat,
  diubah: DateTime.now().toUtc().toIso8601String(),
  kesiapan: kesiapan ?? b.kesiapan,
);

/// Menyalin [daftar] dengan slot [slotId] ditandai [terisi].
List<Slot> tandaiSlot(List<Slot> daftar, int slotId, {required bool terisi}) => List.unmodifiable([
  for (final s in daftar)
    if (s.id == slotId)
      Slot(
        id: s.id,
        dosen: s.dosen,
        tanggal: s.tanggal,
        jamMulai: s.jamMulai,
        jamSelesai: s.jamSelesai,
        lokasi: s.lokasi,
        terisi: terisi,
      )
    else
      s,
]);
