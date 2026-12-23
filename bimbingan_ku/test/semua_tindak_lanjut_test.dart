import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/semua_tindak_lanjut.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

const _nim = '0000000000';

http.Response _respons(Object data, [int kode = 200]) =>
    http.Response(jsonEncode(kode == 200 ? {'data': data} : {'error': data}), kode);

Map<String, dynamic> _sesi(int id, String tanggal, List<(String, bool)> butir) => {
  'id': id,
  'slotId': id,
  'slot': {'tanggal': tanggal, 'jamMulai': '09.00', 'jamSelesai': '10.00', 'lokasi': 'Ruang Dosen'},
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': _nim,
  'topik': 'Topik $id',
  'tautanDokumen': null,
  'status': 'selesai',
  'alasanTolak': null,
  'catatan': 'Catatan',
  'tindakLanjut': [
    for (final (teks, selesai) in butir) {'teks': teks, 'selesai': selesai},
  ],
  'dibuat': '2024-01-01T00:00:00Z',
  'diubah': '2024-01-01T00:00:00Z',
  'kesiapan': null,
};

class _Server {
  final data = [
    _sesi(1, '2024-01-10', [('Butir lama', false), ('Butir lama selesai', true)]),
    _sesi(2, '2024-02-10', [('Butir tuntas', true)]),
    _sesi(3, '2024-03-10', [('Butir baru', false)]),
    _sesi(4, '2024-04-10', []),
  ];
  bool gagalSimpan = false;
  bool gagalMuat = false;

  late final client = MockClient((r) async {
    if (gagalMuat) return _respons('Gagal memuat data', 500);
    if (r.url.path == '/api/slot') return _respons([]);
    if (r.method == 'GET') return _respons(data);
    if (gagalSimpan) return _respons('Server sibuk', 500);
    final isi = jsonDecode(r.body) as Map<String, dynamic>;
    final sesi = data.singleWhere((s) => r.url.path == '/api/bimbingan/${s['id']}');
    (sesi['tindakLanjut'] as List)[isi['butir'] as int]['selesai'] = isi['selesai'];
    return _respons(sesi);
  });

  BimbinganStore store() =>
      BimbinganStore(ApiBimbingan(Uri.parse('http://server.uji'), client: client), nim: _nim);
}

Widget _bungkus(BimbinganStore store) => ChangeNotifierProvider.value(
  value: store,
  child: const MaterialApp(home: LayarSemuaTindakLanjut()),
);

void _ukuranLayar(WidgetTester tester) {
  tester.view.physicalSize = const Size(400, 1200);
  tester.view.devicePixelRatio = 1;
  addTearDown(tester.view.reset);
}

void main() {
  testWidgets('SCRUM-42 kartu Beranda membuka daftar dan angkanya ikut berubah', (tester) async {
    _ukuranLayar(tester);
    final semantik = tester.ensureSemantics();
    await tester.pumpWidget(BimbinganKuApp(client: _Server().client));
    await tester.pumpAndSettle();

    final kartu = find.bySemanticsLabel('Tindak lanjut belum selesai, 2');
    expect(tester.getSemantics(kartu), isSemantics(isButton: true, hasTapAction: true));
    await tester.tap(kartu);
    await tester.pumpAndSettle();
    expect(find.text('Semua Tindak Lanjut'), findsOneWidget);

    await tester.tap(find.text('Butir lama'));
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip('Kembali'));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Tindak lanjut belum selesai, 1'), findsOneWidget);
    semantik.dispose();
  });

  testWidgets('SCRUM-42 kelompok per sesi terbaru dulu dengan filter', (tester) async {
    _ukuranLayar(tester);
    final store = _Server().store();
    await store.muat();
    await tester.pumpWidget(_bungkus(store));

    expect(find.text('Topik 3 • Minggu, 10 Maret 2024'), findsOneWidget);
    expect(find.text('1 dari 2 selesai'), findsOneWidget);
    expect(
      tester.getTopLeft(find.text('Butir baru')).dy,
      lessThan(tester.getTopLeft(find.text('Butir lama')).dy),
    );
    expect(find.text('Butir tuntas'), findsNothing);

    await tester.tap(find.widgetWithText(ChoiceChip, 'Semua'));
    await tester.pumpAndSettle();
    expect(find.text('Butir tuntas'), findsOneWidget);
    expect(find.textContaining('Topik 4'), findsNothing);
  });

  testWidgets('SCRUM-42 gagal menyimpan menampilkan pesan dan centang tetap', (tester) async {
    _ukuranLayar(tester);
    final server = _Server();
    final store = server.store();
    await store.muat();
    await tester.pumpWidget(_bungkus(store));

    server.gagalSimpan = true;
    await tester.tap(find.text('Butir baru'));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(SnackBar, 'Server sibuk'), findsOneWidget);
    final baris = find.widgetWithText(CheckboxListTile, 'Butir baru');
    expect(tester.widget<CheckboxListTile>(baris).value, isFalse);
  });

  testWidgets('SCRUM-42 galat muat ulang tetap tampil walau daftar sudah berisi', (tester) async {
    _ukuranLayar(tester);
    final server = _Server();
    final store = server.store();
    await store.muat();
    await tester.pumpWidget(_bungkus(store));

    server.gagalMuat = true;
    await store.muat();
    await tester.pumpAndSettle();
    expect(find.text('Gagal memuat data'), findsOneWidget);
    expect(find.text('Coba lagi'), findsOneWidget);
    expect(find.text('Butir baru'), findsOneWidget);
  });

  testWidgets('SCRUM-42 keadaan memuat, galat dengan Coba lagi, dan kosong', (tester) async {
    final tahan = Completer<void>();
    var gagal = true;
    final client = MockClient((r) async {
      await tahan.future;
      return gagal ? _respons('Gagal memuat data', 500) : _respons([]);
    });
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://server.uji'), client: client),
      nim: _nim,
    );
    unawaited(store.muat());
    await tester.pumpWidget(_bungkus(store));
    expect(find.byKey(const Key('tindak-lanjut-memuat')), findsOneWidget);

    tahan.complete();
    await tester.pumpAndSettle();
    expect(find.text('Gagal memuat data'), findsOneWidget);

    gagal = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Semua tindak lanjut sudah selesai.'), findsNothing);
    expect(find.text('Belum ada tindak lanjut dari dosen.'), findsOneWidget);
  });
}
