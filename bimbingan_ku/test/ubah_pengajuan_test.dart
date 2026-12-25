import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

// Data contoh: bimbingan 105 berstatus diajukan, 104 disetujui; keduanya milik NIM 4522210001.
Future<BimbinganStore> _store() async {
  final store = BimbinganStore.contoh();
  await store.muat();
  return store;
}

void main() {
  test('SCRUM-xxx aturan ubah pengajuan: hanya diajukan, topik wajib, tautan http atau https', () {
    expect(validasiUbahPengajuan(topik: 'Bab 4', tautanDokumen: 'https://a.id/x'), isNull);
    expect(validasiUbahPengajuan(topik: 'Bab 4', tautanDokumen: null), isNull);
    expect(validasiUbahPengajuan(topik: '  ', tautanDokumen: null), isNotNull);
    expect(validasiUbahPengajuan(topik: 'Bab 4', tautanDokumen: 'javascript:alert(1)'), isNotNull);
  });

  test('SCRUM-xxx mode contoh: topik dan tautan berubah, status dan slot tetap', () async {
    final store = await _store();
    final sebelum = store.daftar.firstWhere((b) => b.id == 105);

    final berhasil = await store.ubahPengajuan(id: 105, topik: ' Bab 4 ', tautanDokumen: null);
    final sesudah = store.daftar.firstWhere((b) => b.id == 105);

    expect(berhasil, isTrue);
    expect(sesudah.topik, 'Bab 4');
    expect(sesudah.tautanDokumen, isNull);
    expect(sesudah.status, sebelum.status);
    expect(sesudah.slotId, sebelum.slotId);
  });

  test('SCRUM-xxx mode contoh: pengajuan yang sudah disetujui atau topik kosong ditolak', () async {
    final store = await _store();
    expect(await store.ubahPengajuan(id: 104, topik: 'Baru'), isFalse);
    expect(store.error, isNotNull);
    expect(await store.ubahPengajuan(id: 105, topik: '   '), isFalse);
    expect(store.daftar.firstWhere((b) => b.id == 104).topik, isNot('Baru'));
  });

  test(
    'SCRUM-xxx mode server: PATCH membawa nim, topik, dan tautan lalu daftar diperbarui',
    () async {
      final awal = buatBimbinganContoh().firstWhere((b) => b.id == 105);
      Map<String, dynamic>? terkirim;
      final client = MockClient((request) async {
        if (request.method == 'PATCH') {
          expect(request.url.path, '/api/bimbingan/105');
          terkirim = jsonDecode(request.body) as Map<String, dynamic>;
          final dibalas = {...awal.toJson(), 'topik': 'Bab 4', 'tautanDokumen': null};
          return http.Response(jsonEncode({'data': dibalas}), 200);
        }
        final isi = request.url.path == '/api/slot' ? [] : [awal.toJson()];
        return http.Response(jsonEncode({'data': isi}), 200);
      });
      final store = BimbinganStore(ApiBimbingan(Uri.parse('http://uji:8080'), client: client));
      await store.muat();

      expect(await store.ubahPengajuan(id: 105, topik: ' Bab 4 ', tautanDokumen: null), isTrue);
      expect(terkirim, {'nim': awal.nim, 'topik': 'Bab 4', 'tautanDokumen': null});
      expect(store.daftar.firstWhere((b) => b.id == 105).topik, 'Bab 4');
    },
  );

  group('layar detail mahasiswa', () {
    Future<void> buka(WidgetTester tester, BimbinganStore store, int id) async {
      tester.view.physicalSize = const Size(400, 1400);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(home: DetailBimbingan(id: id)),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('SCRUM-xxx tombol ubah hanya untuk pengajuan berstatus diajukan', (tester) async {
      final store = await _store();
      await buka(tester, store, 104);
      expect(find.text('Ubah Topik dan Tautan'), findsNothing);
      await buka(tester, store, 105);
      expect(find.text('Ubah Topik dan Tautan'), findsOneWidget);
    });

    testWidgets('SCRUM-26 isian dialog ubah tidak hilang saat layar di luarnya tersentuh', (
      tester,
    ) async {
      await buka(tester, await _store(), 105);
      final tombol = find.text('Ubah Topik dan Tautan');
      await tester.ensureVisible(tombol);
      await tester.tap(tombol);
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Pengajuan'), findsNothing);

      await tester.tap(tombol);
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).first, 'Topik baru');
      await tester.pumpAndSettle();
      await tester.tapAt(const Offset(5, 5));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget);
      await tester.tap(find.text('Tetap di sini'));
      await tester.pumpAndSettle();
      expect(find.text('Topik baru'), findsOneWidget);

      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buang'));
      await tester.pumpAndSettle();
      expect(find.text('Ubah Pengajuan'), findsNothing);
      expect(find.byType(DetailBimbingan), findsOneWidget);
    });

    testWidgets('SCRUM-xxx mengubah topik lewat dialog dan topik kosong ditolak', (tester) async {
      final store = await _store();
      await buka(tester, store, 105);
      await tester.ensureVisible(find.text('Ubah Topik dan Tautan'));
      await tester.tap(find.text('Ubah Topik dan Tautan'));
      await tester.pumpAndSettle();

      final topik = find.byType(TextFormField).first;
      expect(
        tester.getBottomLeft(find.text('Topik Bimbingan *')).dy,
        lessThanOrEqualTo(tester.getTopLeft(topik).dy),
      );
      await tester.enterText(topik, '  ');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Topik wajib diisi'), findsOneWidget);

      await tester.enterText(topik, 'Revisi Bab 4');
      await tester.tap(find.text('Simpan'));
      await tester.pumpAndSettle();
      expect(find.text('Simpan'), findsNothing);
      expect(store.daftar.firstWhere((b) => b.id == 105).topik, 'Revisi Bab 4');
      expect(find.text('Revisi Bab 4'), findsWidgets);
    });
  });
}
