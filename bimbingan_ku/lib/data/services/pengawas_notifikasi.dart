import 'dart:convert';

import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:shared_preferences/shared_preferences.dart';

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
/// Tanpa catatan sebelumnya, pemanggilan pertama hanya mencatat status. Perbuatan
/// pengguna sendiri tidak diberitahukan; [untukDosen] menambah kabar pengajuan baru.
/// Jika sakelar mati, data tetap dicatat tetapi notifikasi tidak dikirim. Pengingat H-1
/// dijadwalkan 24 jam sebelum mulai; bila aplikasi baru dibuka pada H-1, langsung
/// tampil sekali. Dengan [kunciSimpan], catatannya bertahan setelah restart.
class PengawasNotifikasiBimbingan {
  PengawasNotifikasiBimbingan({
    required this.layanan,
    Pengaturan? pengaturan,
    bool Function()? notifikasiAktif,
    bool Function()? pengingatAktif,
    DateTime Function()? sekarang,
    this.kunciSimpan,
    this.untukDosen = false,
  }) : _notifikasiAktif = notifikasiAktif ?? (() => pengaturan?.notifikasiStatus ?? true),
       _pengingatAktif = pengingatAktif ?? (() => pengaturan?.pengingatH1 ?? true),
       _sekarang = sekarang ?? DateTime.now;

  final LayananNotifikasi layanan;
  final bool Function() _notifikasiAktif;
  final bool Function() _pengingatAktif;
  final DateTime Function() _sekarang;

  /// Pembeda catatan antar akun di perangkat yang sama.
  final String? kunciSimpan;
  final bool untukDosen;

  Future<void> _antrean = Future.value();

  bool _pernahMuat = false;
  Map<int, StatusBimbingan> _statusTerakhir = <int, StatusBimbingan>{};
  final Set<String> _pengingatTercatat = <String>{};

  /// Status terakhir yang dicatat, untuk pengujian.
  Map<int, StatusBimbingan> get statusTerakhir => Map.unmodifiable(_statusTerakhir);

  bool get pernahMuat => _pernahMuat;

  /// Memproses [daftar] hasil pemuatan terbaru, satu per satu agar tidak dobel.
  Future<void> perbarui(List<Bimbingan> daftar) {
    final kerja = _antrean.then((_) => _proses(daftar));
    _antrean = kerja.catchError((_) {});
    return kerja;
  }

  Future<void> _proses(List<Bimbingan> daftar) async {
    final kunciPrefs = kunciSimpan == null ? null : 'notif.status.$kunciSimpan';
    final prefs = kunciPrefs == null ? null : await SharedPreferences.getInstance();
    final tersimpan = _pernahMuat ? null : prefs?.getString(kunciPrefs!);
    if (tersimpan != null) {
      _statusTerakhir = {
        for (final e in (jsonDecode(tersimpan) as Map<String, dynamic>).entries)
          int.parse(e.key): StatusBimbingan.fromJson(e.value),
      };
    }
    final adaAcuan = _pernahMuat || tersimpan != null;
    _pernahMuat = true;

    if (adaAcuan && _notifikasiAktif()) {
      for (final bimbingan in daftar) {
        final kabar = _kabar(bimbingan, _statusTerakhir[bimbingan.id]);
        // Id bimbingan, agar kabar bimbingan lain tidak tertimpa setelah aplikasi dinyalakan ulang.
        if (kabar != null) {
          await layanan.tampilkan(judul: kabar.$1, isi: kabar.$2, id: bimbingan.id);
        }
      }
    }

    _statusTerakhir = {for (final bimbingan in daftar) bimbingan.id: bimbingan.status};
    await prefs?.setString(
      kunciPrefs!,
      jsonEncode({for (final e in _statusTerakhir.entries) '${e.key}': e.value.toJson()}),
    );
    await _perbaruiPengingat(daftar);
  }

  /// Judul dan isi notifikasi untuk [bimbingan], atau null bila tidak perlu.
  (String, String)? _kabar(Bimbingan bimbingan, StatusBimbingan? sebelumnya) {
    final status = bimbingan.status;
    if (sebelumnya == null) {
      if (!untukDosen || status != StatusBimbingan.diajukan) return null;
      final jadwal = bimbingan.slot;
      return (
        'Pengajuan bimbingan baru',
        '${bimbingan.mahasiswa}: "${bimbingan.topik}", '
            '${formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai)}.',
      );
    }
    if (sebelumnya == status) return null;
    final batal = status == StatusBimbingan.dibatalkan;
    final olehSendiri = batal && bimbingan.dibatalkanOleh == (untukDosen ? 'dosen' : 'mahasiswa');
    // Selain pembatalan mahasiswa, perubahan status dibuat oleh dosen sendiri.
    if (olehSendiri || (untukDosen && !batal)) return null;
    final alasan = bimbingan.keteranganBatal;
    return (
      'Status bimbingan berubah',
      'Bimbingan "${bimbingan.topik}" kini ${labelStatusBimbingan(status)}.'
          '${alasan == null ? '' : ' $alasan'}',
    );
  }

  Future<void> _perbaruiPengingat(List<Bimbingan> daftar) async {
    if (!_pengingatAktif()) return layanan.aturTerjadwal(const []);
    final kunciPrefs = kunciSimpan == null ? null : 'notif.pengingat.$kunciSimpan';
    final prefs = kunciPrefs == null ? null : await SharedPreferences.getInstance();
    if (prefs != null) _pengingatTercatat.addAll(prefs.getStringList(kunciPrefs!) ?? const []);

    final sekarang = _sekarang();
    final besok = _tanggalBesok(sekarang);
    final terjadwal = <PengingatTerjadwal>[];
    for (final bimbingan in daftar) {
      if (bimbingan.status != StatusBimbingan.disetujui) continue;
      final mulai = waktuMulai(bimbingan.slot.tanggal, bimbingan.slot.jamMulai);
      if (!mulai.isAfter(sekarang)) continue;

      final kunci = '${bimbingan.id}:${bimbingan.slot.tanggal}';
      final waktu = mulai.subtract(const Duration(days: 1));
      final isi = isiPengingatH1(bimbingan, sumber: daftar);
      const judul = 'Pengingat bimbingan besok';
      // Hanya yang sudah ditampilkan yang dicatat: jadwal yang belum berbunyi boleh disusun ulang.
      if (_pengingatTercatat.contains(kunci)) continue;
      if (_samaTanggal(DateTime.parse(bimbingan.slot.tanggal), besok)) {
        _pengingatTercatat.add(kunci);
        // Id sama dengan jadwalnya, agar alarm yang sudah berbunyi diganti, bukan ditumpuk.
        await layanan.tampilkan(judul: judul, isi: isi, id: idPengingat(bimbingan.id));
      } else if (waktu.isAfter(sekarang)) {
        terjadwal.add((id: bimbingan.id, judul: judul, isi: isi, waktu: waktu));
      }
    }
    // Diperiksa lagi: sakelar atau sesi dapat berubah selama menunggu di atas.
    await layanan.aturTerjadwal(_pengingatAktif() ? terjadwal : const []);
    await prefs?.setStringList(kunciPrefs!, _pengingatTercatat.toList());
  }

  DateTime _tanggalBesok(DateTime sekarang) {
    final besok = sekarang.add(const Duration(days: 1));
    return DateTime(besok.year, besok.month, besok.day);
  }

  bool _samaTanggal(DateTime a, DateTime b) =>
      a.year == b.year && a.month == b.month && a.day == b.day;
}
