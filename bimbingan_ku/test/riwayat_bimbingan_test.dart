import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/riwayat/riwayat_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _bungkus(BimbinganStore store) => ChangeNotifierProvider.value(
  value: store,
  child: const MaterialApp(home: LayarRiwayatBimbingan()),
);

void main() {
  testWidgets('Menampilkan state memuat (skeleton) saat store sedang memuat', (tester) async {
    final penahan = Completer<http.Response>();
    final client = MockClient((_) => penahan.future);
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
    );
    unawaited(store.muat());

    await tester.pumpWidget(_bungkus(store));
    expect(find.byKey(const Key('riwayat-memuat')), findsOneWidget);

    penahan.complete(http.Response(jsonEncode({'data': []}), 200));
    await tester.pumpAndSettle();
  });

  testWidgets('Menampilkan state error dengan tombol Coba lagi saat gagal', (tester) async {
    final client = MockClient(
      (_) async => http.Response(jsonEncode({'error': 'Gagal memuat data'}), 500),
    );
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
    );
    await store.muat();

    await tester.pumpWidget(_bungkus(store));
    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('Menampilkan state kosong saat daftar bimbingan kosong', (tester) async {
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));

    expect(find.text('Belum ada riwayat bimbingan.'), findsOneWidget);
  });

  testWidgets('Filter Selesai hanya menampilkan bimbingan berstatus selesai', (tester) async {
    final store = BimbinganStore.contoh()..muatDataContoh();
    await tester.pumpWidget(_bungkus(store));

    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsOneWidget);
    expect(find.text('Revisi Bab 1 & 2 Tinjauan Pustaka'), findsOneWidget);

    await tester.tap(find.text('Selesai').first);
    await tester.pumpAndSettle();

    expect(find.text('Revisi Bab 1 & 2 Tinjauan Pustaka'), findsOneWidget);
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsNothing);
    expect(find.text('Konsultasi Diagram Alur Sistem'), findsNothing);
  });
}
