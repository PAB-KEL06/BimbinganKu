import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';

/// Label status yang ramah pengguna (huruf pertama kapital).
String labelStatusBimbingan(StatusBimbingan status) {
  final nama = status.name;
  return '${nama[0].toUpperCase()}${nama.substring(1)}';
}

/// Isi pengingat H-1: jadwal, lokasi, dan ringkasan tindak lanjut belum selesai.
///
/// Butir yang belum selesai diambil dari bimbingan ini dan, bila ada, dari
/// bimbingan sumber [Kesiapan.dariBimbinganId].
String isiPengingatH1(Bimbingan bimbingan, {Iterable<Bimbingan> sumber = const []}) {
  final jadwal = bimbingan.slot;
  final isi = StringBuffer(
    '${bimbingan.topik}: '
    '${formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai)}, '
    '${jadwal.lokasi}.',
  );
  final tertunda = <String>[
    for (final item in bimbingan.tindakLanjut)
      if (!item.selesai) item.teks,
  ];
  final kesiapan = bimbingan.kesiapan;
  if (kesiapan != null) {
    for (final lain in sumber) {
      if (lain.id != kesiapan.dariBimbinganId) continue;
      for (final item in lain.tindakLanjut) {
        if (!item.selesai && !tertunda.contains(item.teks)) tertunda.add(item.teks);
      }
    }
  }
  if (tertunda.isEmpty) {
    isi.write(' Tindak lanjut belum selesai: tidak ada.');
  } else {
    isi.write(' Tindak lanjut belum selesai (${tertunda.length}): ${tertunda.join(', ')}.');
  }
  if (kesiapan != null) {
    isi.write(' Kesiapan: ${kesiapan.selesai}/${kesiapan.total} tindak lanjut selesai.');
  }
  return isi.toString();
}

/// Membandingkan data terbaru dengan data terakhir dilihat.
///
/// Pemanggilan pertama hanya mencatat status (tanpa notifikasi). Jika sakelar
/// mati, data tetap dicatat tetapi notifikasi tidak dikirim. Pengingat H-1
/// dikirim sekali per bimbingan per tanggal, mulai pemuatan setelah yang pertama.
class PengawasNotifikasiBimbingan {
  PengawasNotifikasiBimbingan({
    required this.layanan,
    Pengaturan? pengaturan,
    bool Function()? notifikasiAktif,
    bool Function()? pengingatAktif,
    DateTime Function()? sekarang,
  }) : _notifikasiAktif = notifikasiAktif ?? (() => pengaturan?.notifikasiStatus ?? true),
       _pengingatAktif = pengingatAktif ?? (() => pengaturan?.pengingatH1 ?? true),
       _sekarang = sekarang ?? DateTime.now;

  final LayananNotifikasi layanan;
  final bool Function() _notifikasiAktif;
  final bool Function() _pengingatAktif;
  final DateTime Function() _sekarang;

  bool _pernahMuat = false;
  Map<int, StatusBimbingan> _statusTerakhir = <int, StatusBimbingan>{};
  final Set<String> _pengingatTercatat = <String>{};

  /// Status terakhir yang dicatat, untuk pengujian.
  Map<int, StatusBimbingan> get statusTerakhir => Map.unmodifiable(_statusTerakhir);

  bool get pernahMuat => _pernahMuat;

  /// Memproses [daftar] hasil pemuatan terbaru.
  Future<void> perbarui(List<Bimbingan> daftar) async {
    final statusSekarang = <int, StatusBimbingan>{
      for (final bimbingan in daftar) bimbingan.id: bimbingan.status,
    };
    final pertama = !_pernahMuat;
    _pernahMuat = true;

    if (!pertama && _notifikasiAktif()) {
      for (final bimbingan in daftar) {
        final sebelumnya = _statusTerakhir[bimbingan.id];
        if (sebelumnya == null || sebelumnya == bimbingan.status) continue;
        await layanan.tampilkan(
          judul: 'Status bimbingan berubah',
          isi:
              'Bimbingan "${bimbingan.topik}" kini ${labelStatusBimbingan(bimbingan.status)}.',
        );
      }
    }

    _statusTerakhir = statusSekarang;
    await _perbaruiPengingat(daftar, pertama: pertama);
  }

  Future<void> _perbaruiPengingat(List<Bimbingan> daftar, {required bool pertama}) async {
    final besok = _tanggalBesok(_sekarang());
    for (final bimbingan in daftar) {
      if (bimbingan.status != StatusBimbingan.disetujui) continue;
      if (!_samaTanggal(DateTime.parse(bimbingan.slot.tanggal), besok)) continue;

      final kunci = '${bimbingan.id}:${bimbingan.slot.tanggal}';
      if (_pengingatTercatat.contains(kunci)) continue;
      if (pertama || !_pengingatAktif()) {
        if (!pertama) _pengingatTercatat.add(kunci);
        continue;
      }
      _pengingatTercatat.add(kunci);
      await layanan.tampilkan(judul: 'Pengingat bimbingan besok', isi: isiPengingatH1(bimbingan, sumber: daftar));
    }
  }

  DateTime _tanggalBesok(DateTime sekarang) {
    final besok = sekarang.add(const Duration(days: 1));
    return DateTime(besok.year, besok.month, besok.day);
  }

  bool _samaTanggal(DateTime a, DateTime b) => a.year == b.year && a.month == b.month && a.day == b.day;
}
