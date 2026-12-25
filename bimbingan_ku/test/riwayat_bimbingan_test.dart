import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/riwayat/kartu_riwayat.dart';
import 'package:bimbingan_ku/ui/riwayat/riwayat_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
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
  testWidgets('SCRUM-41 sesi pada hari yang sama urut dari jam terbaru', (tester) async {
    Map<String, Object> sesi(int id, String jam) => {
      'id': id,
      'slotId': id,
      'slot': {'tanggal': '2099-12-17', 'jamMulai': jam, 'jamSelesai': '23.00', 'lokasi': 'R1'},
      'mahasiswa': 'Aulia Rahman',
      'nim': '4522210001',
      'topik': 'Sesi $jam',
      'status': 'diajukan',
      'tindakLanjut': const [],
      'dibuat': '2099-12-01T09:00:00Z',
      'diubah': '2099-12-01T09:00:00Z',
    };
    final client = MockClient(
      (_) async => http.Response(
        jsonEncode({
          'data': [sesi(1, '10.00'), sesi(2, '15.00'), sesi(3, '08.00')],
        }),
        200,
      ),
    );
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
    await store.muat();
    await tester.pumpWidget(_bungkus(store));
    final posisi = [
      for (final jam in ['15.00', '10.00', '08.00']) tester.getTopLeft(find.text('Sesi $jam')).dy,
    ];
    expect(posisi, [...posisi]..sort());
  });

  testWidgets('Menampilkan state memuat (skeleton) saat store sedang memuat', (tester) async {
    final penahan = Completer<http.Response>();
    final client = MockClient((_) => penahan.future);
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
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
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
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
    tester.view.physicalSize = const Size(412, 2000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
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

  testWidgets('SCRUM-41 Riwayat kosong bisa ditarik untuk memuat ulang', (tester) async {
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));
    await tester.drag(find.text('Belum ada riwayat bimbingan.'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(KartuRiwayat), findsWidgets);
  });

  testWidgets('SCRUM-41 Riwayat mengikuti desain 04: brand, filter rata kiri, kartu bisa dibuka', (
    tester,
  ) async {
    await tester.pumpWidget(_bungkus(BimbinganStore.contoh()..muatDataContoh()));

    expect(find.text('BimbinganKu'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(ChoiceChip).first).dx, Ruang.xl);
    final kartu = find.byType(KartuRiwayat).first;
    expect(find.descendant(of: kartu, matching: find.byIcon(Icons.chevron_right)), findsOneWidget);
    expect(
      tester.getTopLeft(find.descendant(of: kartu, matching: find.byType(ChipStatusBimbingan))).dy,
      greaterThan(
        tester
            .getBottomLeft(find.descendant(of: kartu, matching: find.byIcon(Icons.place_outlined)))
            .dy,
      ),
    );
  });

  testWidgets('SCRUM-41 galat muat ulang tetap terlihat saat riwayat sudah berisi', (tester) async {
    var gagal = false;
    final client = MockClient((r) async {
      if (gagal) return http.Response(jsonEncode({'error': 'Server sibuk'}), 500);
      return http.Response(
        jsonEncode({
          'data': r.url.path == '/api/slot'
              ? <Object>[]
              : [
                  for (final b in (BimbinganStore.contoh()..muatDataContoh()).daftar)
                    {...b.toJson(), 'kesiapan': null},
                ],
        }),
        200,
      );
    });
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://server.uji'), client: client));
    await store.muat();
    await tester.pumpWidget(_bungkus(store));
    gagal = true;
    await store.muat();
    await tester.pumpAndSettle();

    expect(find.byType(KartuRiwayat), findsWidgets);
    expect(find.text('Server sibuk'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  for (final kecerahan in Brightness.values) {
    testWidgets('SCRUM-41 Riwayat muat di layar kecil dengan teks 200% (${kecerahan.name})', (
      tester,
    ) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: BimbinganStore.contoh()..muatDataContoh(),
          child: MaterialApp(
            theme: buatTema(kecerahan),
            builder: (context, anak) => MediaQuery(
              data: MediaQuery.of(context).copyWith(textScaler: const TextScaler.linear(2)),
              child: anak!,
            ),
            home: const LayarRiwayatBimbingan(),
          ),
        ),
      );
      expect(tester.takeException(), isNull);
      await expectLater(tester, meetsGuideline(textContrastGuideline));
      await expectLater(tester, meetsGuideline(androidTapTargetGuideline));
    });
  }
}
