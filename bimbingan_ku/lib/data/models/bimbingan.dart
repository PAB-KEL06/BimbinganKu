import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';

/// Jadwal slot yang disertakan server di tiap bimbingan (tanpa id, dosen, dan terisi).
class JadwalBimbingan {
  const JadwalBimbingan({
    required this.tanggal,
    required this.jamMulai,
    required this.jamSelesai,
    required this.lokasi,
  });

  factory JadwalBimbingan.fromJson(Map<String, dynamic> json) => JadwalBimbingan(
    tanggal: json['tanggal'] as String,
    jamMulai: json['jamMulai'] as String,
    jamSelesai: json['jamSelesai'] as String,
    lokasi: json['lokasi'] as String,
  );

  final String tanggal;
  final String jamMulai;
  final String jamSelesai;
  final String lokasi;

  Map<String, dynamic> toJson() => {
    'tanggal': tanggal,
    'jamMulai': jamMulai,
    'jamSelesai': jamSelesai,
    'lokasi': lokasi,
  };
}

/// Progres tindak lanjut bimbingan sebelumnya; dihitung server, hanya ada di respons.
class Kesiapan {
  const Kesiapan({required this.selesai, required this.total, required this.dariBimbinganId});

  factory Kesiapan.fromJson(Map<String, dynamic> json) => Kesiapan(
    selesai: json['selesai'] as int,
    total: json['total'] as int,
    dariBimbinganId: json['dariBimbinganId'] as int,
  );

  final int selesai;
  final int total;
  final int dariBimbinganId;
}

class Bimbingan {
  const Bimbingan({
    required this.id,
    required this.slotId,
    required this.slot,
    this.dosen,
    required this.mahasiswa,
    required this.nim,
    required this.topik,
    required this.tautanDokumen,
    required this.status,
    required this.alasanTolak,
    this.alasanBatal,
    this.dibatalkanOleh,
    required this.catatan,
    required this.tindakLanjut,
    required this.dibuat,
    required this.diubah,
    required this.kesiapan,
  });

  factory Bimbingan.fromJson(Map<String, dynamic> json) => Bimbingan(
    id: json['id'] as int,
    slotId: json['slotId'] as int,
    slot: JadwalBimbingan.fromJson(json['slot'] as Map<String, dynamic>),
    dosen: json['dosen'] as String?,
    mahasiswa: json['mahasiswa'] as String,
    nim: json['nim'] as String,
    topik: json['topik'] as String,
    tautanDokumen: json['tautanDokumen'] as String?,
    status: StatusBimbingan.fromJson(json['status']),
    alasanTolak: json['alasanTolak'] as String?,
    alasanBatal: json['alasanBatal'] as String?,
    dibatalkanOleh: json['dibatalkanOleh'] as String?,
    catatan: json['catatan'] as String?,
    tindakLanjut: [
      for (final t in json['tindakLanjut'] as List)
        TindakLanjut.fromJson(t as Map<String, dynamic>),
    ],
    dibuat: json['dibuat'] as String,
    diubah: json['diubah'] as String,
    kesiapan: json['kesiapan'] == null
        ? null
        : Kesiapan.fromJson(json['kesiapan'] as Map<String, dynamic>),
  );

  final int id;
  final int slotId;
  final JadwalBimbingan slot;

  /// Nama dosen pemilik slot; tetap ada walau slotnya sudah dihapus.
  final String? dosen;
  final String mahasiswa;
  final String nim;
  final String topik;
  final String? tautanDokumen;
  final StatusBimbingan status;
  final String? alasanTolak;
  final String? alasanBatal;

  /// `mahasiswa` atau `dosen`; null bila tidak dibatalkan.
  final String? dibatalkanOleh;
  final String? catatan;
  final List<TindakLanjut> tindakLanjut;

  /// Waktu ISO 8601 UTC apa adanya dari server.
  final String dibuat;
  final String diubah;
  final Kesiapan? kesiapan;

  /// Siapa yang membatalkan bimbingan disetujui dan alasannya; null bila tanpa alasan.
  String? get keteranganBatal =>
      alasanBatal == null ? null : 'Alasan ${dibatalkanOleh ?? 'pembatalan'}: $alasanBatal';

  /// Tanpa `kesiapan`: nilai itu dihitung server, tidak pernah dikirim balik.
  Map<String, dynamic> toJson() => {
    'id': id,
    'slotId': slotId,
    'slot': slot.toJson(),
    'dosen': ?dosen,
    'mahasiswa': mahasiswa,
    'nim': nim,
    'topik': topik,
    'tautanDokumen': tautanDokumen,
    'status': status.toJson(),
    'alasanTolak': alasanTolak,
    'alasanBatal': ?alasanBatal,
    'dibatalkanOleh': ?dibatalkanOleh,
    'catatan': catatan,
    'tindakLanjut': [for (final t in tindakLanjut) t.toJson()],
    'dibuat': dibuat,
    'diubah': diubah,
  };
}
