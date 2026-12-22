import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/permintaan_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Widget _bungkus(
  BimbinganStore store, {
  VoidCallback? onKelolaSlot,
  ValueChanged<Bimbingan>? onBuka,
}) => ChangeNotifierProvider.value(
  value: store,
  child: MaterialApp(
    home: LayarPermintaanBimbingan(onKelolaSlot: onKelolaSlot ?? () {}, onBuka: onBuka),
  ),
);

void _ukuranLayar(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
}

BimbinganStore _storeApi(MockClient client) =>
    BimbinganStore(ApiBimbingan(Uri.parse('http://127.0.0.1:8080'), client: client));

String _dataContoh() => jsonEncode({
  'data': [for (final b in buatBimbinganContoh()) b.toJson()],
});

void main() {
  testWidgets('SCRUM-31 daftar kosong dan filter kosong tetap bisa ditarik untuk memuat ulang', (
    tester,
  ) async {
    _ukuranLayar(tester);
    var data = '{"data": []}';
    final store = _storeApi(MockClient((_) async => http.Response(data, 200)));
    await tester.pumpWidget(_bungkus(store));
    await tester.pumpAndSettle();

    final contoh = [for (final b in buatBimbinganContoh()) b.toJson()];
    data = jsonEncode({
      'data': [
        for (final b in contoh)
          if (b['status'] == 'disetujui') b,
      ],
    });
    await tester.drag(find.text('Belum ada permintaan bimbingan.'), const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada permintaan pada filter Diajukan.'), findsOneWidget);

    data = 'rusak';
    await store.muatPermintaanDosen();
    await tester.pumpAndSettle();
    expect(find.text('Coba lagi'), findsOneWidget);

    data = jsonEncode({'data': contoh});
    await tester.drag(
      find.text('Tidak ada permintaan pada filter Diajukan.'),
      const Offset(0, 400),
    );
    await tester.pumpAndSettle();
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsOneWidget);
  });

  testWidgets('SCRUM-31 filter awal Diajukan menampilkan hanya permintaan diajukan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));
    await tester.pumpAndSettle();

    expect(find.text('Permintaan Bimbingan'), findsOneWidget);
    expect(find.text('Permintaan terbaru'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Diajukan (1)'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Disetujui'), findsOneWidget);
    expect(find.widgetWithText(ChoiceChip, 'Lainnya'), findsOneWidget);
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsOneWidget);
    expect(find.textContaining('Aulia Rahman'), findsOneWidget);
    expect(find.text('Konsultasi Diagram Alur Sistem'), findsNothing);
  });

  testWidgets('SCRUM-31 filter Diajukan hanya menampilkan permintaan berstatus diajukan', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final client = MockClient((_) async => http.Response(_dataContoh(), 200));
    await tester.pumpWidget(_bungkus(_storeApi(client)));
    await tester.pumpAndSettle();

    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsOneWidget);
    expect(find.text('Diskusi Judul Skripsi Awal'), findsNothing);
  });

  testWidgets('SCRUM-31 filter Disetujui hanya menampilkan permintaan disetujui', (tester) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Disetujui'));
    await tester.pumpAndSettle();

    expect(find.text('Konsultasi Diagram Alur Sistem'), findsOneWidget);
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsNothing);
  });

  testWidgets('SCRUM-31 filter Lainnya memuat ditolak, selesai, dan dibatalkan terbaru dulu', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Lainnya'));
    await tester.pumpAndSettle();

    final ditolak = tester.getTopLeft(find.text('Diskusi Judul Skripsi Awal')).dy;
    final dibatalkan = tester.getTopLeft(find.text('Pengajuan Topik Pengujian Usability')).dy;
    final selesai = tester.getTopLeft(find.text('Revisi Bab 1 & 2 Tinjauan Pustaka')).dy;
    expect(ditolak, lessThan(dibatalkan));
    expect(dibatalkan, lessThan(selesai));
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsNothing);
    expect(find.text('Konsultasi Diagram Alur Sistem'), findsNothing);
  });

  testWidgets('SCRUM-31 09a menampilkan keadaan memuat saat store memuat', (tester) async {
    final penahan = Completer<http.Response>();
    final store = _storeApi(MockClient((_) => penahan.future));
    await tester.pumpWidget(_bungkus(store));
    await tester.pump();

    expect(find.byKey(const Key('permintaan-memuat')), findsOneWidget);

    penahan.complete(http.Response(jsonEncode({'data': []}), 200));
    await tester.pumpAndSettle();
  });

  testWidgets('SCRUM-31 09b galat memuat menampilkan pesan dan Coba lagi memuat ulang', (
    tester,
  ) async {
    _ukuranLayar(tester);
    var panggilan = 0;
    final client = MockClient((_) async {
      panggilan++;
      return panggilan == 1
          ? http.Response(jsonEncode({'error': 'Gagal memuat data'}), 500)
          : http.Response(_dataContoh(), 200);
    });
    await tester.pumpWidget(_bungkus(_storeApi(client)));
    await tester.pumpAndSettle();

    expect(find.text('Gagal memuat data'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();

    expect(panggilan, 2);
    expect(find.text('Gagal memuat data'), findsNothing);
    expect(find.text('Review Bab 3 Metodologi Penelitian'), findsOneWidget);
  });

  testWidgets('SCRUM-31 09c kosong menampilkan tombol ke Kelola Slot', (tester) async {
    _ukuranLayar(tester);
    var kelolaSlot = 0;
    final client = MockClient((_) async => http.Response(jsonEncode({'data': []}), 200));
    await tester.pumpWidget(_bungkus(_storeApi(client), onKelolaSlot: () => kelolaSlot++));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('permintaan-kosong')), findsOneWidget);
    expect(find.text('Belum ada permintaan bimbingan.'), findsOneWidget);

    await tester.tap(find.widgetWithText(FilledButton, 'Kelola Slot Bimbingan'));
    expect(kelolaSlot, 1);
  });

  testWidgets('SCRUM-31 filter tanpa hasil menampilkan pesan tanpa tombol Kelola Slot', (
    tester,
  ) async {
    _ukuranLayar(tester);
    final data = [
      for (final b in buatBimbinganContoh())
        if (b.id == 105) b.toJson(),
    ];
    final client = MockClient((_) async => http.Response(jsonEncode({'data': data}), 200));
    await tester.pumpWidget(_bungkus(_storeApi(client)));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Disetujui'));
    await tester.pumpAndSettle();

    expect(find.text('Tidak ada permintaan pada filter Disetujui.'), findsOneWidget);
    expect(find.text('Kelola Slot Bimbingan'), findsNothing);
  });

  testWidgets('SCRUM-31 menekan kartu memanggil onBuka dengan permintaan itu', (tester) async {
    _ukuranLayar(tester);
    Bimbingan? dibuka;
    final store = BimbinganStore.contoh();
    await tester.pumpWidget(_bungkus(store, onBuka: (b) => dibuka = b));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Review Bab 3 Metodologi Penelitian'));

    expect(dibuka?.id, 105);
  });
}
