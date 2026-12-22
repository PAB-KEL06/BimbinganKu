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
      child: MaterialApp(
        home: dosen ? const LayarDetailPermintaan(id: 1) : const DetailBimbingan(id: 1),
      ),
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

    testWidgets('SCRUM-14 $peran tidak melihat pembatalan setelah jam mulai', (tester) async {
      await _buka(tester, dosen: dosen, tanggal: '2020-01-01');
      expect(find.text('Batalkan Bimbingan'), findsNothing);
    });
  }
}
