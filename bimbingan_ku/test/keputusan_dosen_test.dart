import 'dart:convert';

import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

Map<String, dynamic> _json(int id, {String? status, String? alasan}) {
  final b = buatBimbinganContoh().firstWhere((item) => item.id == id).toJson();
  if (status != null) b['status'] = status;
  if (alasan != null) b['alasanTolak'] = alasan;
  return b;
}

void main() {
  group('keputusan dosen tanpa server', () {
    test(
      'SCRUM-32 setuju mengubah permintaan dosen dan tidak menyentuh daftar mahasiswa',
      () async {
        final store = BimbinganStore.contoh();
        await store.muatPermintaanDosen();

        final berhasil = await store.ubahStatus(id: 105, status: StatusBimbingan.disetujui);

        expect(berhasil, isTrue);
        expect(
          store.permintaanDosen.firstWhere((b) => b.id == 105).status,
          StatusBimbingan.disetujui,
        );
        expect(store.daftar, isEmpty);
      },
    );

    test('SCRUM-32 tolak tanpa alasan ditolak dan status tidak berubah', () async {
      final store = BimbinganStore.contoh();
      await store.muatPermintaanDosen();

      final berhasil = await store.ubahStatus(
        id: 105,
        status: StatusBimbingan.ditolak,
        alasanTolak: '   ',
      );

      expect(berhasil, isFalse);
      expect(store.error, 'Alasan penolakan wajib diisi.');
      expect(store.permintaanDosen.firstWhere((b) => b.id == 105).status, StatusBimbingan.diajukan);
    });

    test('SCRUM-32 tolak dengan alasan menyimpan alasan pada permintaan', () async {
      final store = BimbinganStore.contoh();
      await store.muatPermintaanDosen();

      await store.ubahStatus(
        id: 105,
        status: StatusBimbingan.ditolak,
        alasanTolak: '  Lampirkan dokumen.  ',
      );

      final b = store.permintaanDosen.firstWhere((item) => item.id == 105);
      expect(b.status, StatusBimbingan.ditolak);
      expect(b.alasanTolak, 'Lampirkan dokumen.');
    });
  });

  group('keputusan dosen lewat server', () {
    test('SCRUM-32 PATCH membawa dosen dan hasilnya masuk permintaan dosen saja', () async {
      late http.Request patch;
      final client = MockClient((req) async {
        if (req.method == 'PATCH') {
          patch = req;
          return http.Response(jsonEncode({'data': _json(105, status: 'disetujui')}), 200);
        }
        return http.Response(
          jsonEncode({
            'data': [_json(105)],
          }),
          200,
        );
      });
      final store = BimbinganStore(
        ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
      );
      await store.muatPermintaanDosen();

      final berhasil = await store.ubahStatus(id: 105, status: StatusBimbingan.disetujui);

      expect(berhasil, isTrue);
      expect(patch.url.path, '/api/bimbingan/105');
      expect(jsonDecode(patch.body), {'status': 'disetujui', 'dosen': 'Dr. Rina Amelia'});
      expect(store.permintaanDosen.single.status, StatusBimbingan.disetujui);
      expect(store.daftar, isEmpty);
    });

    test('SCRUM-32 galat 403 dari server dilaporkan dan status tetap diajukan', () async {
      final client = MockClient((req) async {
        if (req.method == 'PATCH') {
          return http.Response(jsonEncode({'error': 'Bukan dosen pemilik slot'}), 403);
        }
        return http.Response(
          jsonEncode({
            'data': [_json(105)],
          }),
          200,
        );
      });
      final store = BimbinganStore(
        ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
      );
      await store.muatPermintaanDosen();

      final berhasil = await store.ubahStatus(id: 105, status: StatusBimbingan.disetujui);

      expect(berhasil, isFalse);
      expect(store.error, 'Bukan dosen pemilik slot');
      expect(store.permintaanDosen.single.status, StatusBimbingan.diajukan);
    });
  });
}
