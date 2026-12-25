import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/detail_permintaan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _bungkus(BimbinganStore store, int id, {ValueChanged<int>? onIsiCatatan}) =>
    ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(
        home: LayarDetailPermintaan(id: id, onIsiCatatan: onIsiCatatan),
      ),
    );

void _ukuranLayar(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

Future<BimbinganStore> _storeContoh({String sekarang = '2026-12-01T08:00:00+07:00'}) async {
  final store = BimbinganStore.contoh(sekarang: () => DateTime.parse(sekarang));
  await store.muatPermintaanDosen();
  return store;
}

void main() {
  testWidgets('SCRUM-32 permintaan yang jadwalnya lewat hanya bisa ditolak', (tester) async {
    _ukuranLayar(tester);
    final store = await _storeContoh(sekarang: '2026-12-30T08:00:00+07:00');
    await tester.pumpWidget(_bungkus(store, 105));
    final setuju = find.widgetWithText(FilledButton, 'Setuju');
    expect(tester.widget<FilledButton>(setuju).onPressed, isNull);
    expect(find.text('Jadwal sudah lewat. Pengajuan ini hanya bisa ditolak.'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Jadwal terlewat.');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pumpAndSettle();
    expect(find.text('Pengajuan ditolak'), findsOneWidget);
  });

  testWidgets('SCRUM-32 alasan penolakan tidak hilang tanpa konfirmasi', (tester) async {
    _ukuranLayar(tester);
    final store = await _storeContoh();
    await tester.pumpWidget(_bungkus(store, 105));
    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.push(
      MaterialPageRoute<void>(
        builder: (_) =>
            ChangeNotifierProvider.value(value: store, child: const LayarDetailPermintaan(id: 105)),
      ),
    );
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Bentrok rapat');
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsOneWidget);
    await tester.tap(find.text('Tetap di sini'));
    await tester.pumpAndSettle();
    expect(find.text('Bentrok rapat'), findsOneWidget);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsNothing);
    expect(navigator.canPop(), isFalse);
  });

  testWidgets('SCRUM-32 menampilkan mahasiswa, jadwal, topik, tautan, serta tombol keputusan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    await tester.pumpWidget(_bungkus(await _storeContoh(), 105));

    expect(find.text('Detail Permintaan'), findsOneWidget);
    expect(find.text('Aulia Rahman • 4522210001'), findsOneWidget);
    expect(find.textContaining('Selasa, 15 Desember 2026'), findsOneWidget);
    expect(find.textContaining('Ruang Dosen IS-204'), findsOneWidget);
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsWidgets);
    expect(find.text('https://drive.google.com/file/d/contoh-bab3'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Tolak'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsOneWidget);
    expect(find.text('Isi Catatan Bimbingan'), findsNothing);
  });

  testWidgets('SCRUM-32 Tolak tanpa alasan menampilkan validasi dan tidak mengubah status', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final store = await _storeContoh();
    await tester.pumpWidget(_bungkus(store, 105));

    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pumpAndSettle();

    expect(find.text('Alasan penolakan wajib diisi.'), findsOneWidget);
    expect(store.permintaanDosen.firstWhere((b) => b.id == 105).status.name, 'diajukan');
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsOneWidget);
  });

  testWidgets('SCRUM-32 Tolak dengan alasan menampilkan status ditolak beserta alasan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final store = await _storeContoh();
    await tester.pumpWidget(_bungkus(store, 105));

    await tester.enterText(find.byType(TextField), 'Lampirkan dokumen dulu.');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pumpAndSettle();

    expect(find.text('Pengajuan ditolak'), findsOneWidget);
    expect(find.textContaining('Lampirkan dokumen dulu.'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsNothing);
    expect(find.byType(TextField), findsNothing);
  });

  testWidgets('SCRUM-32 Setuju mengubah status dan memunculkan tombol Isi Catatan Bimbingan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    int? dibuka;
    final store = await _storeContoh();
    await tester.pumpWidget(_bungkus(store, 105, onIsiCatatan: (id) => dibuka = id));

    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await tester.pumpAndSettle();

    expect(find.text('Bimbingan disetujui'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsNothing);
    await tester.tap(find.widgetWithText(FilledButton, 'Isi Catatan Bimbingan'));
    expect(dibuka, 105);
  });

  testWidgets('SCRUM-32 permintaan yang sudah disetujui langsung menampilkan Isi Catatan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    await tester.pumpWidget(_bungkus(await _storeContoh(), 104));

    expect(find.widgetWithText(FilledButton, 'Isi Catatan Bimbingan'), findsOneWidget);
    expect(find.widgetWithText(OutlinedButton, 'Tolak'), findsNothing);
  });

  testWidgets('SCRUM-32 galat server saat Setuju tampil dan status tetap diajukan', (tester) async {
    _ukuranLayar(tester);
    final data = buatBimbinganContoh().where((b) => b.id == 105).map((b) => b.toJson()).toList();
    final client = MockClient((req) async {
      if (req.method == 'PATCH') {
        return http.Response(jsonEncode({'error': 'Bukan dosen pemilik slot'}), 403);
      }
      return http.Response(jsonEncode({'data': data}), 200);
    });
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
      sekarang: () => DateTime.parse('2026-12-01T08:00:00+07:00'),
    );
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store, 105));

    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await tester.pumpAndSettle();

    expect(find.text('Bukan dosen pemilik slot'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsOneWidget);
  });

  testWidgets('SCRUM-32 galat server hilang saat dosen mengubah alasan penolakan', (tester) async {
    _ukuranLayar(tester);
    final data = buatBimbinganContoh().where((b) => b.id == 105).map((b) => b.toJson()).toList();
    final client = MockClient((req) async {
      if (req.method == 'PATCH') {
        return http.Response(jsonEncode({'error': 'Slot sudah lewat'}), 409);
      }
      return http.Response(jsonEncode({'data': data}), 200);
    });
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client),
      sekarang: () => DateTime.parse('2026-12-01T08:00:00+07:00'),
    );
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store, 105));

    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await tester.pumpAndSettle();
    expect(find.text('Slot sudah lewat'), findsOneWidget);

    await tester.enterText(find.byType(TextField), 'Alasan baru');
    await tester.pump();

    expect(find.text('Slot sudah lewat'), findsNothing);
  });

  testWidgets('SCRUM-32 permintaan tidak ditemukan menampilkan pesan', (tester) async {
    _ukuranLayar(tester);
    await tester.pumpWidget(_bungkus(await _storeContoh(), 999));

    expect(find.text('Detail permintaan tidak tersedia.'), findsOneWidget);
  });
}
