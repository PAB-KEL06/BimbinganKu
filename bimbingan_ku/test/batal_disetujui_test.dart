import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/detail_permintaan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Map<String, Object?> _bimbingan(String tanggal, {Map<String, Object?> ubah = const {}}) => {
  'id': 1,
  'slotId': 1,
  'slot': {'tanggal': tanggal, 'jamMulai': '10.00', 'jamSelesai': '11.00', 'lokasi': 'Ruang 1'},
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Bab 1',
  'tautanDokumen': null,
  'status': 'disetujui',
  'alasanTolak': null,
  'catatan': null,
  'tindakLanjut': <Object>[],
  'dibuat': '2026-12-09T09:00:00Z',
  'diubah': '2026-12-09T09:00:00Z',
  ...ubah,
};

http.Response _data(Object? data) =>
    http.Response(jsonEncode({'data': data}), 200, headers: {'content-type': 'application/json'});

Future<List<Object?>> _buka(
  WidgetTester tester, {
  required bool dosen,
  String tanggal = '2099-12-17',
  ValueChanged<int>? onPilihTab,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final dikirim = <Object?>[];
  var data = _bimbingan(tanggal);
  final client = MockClient((r) async {
    if (r.url.path == '/api/slot') return _data(<Object>[]);
    if (r.method == 'GET') return _data([data]);
    final isi = jsonDecode(r.body) as Map<String, dynamic>;
    dikirim.add(isi);
    data = _bimbingan(
      tanggal,
      ubah: {
        'status': 'dibatalkan',
        'alasanBatal': isi['alasanBatal'],
        'dibatalkanOleh': dosen ? 'dosen' : 'mahasiswa',
      },
    );
    return _data(data);
  });
  final store = BimbinganStore(
    ApiBimbingan(Uri.parse('http://server.uji'), client: client),
    mahasiswa: 'Mahasiswa Contoh',
    nim: '0000000000',
    dosen: 'Dosen Contoh A',
  );
  await (dosen ? store.muatPermintaanDosen() : store.muat());
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(home: const Scaffold(body: Text('Layar awal'))),
    ),
  );
  tester
      .state<NavigatorState>(find.byType(Navigator))
      .push(
        MaterialPageRoute<void>(
          builder: (_) => dosen
              ? const LayarDetailPermintaan(id: 1)
              : DetailBimbingan(id: 1, onPilihTab: onPilihTab),
        ),
      );
  await tester.pumpAndSettle();
  return dikirim;
}

void main() {
  for (final (dosen, pelaku, keterangan) in [
    (false, {'nim': '0000000000'}, 'Alasan mahasiswa: Sakit'),
    (true, {'dosen': 'Dosen Contoh A'}, 'Alasan dosen: Sakit'),
  ]) {
    final peran = dosen ? 'dosen' : 'mahasiswa';

    testWidgets('SCRUM-14 $peran membatalkan bimbingan disetujui dengan alasan wajib', (
      tester,
    ) async {
      final dikirim = await _buka(tester, dosen: dosen);
      final tombol = find.text('Batalkan Bimbingan');

      await tester.scrollUntilVisible(tombol, 200, scrollable: find.byType(Scrollable).first);
      await tester.tap(tombol);
      await tester.pumpAndSettle();
      expect(find.text('Alasan pembatalan wajib diisi.'), findsOneWidget);
      expect(dikirim, isEmpty);

      await tester.enterText(find.byKey(const Key('isian-alasan-batal')), 'Sakit');
      await tester.ensureVisible(tombol);
      await tester.tap(tombol);
      await tester.pumpAndSettle();
      expect(dikirim, [
        {'status': 'dibatalkan', ...pelaku, 'alasanBatal': 'Sakit'},
      ]);
      expect(find.textContaining(keterangan), findsOneWidget);
      expect(tombol, findsNothing);
    });

    testWidgets('SCRUM-14 $peran: alasan pembatalan tidak hilang tanpa konfirmasi', (tester) async {
      final tab = <int>[];
      final keluar = <(List<int>, Future<void> Function())>[
        ([], () => tester.binding.handlePopRoute()),
        if (!dosen) ...[
          ([], () => tester.tap(find.text('‹ Kembali'))),
          ([0], () => tester.tap(find.text('Beranda'))),
          ([2], () => tester.tap(find.text('Logbook'))),
        ],
      ];
      for (final (tujuan, aksi) in keluar) {
        tab.clear();
        final dikirim = await _buka(tester, dosen: dosen, onPilihTab: tab.add);
        final isian = find.byKey(const Key('isian-alasan-batal'));
        await tester.scrollUntilVisible(isian, 200, scrollable: find.byType(Scrollable).first);
        await tester.enterText(isian, 'Sakit');
        await tester.pumpAndSettle();
        await aksi();
        await tester.pumpAndSettle();
        expect(find.text('Buang perubahan?'), findsOneWidget);
        await tester.tap(find.text('Tetap di sini'));
        await tester.pumpAndSettle();
        expect(find.text('Sakit'), findsOneWidget);
        expect(tab, isEmpty);

        await aksi();
        await tester.pumpAndSettle();
        await tester.tap(find.text('Buang'));
        await tester.pumpAndSettle();
        expect(find.text('Layar awal'), findsOneWidget);
        expect(dikirim, isEmpty);
        expect(tab, tujuan);
        await tester.pumpWidget(const SizedBox());
      }
    });

    testWidgets('SCRUM-14 $peran: pembaca layar membaca kolom alasan terpisah', (tester) async {
      await _buka(tester, dosen: dosen);
      final isian = find.byKey(const Key('isian-alasan-batal'));
      await tester.scrollUntilVisible(isian, 200, scrollable: find.byType(Scrollable).first);
      final label = tester.getSemantics(isian).label;
      expect(label, contains('Alasan pembatalan'));
      expect(label, isNot(contains('Bab 1')));
    });

    testWidgets('SCRUM-14 $peran tanpa alasan keluar tanpa konfirmasi', (tester) async {
      await _buka(tester, dosen: dosen);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Layar awal'), findsOneWidget);
    });

    testWidgets('SCRUM-14 $peran tidak melihat pembatalan setelah jam mulai', (tester) async {
      await _buka(tester, dosen: dosen, tanggal: '2020-01-01');
      expect(find.text('Batalkan Bimbingan'), findsNothing);
    });
  }
}
