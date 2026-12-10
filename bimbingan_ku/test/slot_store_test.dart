import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('SlotStore memuat data contoh dan memfilter slot terbuka', () {
    final store = SlotStore()..muatDataContoh();

    expect(store.daftar.length, 3);
    expect(store.slotTerbuka.length, 2);
    expect(store.error, isNull);
  });

  test('SlotService melempar ApiException 409 saat jadwal slot bentrok', () async {
    final client = MockClient((_) async {
      return http.Response(
        jsonEncode({'error': 'Jadwal bentrok dengan slot lain'}),
        409,
        headers: {'content-type': 'application/json'},
      );
    });

    final service = SlotService(Uri.parse('http://127.0.0.1:8080'), client: client);
    expect(
      () => service.bukaSlot(
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-17',
        jamMulai: '10.00',
        jamSelesai: '11.00',
        lokasi: 'Ruang Dosen IS-204',
      ),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 409)),
    );
  });
}
