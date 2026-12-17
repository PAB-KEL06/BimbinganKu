import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';

/// Membandingkan data terbaru dengan yang terakhir dilihat, lalu mengirim notifikasi lokal:
/// perubahan status oleh dosen dan pengingat sehari sebelum jadwal (docs laporan Bagian 8.5).
class PemeriksaNotifikasi {
  PemeriksaNotifikasi(this._layanan, this._pengaturan, {DateTime Function()? sekarang})
    : _sekarang = sekarang ?? DateTime.now;

  final LayananNotifikasi _layanan;
  final Pengaturan _pengaturan;
  final DateTime Function() _sekarang;

  final _statusTerlihat = <int, StatusBimbingan>{};
  final _diingatkan = <int>{};
  bool _pemuatanPertama = true;

  static const _dilaporkan = {
    StatusBimbingan.disetujui,
    StatusBimbingan.ditolak,
    StatusBimbingan.selesai,
  };

  /// Dipanggil setiap daftar bimbingan selesai dimuat. Data tetap dicatat walau sakelar mati.
  void periksa(List<Bimbingan> daftar) {
    final pertama = _pemuatanPertama;
    _pemuatanPertama = false;
    for (final b in daftar) {
      final sebelumnya = _statusTerlihat[b.id];
      _statusTerlihat[b.id] = b.status;
      if (!pertama && sebelumnya != null && sebelumnya != b.status) _kabarkanStatus(b);
    }
    _ingatkanH1(daftar);
  }

  void _kabarkanStatus(Bimbingan b) {
    if (!_pengaturan.notifikasiStatus || !_dilaporkan.contains(b.status)) return;
    final jadwal =
        '${formatJadwal(b.slot.tanggal, b.slot.jamMulai, b.slot.jamSelesai)}, ${b.slot.lokasi}';
    final (judul, isi) = switch (b.status) {
      StatusBimbingan.disetujui => ('Bimbingan disetujui', '"${b.topik}" pada $jadwal.'),
      StatusBimbingan.ditolak => (
        'Bimbingan ditolak',
        '"${b.topik}" ditolak${b.alasanTolak == null ? '' : ': ${b.alasanTolak}'}.',
      ),
      _ => ('Catatan bimbingan tersedia', 'Hasil "${b.topik}" sudah dicatat dosen.'),
    };
    _layanan.tampilkan(judul: judul, isi: isi);
  }

  void _ingatkanH1(List<Bimbingan> daftar) {
    if (!_pengaturan.pengingatH1) return;
    final sekarang = _sekarang();
    final besok = DateTime(sekarang.year, sekarang.month, sekarang.day + 1);
    for (final b in daftar) {
      if (b.status != StatusBimbingan.disetujui || _diingatkan.contains(b.id)) continue;
      if (DateTime.parse(b.slot.tanggal) != besok) continue;
      _diingatkan.add(b.id);
      final belum = b.kesiapan == null ? 0 : b.kesiapan!.total - b.kesiapan!.selesai;
      final tambahan = belum > 0 ? ' $belum tindak lanjut belum selesai.' : '';
      _layanan.tampilkan(
        judul: 'Bimbingan besok',
        isi:
            '"${b.topik}" ${formatJadwal(b.slot.tanggal, b.slot.jamMulai, b.slot.jamSelesai)}, '
            '${b.slot.lokasi}.$tambahan',
      );
    }
  }
}
