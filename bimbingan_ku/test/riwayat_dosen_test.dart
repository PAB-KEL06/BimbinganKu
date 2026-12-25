import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/riwayat_bimbingan_dosen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _bungkus(BimbinganStore store) => ChangeNotifierProvider.value(
  value: store,
  child: const MaterialApp(home: LayarRiwayatBimbinganDosen()),
);

void _ukuranLayar(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

void main() {
  testWidgets('SCRUM-34 riwayat kosong bisa ditarik, galat terlihat pada filter kosong', (
    tester,
  ) async {
    _ukuranLayar(tester);
    var data = '{"data": []}';
    final store = BimbinganStore(
      ApiBimbingan(
        Uri.parse('http://uji:8080'),
        client: MockClient((_) async => http.Response(data, 200)),
      ),
    );
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store));

    data = jsonEncode({
      'data': [
        for (final b in buatBimbinganContoh())
          if (b.status.name == 'disetujui') b.toJson(),
      ],
    });
    await tester.drag(find.text('Belum ada riwayat bimbingan.'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.byType(ChipStatusBimbingan), findsOneWidget);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Selesai'));
    data = 'rusak';
    await store.muatPermintaanDosen();
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada riwayat pada filter Selesai.'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('Menampilkan judul, chip filter, dan chip status tiap riwayat', (tester) async {
    _ukuranLayar(tester);
    // Kolom cari menambah tinggi; layar lebih tinggi agar kelima kartu terbangun.
    tester.view.physicalSize = const Size(400, 1100);
    final store = BimbinganStore.contoh();
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store));

    expect(find.text('Riwayat Bimbingan Dosen'), findsOneWidget);
    expect(find.text('BimbinganKu'), findsOneWidget);
    expect(tester.getTopLeft(find.byType(ChoiceChip).first).dx, 16);
    expect(find.widgetWithText(ChoiceChip, 'Semua'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Disetujui'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Selesai'), findsOneWidget);
    expect(find.byType(ChipStatusBimbingan), findsNWidgets(5));
    expect(find.text('Bimbingan 105 • Aulia Rahman'), findsOneWidget);
    expect(find.text('Dibatalkan'), findsOneWidget);
  });

  testWidgets('Filter Disetujui hanya menampilkan bimbingan berstatus disetujui', (tester) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh();
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Disetujui'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Konsultasi Diagram Alur Sistem'), findsOneWidget);
    expect(find.textContaining('Review Bab 3 Metodologi Penelitian'), findsNothing);
    expect(find.textContaining('Revisi Bab 1 & 2 Tinjauan Pustaka'), findsNothing);
    expect(find.byType(ChipStatusBimbingan), findsOneWidget);
  });

  testWidgets('Filter Selesai hanya menampilkan bimbingan berstatus selesai', (tester) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh();
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store));

    await tester.tap(find.widgetWithText(ChoiceChip, 'Selesai'));
    await tester.pumpAndSettle();

    expect(find.textContaining('Revisi Bab 1 & 2 Tinjauan Pustaka'), findsOneWidget);
    expect(find.textContaining('Konsultasi Diagram Alur Sistem'), findsNothing);
    expect(find.textContaining('Review Bab 3 Metodologi Penelitian'), findsNothing);
    expect(find.byType(ChipStatusBimbingan), findsOneWidget);
  });

  testWidgets('Menampilkan state kosong saat daftar riwayat kosong', (tester) async {
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));

    expect(find.byKey(const Key('riwayat-dosen-kosong')), findsOneWidget);
    expect(find.text('Belum ada riwayat bimbingan.'), findsOneWidget);
    expect(find.byType(ChipStatusBimbingan), findsNothing);
  });

  testWidgets('Menampilkan skeleton saat store sedang memuat', (tester) async {
    final penahan = Completer<http.Response>();
    final client = MockClient((_) => penahan.future);
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
    unawaited(store.muatPermintaanDosen());

    await tester.pumpWidget(_bungkus(store));
    expect(find.byKey(const Key('riwayat-dosen-memuat')), findsOneWidget);

    penahan.complete(http.Response(jsonEncode({'data': []}), 200));
    await tester.pumpAndSettle();
  });

  testWidgets('Menampilkan error dan tombol Coba lagi saat gagal memuat', (tester) async {
    final client = MockClient(
      (_) async => http.Response(jsonEncode({'error': 'Gagal memuat data'}), 500),
    );
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
    await store.muatPermintaanDosen();

    await tester.pumpWidget(_bungkus(store));
    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
  });

  testWidgets('SCRUM-34 riwayat dosen memakai permintaan dosen, bukan bimbingan mahasiswa', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh()..muatDataContoh();
    await tester.pumpWidget(_bungkus(store));

    expect(store.daftar, isNotEmpty);
    expect(find.byKey(const Key('riwayat-dosen-kosong')), findsOneWidget);
  });

  testWidgets('SCRUM-34 galat muat ulang tetap tampil walau daftar sudah berisi', (tester) async {
    _ukuranLayar(tester);
    var gagal = false;
    final data = buatBimbinganContoh().map((b) => b.toJson()).toList();
    final client = MockClient((_) async {
      return gagal
          ? http.Response(jsonEncode({'error': 'Gagal memuat data'}), 500)
          : http.Response(jsonEncode({'data': data}), 200);
    });
    final store = BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store));
    expect(find.text('Gagal memuat data'), findsNothing);

    gagal = true;
    await store.muatPermintaanDosen();
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.byType(ChipStatusBimbingan), findsWidgets);
  });
}
