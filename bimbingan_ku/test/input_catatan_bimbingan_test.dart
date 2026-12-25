import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/input_catatan_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Membuka layar 11 lewat push supaya pop setelah simpan dapat diperiksa.
Widget _bungkus(BimbinganStore store, int id) => ChangeNotifierProvider.value(
  value: store,
  child: MaterialApp(
    home: Builder(
      builder: (context) => Scaffold(
        body: TextButton(
          onPressed: () => Navigator.of(
            context,
          ).push(MaterialPageRoute<void>(builder: (_) => LayarInputCatatanBimbingan(id: id))),
          child: const Text('buka layar 11'),
        ),
      ),
    ),
  ),
);

Future<void> _buka(WidgetTester tester, BimbinganStore store, int id) async {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  await tester.pumpWidget(_bungkus(store, id));
  await tester.tap(find.text('buka layar 11'));
  await tester.pumpAndSettle();
}

Future<BimbinganStore> _storeContoh() async {
  final store = BimbinganStore.contoh();
  await store.muatPermintaanDosen();
  return store;
}

Map<String, dynamic> _json104({Map<String, Object?>? kesiapan, bool tanpaKesiapan = false}) {
  final b = buatBimbinganContoh().firstWhere((item) => item.id == 104).toJson();
  if (!tanpaKesiapan) {
    b['kesiapan'] = kesiapan ?? {'selesai': 1, 'total': 2, 'dariBimbinganId': 101};
  }
  return b;
}

BimbinganStore _storeApi(MockClient client) =>
    BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));

void main() {
  testWidgets('SCRUM-33 isian yang belum disimpan tidak hilang tanpa konfirmasi', (tester) async {
    await _buka(tester, await _storeContoh(), 104);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);

    await tester.tap(find.text('buka layar 11'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Revisi diagram');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await tester.tap(find.text('Tetap di sini'));
    await tester.pumpAndSettle();
    expect(find.text('Revisi diagram'), findsOneWidget);

    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
  });

  testWidgets('SCRUM-33 tindak lanjut lebih dari 200 huruf ditolak di form', (tester) async {
    await _buka(tester, await _storeContoh(), 104);
    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Oke');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'a' * 201);
    await tester.pumpAndSettle();
    expect(find.text('Tindak lanjut maksimal 200 huruf.'), findsOneWidget);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsOneWidget);

    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'a' * 200);
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
  });

  testWidgets('SCRUM-33 catatan lebih dari 2000 huruf ditolak dan isian tetap utuh', (
    tester,
  ) async {
    final store = await _storeContoh();
    await _buka(tester, store, 104);
    await tester.enterText(find.byKey(const Key('isian-catatan')), 'a' * 2001);
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();
    expect(find.text('Catatan bimbingan maksimal 2000 huruf.'), findsOneWidget);
    expect(find.text('a' * 2001), findsOneWidget);
  });

  testWidgets('SCRUM-33 menampilkan judul, mahasiswa, isian catatan, dan tombol simpan', (
    tester,
  ) async {
    await _buka(tester, await _storeContoh(), 104);

    expect(find.text('Input Catatan Bimbingan'), findsOneWidget);
    expect(find.text('Bimbingan 104 – Konsultasi Diagram Alur Sistem'), findsOneWidget);
    expect(find.text('Mahasiswa: Aulia Rahman'), findsOneWidget);
    expect(find.text('Catatan hasil bimbingan'), findsOneWidget);
    expect(find.text('Daftar tindak lanjut'), findsOneWidget);
    expect(find.text('+ Tambah tindak lanjut'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'), findsOneWidget);
  });

  testWidgets('SCRUM-33 lencana kesiapan 2/3 tampil dari tindak lanjut pertemuan sebelumnya', (
    tester,
  ) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [
            _json104(kesiapan: {'selesai': 2, 'total': 3, 'dariBimbinganId': 101}),
          ],
        }),
        200,
      ),
    );
    final store = _storeApi(client);
    await store.muatPermintaanDosen();
    await _buka(tester, store, 104);

    expect(find.text('Kesiapan 2/3'), findsOneWidget);
  });

  testWidgets('SCRUM-33 tanpa kesiapan lencana tidak tampil', (tester) async {
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [_json104(tanpaKesiapan: true)],
        }),
        200,
      ),
    );
    final store = _storeApi(client);
    await store.muatPermintaanDosen();
    await _buka(tester, store, 104);

    expect(find.textContaining('Kesiapan'), findsNothing);
  });

  testWidgets('SCRUM-33 catatan kosong menampilkan validasi dan tidak menyelesaikan', (
    tester,
  ) async {
    final store = await _storeContoh();
    await _buka(tester, store, 104);

    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan bimbingan wajib diisi.'), findsOneWidget);
    expect(find.byType(LayarInputCatatanBimbingan), findsOneWidget);
    expect(store.permintaanDosen.firstWhere((b) => b.id == 104).status, StatusBimbingan.disetujui);
  });

  testWidgets('SCRUM-33 simpan menyelesaikan bimbingan dengan catatan dan tindak lanjut', (
    tester,
  ) async {
    final store = await _storeContoh();
    await _buka(tester, store, 104);

    await tester.enterText(find.byKey(const Key('isian-catatan')), '  Perbaiki diagram alur.  ');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Revisi diagram');
    await tester.enterText(find.byKey(const Key('tindak-lanjut-1')), '   ');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();

    final b = store.permintaanDosen.firstWhere((item) => item.id == 104);
    expect(b.status, StatusBimbingan.selesai);
    expect(b.catatan, 'Perbaiki diagram alur.');
    expect([for (final t in b.tindakLanjut) t.teks], ['Revisi diagram']);
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
    expect(find.text('Catatan disimpan'), findsOneWidget);
  });

  testWidgets('SCRUM-33 server menerima catatan dan butir tindak lanjut lewat PATCH', (
    tester,
  ) async {
    late http.Request patch;
    final client = MockClient((req) async {
      if (req.method == 'PATCH') {
        patch = req;
        final selesai = _json104(tanpaKesiapan: true)
          ..['status'] = 'selesai'
          ..['catatan'] = 'Catatan A'
          ..['tindakLanjut'] = [
            {'teks': 'Butir 1', 'selesai': false},
          ];
        return http.Response(jsonEncode({'data': selesai}), 200);
      }
      return http.Response(
        jsonEncode({
          'data': [_json104()],
        }),
        200,
      );
    });
    final store = _storeApi(client);
    await store.muatPermintaanDosen();
    await _buka(tester, store, 104);

    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Catatan A');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Butir 1');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();

    expect(patch.url.path, '/api/bimbingan/104');
    expect(jsonDecode(patch.body), {
      'status': 'selesai',
      'dosen': 'Dr. Rina Amelia',
      'catatan': 'Catatan A',
      'tindakLanjut': ['Butir 1'],
    });
    expect(store.permintaanDosen.single.status, StatusBimbingan.selesai);
  });

  testWidgets('SCRUM-33 galat server tampil dan layar tetap terbuka dengan isian utuh', (
    tester,
  ) async {
    final client = MockClient((req) async {
      if (req.method == 'PATCH') {
        return http.Response(jsonEncode({'error': 'Bukan dosen pemilik slot'}), 403);
      }
      return http.Response(
        jsonEncode({
          'data': [_json104()],
        }),
        200,
      );
    });
    final store = _storeApi(client);
    await store.muatPermintaanDosen();
    await _buka(tester, store, 104);

    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Catatan A');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();

    expect(find.text('Bukan dosen pemilik slot'), findsOneWidget);
    expect(find.byType(LayarInputCatatanBimbingan), findsOneWidget);
    expect(find.text('Catatan A'), findsOneWidget);
  });

  testWidgets(
    'SCRUM-33 layar tidak bisa ditutup saat menyimpan, agar catatan tidak hilang bila gagal',
    (tester) async {
      final respons = Completer<http.Response>();
      final client = MockClient((req) async {
        if (req.method == 'PATCH') return respons.future;
        return http.Response(
          jsonEncode({
            'data': [_json104()],
          }),
          200,
        );
      });
      final store = _storeApi(client);
      await store.muatPermintaanDosen();
      await _buka(tester, store, 104);

      await tester.enterText(find.byKey(const Key('isian-catatan')), 'Catatan A');
      await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
      await tester.pump();
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      respons.complete(http.Response(jsonEncode({'error': 'Server bermasalah'}), 500));
      await tester.pumpAndSettle();

      expect(find.text('Server bermasalah'), findsOneWidget);
      expect(find.text('Catatan A'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buang'));
      await tester.pumpAndSettle();
      expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
    },
  );

  testWidgets('SCRUM-33 respons tak terduga tidak mengunci layar', (tester) async {
    final client = MockClient(
      (req) async => http.Response(
        jsonEncode({
          'data': req.method == 'PATCH' ? null : [_json104()],
        }),
        200,
      ),
    );
    final store = _storeApi(client);
    await store.muatPermintaanDosen();
    await _buka(tester, store, 104);

    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Catatan A');
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();

    expect(find.text('Catatan gagal disimpan. Coba lagi.'), findsOneWidget);
    expect(find.text('Catatan A'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
  });

  testWidgets('SCRUM-33 bimbingan yang belum disetujui tidak dapat diberi catatan', (tester) async {
    await _buka(tester, await _storeContoh(), 105);

    expect(find.text('Catatan hanya dapat diisi untuk bimbingan yang disetujui.'), findsOneWidget);
    expect(find.text('Simpan Catatan & Selesaikan'), findsNothing);
  });

  testWidgets('SCRUM-33 bimbingan tidak ditemukan menampilkan pesan', (tester) async {
    await _buka(tester, await _storeContoh(), 999);

    expect(find.text('Bimbingan tidak ditemukan.'), findsOneWidget);
  });
}
