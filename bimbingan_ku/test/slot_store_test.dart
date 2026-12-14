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

  test('SlotStore muat, buka, ubah, hapus lewat HTTP dan simpan error saat server gagal', () async {
    final slotJson = {
      'id': 10,
      'dosen': 'Dr. Rina Amelia',
      'tanggal': '2026-12-20',
      'jamMulai': '09.00',
      'jamSelesai': '10.00',
      'lokasi': 'Ruang IS-204',
      'terisi': false,
    };
    var gagal = false;
    final client = MockClient((request) async {
      if (gagal) {
        return http.Response(jsonEncode({'error': 'Slot bentrok'}), 409);
      }
      if (request.method == 'GET') return http.Response(jsonEncode({'data': [slotJson]}), 200);
      if (request.method == 'POST') {
        return http.Response(jsonEncode({'data': {...slotJson, 'id': 11}}), 201);
      }
      if (request.method == 'PUT') {
        return http.Response(jsonEncode({'data': {...slotJson, 'lokasi': 'Online'}}), 200);
      }
      return http.Response('', 204);
    });

    final store = SlotStore(SlotService(Uri.parse('http://127.0.0.1:8080'), client: client));
    await store.muat();
    expect(store.daftar.length, 1);

    expect(
      await store.buka(
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-21',
        jamMulai: '10.00',
        jamSelesai: '11.00',
        lokasi: 'Ruang IS-204',
      ),
      isTrue,
    );
    expect(store.daftar.length, 2);

    expect(
      await store.ubah(
        id: 10,
        dosen: 'Dr. Rina Amelia',
        tanggal: '2026-12-20',
        jamMulai: '09.00',
        jamSelesai: '10.00',
        lokasi: 'Online',
      ),
      isTrue,
    );
    expect(store.daftar.first.lokasi, 'Online');

    expect(await store.hapus(11), isTrue);
    expect(store.daftar.length, 1);

    gagal = true;
    expect(await store.hapus(10), isFalse);
    expect(store.error, 'Slot bentrok');
    expect(store.daftar.length, 1);
  });
}
