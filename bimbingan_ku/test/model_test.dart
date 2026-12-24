import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:flutter_test/flutter_test.dart';

// Bentuk JSON sama dengan respons server (docs/kontrak.md Bagian 1 dan server/data/seed.json).
const slotJson = {
  'id': 2,
  'dosen': 'Dosen Contoh A',
  'tanggal': '2026-12-15',
  'jamMulai': '13.00',
  'jamSelesai': '14.00',
  'lokasi': 'https://meet.example.com/bimbingan',
  'terisi': false,
};

Map<String, Object?> bimbinganJson() => {
  'id': 7,
  'slotId': 1,
  'slot': {
    'tanggal': '2026-12-14',
    'jamMulai': '09.00',
    'jamSelesai': '10.00',
    'lokasi': 'Ruang Dosen 301',
  },
  'dosen': 'Dosen Contoh A',
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Revisi Bab 1',
  'tautanDokumen': 'https://docs.example.com/bab1',
  'status': 'selesai',
  'alasanTolak': null,
  'catatan': 'Lanjut bab 2',
  'tindakLanjut': [
    {'teks': 'Revisi latar belakang', 'selesai': true},
    {'teks': 'Tambah pustaka', 'selesai': false},
    {'teks': 'Kirim ulang', 'selesai': true},
  ],
  'dibuat': '2026-12-09T09:00:00Z',
  'diubah': '2026-12-10T10:30:00Z',
  'kesiapan': {'selesai': 2, 'total': 3, 'dariBimbinganId': 4},
};

void main() {
  group('SCRUM-18 StatusBimbingan', () {
    test('lima status, nama sama dengan nilai di server', () {
      expect(StatusBimbingan.values.map((s) => s.name), [
        'diajukan',
        'disetujui',
        'ditolak',
        'selesai',
        'dibatalkan',
      ]);
    });

    test('fromJson mengenali tiap status dan menolak yang tidak dikenal', () {
      for (final s in StatusBimbingan.values) {
        expect(StatusBimbingan.fromJson(s.name), s);
        expect(s.toJson(), s.name);
      }
      expect(() => StatusBimbingan.fromJson('Selesai'), throwsFormatException);
      expect(() => StatusBimbingan.fromJson(null), throwsFormatException);
    });
  });

  group('SCRUM-18 Slot', () {
    test('fromJson mengisi seluruh field', () {
      final s = Slot.fromJson(slotJson);
      expect(s.id, 2);
      expect(s.dosen, 'Dosen Contoh A');
      expect(s.tanggal, '2026-12-15');
      expect(s.jamMulai, '13.00');
      expect(s.jamSelesai, '14.00');
      expect(s.lokasi, 'https://meet.example.com/bimbingan');
      expect(s.terisi, isFalse);
    });

    test('toJson mengembalikan bentuk yang sama', () {
      expect(Slot.fromJson(slotJson).toJson(), slotJson);
    });

    test('field wajib hilang atau salah tipe: galat, bukan nilai diam-diam', () {
      expect(() => Slot.fromJson({...slotJson}..remove('dosen')), throwsA(anything));
      expect(() => Slot.fromJson({...slotJson, 'terisi': 1}), throwsA(anything));
    });
  });

  group('SCRUM-18 TindakLanjut', () {
    test('fromJson dan toJson bolak-balik', () {
      const json = {'teks': 'Tambah pustaka', 'selesai': false};
      final t = TindakLanjut.fromJson(json);
      expect(t.teks, 'Tambah pustaka');
      expect(t.selesai, isFalse);
      expect(t.toJson(), json);
    });
  });

  group('SCRUM-18 Bimbingan', () {
    test('fromJson mengisi seluruh field dari respons server', () {
      final b = Bimbingan.fromJson(bimbinganJson());
      expect(b.id, 7);
      expect(b.slotId, 1);
      expect(b.slot.tanggal, '2026-12-14');
      expect(b.slot.jamMulai, '09.00');
      expect(b.slot.jamSelesai, '10.00');
      expect(b.slot.lokasi, 'Ruang Dosen 301');
      expect(b.mahasiswa, 'Mahasiswa Contoh');
      expect(b.nim, '0000000000');
      expect(b.topik, 'Revisi Bab 1');
      expect(b.tautanDokumen, 'https://docs.example.com/bab1');
      expect(b.status, StatusBimbingan.selesai);
      expect(b.alasanTolak, isNull);
      expect(b.catatan, 'Lanjut bab 2');
      expect(b.tindakLanjut.map((t) => t.selesai), [true, false, true]);
      expect(b.tindakLanjut[1].teks, 'Tambah pustaka');
      expect(b.dibuat, '2026-12-09T09:00:00Z');
      expect(b.diubah, '2026-12-10T10:30:00Z');
      expect(b.kesiapan?.selesai, 2);
      expect(b.kesiapan?.total, 3);
      expect(b.kesiapan?.dariBimbinganId, 4);
    });

    test('kesiapan null dan field opsional null diterima', () {
      final b = Bimbingan.fromJson({
        ...bimbinganJson(),
        'status': 'diajukan',
        'tautanDokumen': null,
        'catatan': null,
        'tindakLanjut': [],
        'kesiapan': null,
      });
      expect(b.status, StatusBimbingan.diajukan);
      expect(b.tautanDokumen, isNull);
      expect(b.catatan, isNull);
      expect(b.tindakLanjut, isEmpty);
      expect(b.kesiapan, isNull);
    });

    test('toJson memuat field simpanan dan tanpa kesiapan (dihitung server)', () {
      final json = Bimbingan.fromJson(bimbinganJson()).toJson();
      expect(json, {...bimbinganJson()}..remove('kesiapan'));
      expect(json.containsKey('kesiapan'), isFalse);
    });

    test('fromJson lalu toJson lalu fromJson menghasilkan data yang sama', () {
      final awal = Bimbingan.fromJson(bimbinganJson());
      final lagi = Bimbingan.fromJson(awal.toJson());
      expect(lagi.toJson(), awal.toJson());
    });

    test('status tidak dikenal ditolak', () {
      expect(
        () => Bimbingan.fromJson({...bimbinganJson(), 'status': 'menunggu'}),
        throwsFormatException,
      );
    });
  });
}
