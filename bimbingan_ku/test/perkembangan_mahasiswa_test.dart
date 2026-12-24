import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/perkembangan_mahasiswa.dart';
import 'package:bimbingan_ku/ui/dosen/riwayat_bimbingan_dosen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

http.Response _respons(Object data, [int kode = 200]) =>
    http.Response(jsonEncode(kode == 200 ? {'data': data} : {'error': data}), kode);

Map<String, dynamic> _sesi(
  int id,
  String nim,
  String tanggal, {
  String status = 'selesai',
  String? catatan,
  List<(String, bool)> butir = const [],
}) => {
  'id': id,
  'slotId': id,
  'slot': {'tanggal': tanggal, 'jamMulai': '09.00', 'jamSelesai': '10.00', 'lokasi': 'Ruang Dosen'},
  'mahasiswa': 'Nama Sama',
  'nim': nim,
  'topik': 'Topik $id',
  'tautanDokumen': null,
  'status': status,
  'alasanTolak': null,
  'catatan': catatan,
  'tindakLanjut': [
    for (final (teks, selesai) in butir) {'teks': teks, 'selesai': selesai},
  ],
  'dibuat': '2024-01-01T00:00:00Z',
  'diubah': '2024-01-01T00:00:00Z',
  'kesiapan': null,
};

BimbinganStore _store(http.Client client) =>
    BimbinganStore(ApiBimbingan(Uri.parse('http://server.uji'), client: client));

Widget _bungkus(BimbinganStore store, Widget layar) => ChangeNotifierProvider.value(
  value: store,
  child: MaterialApp(home: layar),
);

void main() {
  testWidgets('SCRUM-43 kartu riwayat membuka perkembangan mahasiswa menurut NIM', (tester) async {
    tester.view.physicalSize = const Size(400, 1400);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final semantik = tester.ensureSemantics();
    final store = _store(
      MockClient(
        (_) async => _respons([
          _sesi(
            1,
            'A1',
            '2024-01-10',
            catatan: 'Perbaiki sitasi',
            butir: [('Rapikan format', true), ('Tambah jurnal', false)],
          ),
          _sesi(2, 'A1', '2024-02-10', catatan: 'Lanjut bab 3', butir: [('Revisi metode', true)]),
          _sesi(3, 'A1', '2024-03-10', status: 'disetujui'),
          _sesi(4, 'B2', '2024-04-10', catatan: 'Milik mahasiswa lain'),
        ]),
      ),
    );
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store, const LayarRiwayatBimbinganDosen()));
    expect(
      find.text('Pilih riwayat untuk melihat catatan bimbingan dan tindak lanjut.'),
      findsOneWidget,
    );

    await tester.tap(find.text('Bimbingan 1 • Nama Sama'));
    await tester.pumpAndSettle();
    expect(find.text('Perkembangan Mahasiswa'), findsOneWidget);
    expect(find.text('Nama Sama'), findsOneWidget);
    expect(find.text('NIM: A1'), findsOneWidget);
    expect(find.text('2 sesi selesai • 2 dari 3 tindak lanjut selesai'), findsOneWidget);
    expect(find.text('Perbaiki sitasi'), findsOneWidget);
    expect(find.text('Lanjut bab 3'), findsOneWidget);
    expect(find.text('Milik mahasiswa lain'), findsNothing);
    expect(find.text('Topik 4'), findsNothing);
    expect(
      tester.getTopLeft(find.text('Topik 3')).dy,
      lessThan(tester.getTopLeft(find.text('Topik 1')).dy),
    );
    expect(find.byType(Checkbox), findsNothing);
    expect(find.bySemanticsLabel('Selesai: Rapikan format'), findsOneWidget);
    expect(find.bySemanticsLabel('Belum selesai: Tambah jurnal'), findsOneWidget);
    semantik.dispose();

    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Perkembangan Mahasiswa'), findsNothing);
  });

  testWidgets('SCRUM-43 membuka kartu mengambil progres terbaru dari server', (tester) async {
    var selesai = false;
    final store = _store(
      MockClient(
        (_) async => _respons([
          _sesi(1, 'A1', '2024-01-10', catatan: 'Catatan', butir: [('Revisi', selesai)]),
        ]),
      ),
    );
    await store.muatPermintaanDosen();
    await tester.pumpWidget(_bungkus(store, const LayarRiwayatBimbinganDosen()));

    selesai = true;
    await tester.tap(find.text('Bimbingan 1 • Nama Sama'));
    await tester.pumpAndSettle();
    expect(find.text('1 sesi selesai • 1 dari 1 tindak lanjut selesai'), findsOneWidget);
  });

  testWidgets('SCRUM-43 keadaan memuat, galat dengan Coba lagi, dan kosong', (tester) async {
    final tahan = Completer<void>();
    var gagal = true;
    final store = _store(
      MockClient((_) async {
        await tahan.future;
        return gagal ? _respons('Gagal memuat data', 500) : _respons([]);
      }),
    );
    unawaited(store.muatPermintaanDosen());
    await tester.pumpWidget(_bungkus(store, const LayarPerkembanganMahasiswa(nim: 'A1')));
    expect(find.byKey(const Key('perkembangan-memuat')), findsOneWidget);

    tahan.complete();
    await tester.pumpAndSettle();
    expect(find.text('Gagal memuat data'), findsOneWidget);

    gagal = false;
    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(find.text('Belum ada riwayat untuk mahasiswa ini.'), findsOneWidget);
  });
}
