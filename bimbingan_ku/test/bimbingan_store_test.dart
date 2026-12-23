import 'dart:convert';

import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('muat() tanpa API mengisi data contoh dengan 5 status dan field kesiapan', () async {
    final store = BimbinganStore.contoh();
    await store.muat();

    expect(store.error, isNull);
    expect(store.memuat, isFalse);
    expect(
      store.daftar.map((b) => b.status).toSet(),
      containsAll(StatusBimbingan.values.where((s) => s != StatusBimbingan.tidakHadir)),
    );

    final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);
    expect(diajukan.kesiapan, isNotNull);
    expect(diajukan.kesiapan!.selesai, 1);
    expect(diajukan.kesiapan!.total, 2);
  });

  test('ajukan() dengan data valid menambah 1 item berstatus diajukan', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final jumlahAwal = store.daftar.length;
    final slotTerbuka = store.slotTersedia.first;

    await store.ajukan(
      slotId: slotTerbuka.id,
      topik: 'Pembahasan Uji Coba Aplikasi',
      tautanDokumen: 'https://drive.google.com/file/d/uji',
    );

    expect(store.error, isNull);
    expect(store.daftar.length, jumlahAwal + 1);
    expect(store.daftar.first.status, StatusBimbingan.diajukan);
    expect(store.daftar.first.slotId, slotTerbuka.id);
    expect(store.daftar.first.kesiapan, isNotNull);
  });

  test('ajukan() ke slot terisi melempar ApiException dan tidak menambah daftar', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final jumlahAwal = store.daftar.length;
    final slotTerisi = store.slot.firstWhere((s) => s.terisi);

    await expectLater(
      () => store.ajukan(slotId: slotTerisi.id, topik: 'Topik Baru'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 409)),
    );

    expect(store.error, isNotNull);
    expect(store.daftar.length, jumlahAwal);
  });

  test(
    'SCRUM-xxx ajukan() ditolak 409 selama masih ada pengajuan aktif yang belum dimulai',
    () async {
      final store = BimbinganStore.contoh(
        sekarang: () => DateTime.parse('2026-12-01T08:00:00+07:00'),
      )..muatDataContoh();
      final jumlahAwal = store.daftar.length;

      await expectLater(
        () => store.ajukan(slotId: store.slotTersedia.first.id, topik: 'Topik Kedua'),
        throwsA(
          isA<ApiException>()
              .having((e) => e.statusCode, 'statusCode', 409)
              .having((e) => e.pesan, 'pesan', contains('pengajuan bimbingan yang aktif')),
        ),
      );
      expect(store.daftar.length, jumlahAwal);
    },
  );

  test('SCRUM-xxx ajukan() diizinkan bila pengajuan aktif sudah lewat jadwalnya', () async {
    final store = BimbinganStore.contoh(sekarang: () => DateTime.parse('2026-12-30T08:00:00+07:00'))
      ..muatDataContoh();
    final jumlahAwal = store.daftar.length;

    await store.ajukan(slotId: store.slotTersedia.first.id, topik: 'Topik Setelah Lewat');
    expect(store.daftar.length, jumlahAwal + 1);
  });

  test('ubahStatus() ke status tidak sah mengembalikan error tanpa mengubah data', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);
    final ditolak = store.daftar.firstWhere((b) => b.status == StatusBimbingan.ditolak);
    final cuplikanAwal = [...store.daftar];

    // diajukan -> selesai tidak sah (harus lewat disetujui dulu)
    final hasil1 = await store.ubahStatus(
      id: diajukan.id,
      status: StatusBimbingan.selesai,
      catatan: 'Catatan langsung',
    );
    expect(hasil1, isFalse);
    expect(store.error, isNotNull);
    expect(store.daftar.map((b) => b.status), cuplikanAwal.map((b) => b.status));

    // ditolak -> disetujui tidak sah
    final hasil2 = await store.ubahStatus(id: ditolak.id, status: StatusBimbingan.disetujui);
    expect(hasil2, isFalse);
    expect(store.error, isNotNull);
    expect(store.daftar.firstWhere((b) => b.id == ditolak.id).status, StatusBimbingan.ditolak);

    // diajukan -> ditolak tanpa alasanTolak tidak sah
    final hasil3 = await store.ubahStatus(id: diajukan.id, status: StatusBimbingan.ditolak);
    expect(hasil3, isFalse);
    expect(store.error, isNotNull);
    expect(store.daftar.firstWhere((b) => b.id == diajukan.id).status, StatusBimbingan.diajukan);
  });

  test('ubahStatus() sah untuk setujui dan tolak', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);

    final disetujui = await store.ubahStatus(id: diajukan.id, status: StatusBimbingan.disetujui);
    expect(disetujui, isTrue);
    expect(store.error, isNull);
    expect(store.daftar.firstWhere((b) => b.id == diajukan.id).status, StatusBimbingan.disetujui);

    // Tambahkan pengajuan baru untuk uji penolakan
    final slotTerbuka = store.slotTersedia.first;
    await store.ajukan(slotId: slotTerbuka.id, topik: 'Topik Untuk Ditolak');
    final pengajuanBaru = store.daftar.first;

    final ditolak = await store.ubahStatus(
      id: pengajuanBaru.id,
      status: StatusBimbingan.ditolak,
      alasanTolak: 'Jadwal bentrok dengan rapat prodi.',
    );
    expect(ditolak, isTrue);
    expect(store.error, isNull);
    final itemDitolak = store.daftar.firstWhere((b) => b.id == pengajuanBaru.id);
    expect(itemDitolak.status, StatusBimbingan.ditolak);
    expect(itemDitolak.alasanTolak, 'Jadwal bentrok dengan rapat prodi.');
    expect(store.slot.firstWhere((s) => s.id == slotTerbuka.id).terisi, isFalse);
  });

  test('batalkan() membatalkan pengajuan diajukan milik mahasiswa dan membuka slot', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);
    final disetujui = store.daftar.firstWhere((b) => b.status == StatusBimbingan.disetujui);

    final gagal = await store.batalkan(disetujui.id);
    expect(gagal, isFalse);
    expect(store.error, isNotNull);

    final berhasil = await store.batalkan(diajukan.id);
    expect(berhasil, isTrue);
    expect(store.error, isNull);
    expect(store.daftar.firstWhere((b) => b.id == diajukan.id).status, StatusBimbingan.dibatalkan);
    expect(store.slot.firstWhere((s) => s.id == diajukan.slotId).terisi, isFalse);
  });

  test('simpanCatatan() menyelesaikan bimbingan disetujui beserta tindak lanjut', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final disetujui = store.daftar.firstWhere((b) => b.status == StatusBimbingan.disetujui);

    final gagalKosong = await store.simpanCatatan(id: disetujui.id, catatan: '   ');
    expect(gagalKosong, isFalse);
    expect(store.error, isNotNull);

    final berhasil = await store.simpanCatatan(
      id: disetujui.id,
      catatan: 'Diagram alur sudah baik, lanjutkan ke implementasi UI.',
      tindakLanjut: ['Buat prototipe halaman beranda', 'Tambahkan validasi form'],
    );
    expect(berhasil, isTrue);
    expect(store.error, isNull);

    final item = store.daftar.firstWhere((b) => b.id == disetujui.id);
    expect(item.status, StatusBimbingan.selesai);
    expect(item.catatan, 'Diagram alur sudah baik, lanjutkan ke implementasi UI.');
    expect(item.tindakLanjut.length, 2);
    expect(item.tindakLanjut.every((t) => !t.selesai), isTrue);
  });

  test('centangTindakLanjut() memperbarui progres butir dan kesiapan bimbingan berikutnya', () async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    final selesai = store.daftar.firstWhere((b) => b.status == StatusBimbingan.selesai);

    final berhasil = await store.centangTindakLanjut(id: selesai.id, butir: 1, selesai: true);
    expect(berhasil, isTrue);
    expect(store.error, isNull);

    final itemSelesai = store.daftar.firstWhere((b) => b.id == selesai.id);
    expect(itemSelesai.tindakLanjut[1].selesai, isTrue);

    final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);
    expect(diajukan.kesiapan?.selesai, 2);
    expect(diajukan.kesiapan?.total, 2);
  });

  test('BimbinganStore dengan ApiBimbingan memuat dari server dan menyimpan error HTTP', () async {
    final bimbinganJson = {
      'id': 50,
      'slotId': 1,
      'slot': {
        'tanggal': '2026-12-20',
        'jamMulai': '09.00',
        'jamSelesai': '10.00',
        'lokasi': 'Ruang IS-204',
      },
      'mahasiswa': 'Aulia Rahman',
      'nim': '4522210001',
      'topik': 'Dari Server',
      'tautanDokumen': null,
      'status': 'diajukan',
      'alasanTolak': null,
      'catatan': null,
      'tindakLanjut': [],
      'dibuat': '2026-12-14T00:00:00Z',
      'diubah': '2026-12-14T00:00:00Z',
      'kesiapan': null,
    };
    var gagal = false;
    final client = MockClient((request) async {
      if (gagal) {
        return http.Response(jsonEncode({'error': 'Server error 500'}), 500);
      }
      if (request.url.path == '/api/slot') {
        return http.Response(jsonEncode({'data': []}), 200);
      }
      if (request.method == 'GET') {
        return http.Response(jsonEncode({'data': [bimbinganJson]}), 200);
      }
      return http.Response(jsonEncode({'data': {...bimbinganJson, 'status': 'disetujui'}}), 200);
    });

    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
    );
    await store.muat();
    expect(store.daftar.length, 1);
    expect(store.daftar.first.topik, 'Dari Server');

    expect(await store.ubahStatus(id: 50, status: StatusBimbingan.disetujui), isTrue);
    expect(store.daftar.first.status, StatusBimbingan.disetujui);

    gagal = true;
    expect(
      await store.simpanCatatan(id: 50, catatan: 'Catatan uji'),
      isFalse,
    );
    expect(store.error, 'Server error 500');
  });
}
