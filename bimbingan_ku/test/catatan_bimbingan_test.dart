import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

const _topik = 'Metodologi';
const _catatan = 'Perbaiki metode penelitian dan sesuaikan format penulisan.';
const _butir = [
  'Revisi subbab metodologi',
  'Tambahkan minimal 3 referensi terbaru',
  'Perbaiki format penulisan',
];

void main() {
  testWidgets('SCRUM-27 centang yang belum disimpan tidak hilang tanpa konfirmasi', (tester) async {
    final data = _DataCatatan();
    await _bukaDariRiwayat(tester, data);
    await tester.tap(find.text(_butir[1]));
    await tester.pumpAndSettle();

    for (final keluar in ['‹ Kembali', 'Profil']) {
      await tester.tap(find.text(keluar));
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget, reason: keluar);
      await tester.tap(find.text('Tetap di sini'));
      await tester.pumpAndSettle();
      expect(find.text('2 dari 3 tindak lanjut selesai'), findsOneWidget);
    }

    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
    expect(data.permintaan, isEmpty);

    await tester.tap(find.text(_topik));
    await tester.pumpAndSettle();
    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    expect(find.text('Buang perubahan?'), findsNothing);
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
  });

  testWidgets('Layar 05 dan 05a–05g menampilkan progres untuk semua kombinasi centang', (
    tester,
  ) async {
    final data = _DataCatatan();
    await _bukaDariRiwayat(tester, data);

    expect(find.text('Catatan & Tindak Lanjut'), findsOneWidget);
    expect(find.text(_catatan), findsOneWidget);
    expect(find.byType(TextField), findsNothing);
    expect(find.text('1 dari 3 tindak lanjut selesai'), findsOneWidget);

    var pilihan = 1;
    for (var kombinasi = 0; kombinasi < 8; kombinasi++) {
      final nilai = [for (var i = 0; i < _butir.length; i++) (kombinasi & (1 << i)) != 0];
      for (var i = 0; i < _butir.length; i++) {
        if (((pilihan ^ kombinasi) & (1 << i)) != 0) {
          await tester.tap(find.text(_butir[i]));
        }
      }
      await tester.pumpAndSettle();
      pilihan = kombinasi;

      final jumlah = nilai.where((selesai) => selesai).length;
      expect(find.text('$jumlah dari 3 tindak lanjut selesai'), findsOneWidget);
      expect(
        tester.widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator)).value,
        jumlah / 3,
      );
      expect(
        tester
            .widgetList<CheckboxListTile>(find.byType(CheckboxListTile))
            .map((tile) => tile.value),
        nilai,
      );
    }
    expect(data.permintaan, isEmpty);
    expect(data.selesai, [true, false, false]);
  });

  testWidgets(
    'Simpan mengirim satu perubahan dan progres 2 dari 3 tampil saat catatan dibuka lagi',
    (tester) async {
      final data = _DataCatatan();
      await _bukaDariRiwayat(tester, data);

      await tester.tap(find.text(_butir[1]));
      await tester.pumpAndSettle();
      expect(find.text('2 dari 3 tindak lanjut selesai'), findsOneWidget);
      expect(data.permintaan, isEmpty);

      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Bimbingan'), findsOneWidget);
      expect(data.permintaan, [(1, true)]);
      expect(data.selesai, [true, true, false]);

      await tester.tap(find.text(_topik));
      await tester.pumpAndSettle();
      expect(find.text('2 dari 3 tindak lanjut selesai'), findsOneWidget);

      await tester.tap(find.text(_butir[0]));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Simpan Perubahan'));
      await tester.pumpAndSettle();
      expect(data.permintaan, [(1, true), (0, false)]);
      expect(data.selesai, [false, true, false]);
    },
  );

  testWidgets('Catatan dari Beranda dapat menyimpan ulang hanya butir yang gagal', (tester) async {
    final data = _DataCatatan(gagalSekaliPada: 2);
    await _bukaAplikasi(tester, data);
    final lihat = find.text('Lihat Catatan');
    await tester.ensureVisible(lihat);
    await tester.tap(lihat);
    await tester.pumpAndSettle();

    await tester.tap(find.text(_butir[1]));
    await tester.tap(find.text(_butir[2]));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
    expect(find.text('Gagal menyimpan butir.'), findsOneWidget);
    expect(find.text('3 dari 3 tindak lanjut selesai'), findsOneWidget);
    expect(data.permintaan, [(1, true), (2, true)]);
    expect(data.selesai, [true, true, false]);

    await tester.tap(find.text('Simpan Perubahan'));
    await tester.pumpAndSettle();
    expect(data.permintaan, [(1, true), (2, true), (2, true)]);
    expect(data.selesai, [true, true, true]);
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
  });
}

Future<void> _bukaAplikasi(WidgetTester tester, _DataCatatan data) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(BimbinganKuApp(client: MockClient(data.layani)));
  await tester.pumpAndSettle();
}

Future<void> _bukaDariRiwayat(WidgetTester tester, _DataCatatan data) async {
  await _bukaAplikasi(tester, data);
  await tester.tap(find.text('Riwayat'));
  await tester.pumpAndSettle();
  await tester.tap(find.text(_topik));
  await tester.pumpAndSettle();
}

class _DataCatatan {
  _DataCatatan({this.gagalSekaliPada});

  int? gagalSekaliPada;
  final selesai = [true, false, false];
  final permintaan = <(int, bool)>[];
  static const _slot = {
    'id': 3,
    'dosen': 'Dr. Rina Amelia',
    'tanggal': '2026-12-02',
    'jamMulai': '10.00',
    'jamSelesai': '11.00',
    'lokasi': 'Ruang Dosen IS-204',
    'terisi': true,
  };

  Map<String, Object> _bimbingan() => {
    'id': 3,
    'slotId': 3,
    'slot': _slot,
    'mahasiswa': 'Mahasiswa Contoh',
    'nim': '0000000000',
    'topik': _topik,
    'status': 'selesai',
    'catatan': _catatan,
    'tindakLanjut': [
      for (final (indeks, teks) in _butir.indexed) {'teks': teks, 'selesai': selesai[indeks]},
    ],
    'dibuat': '2026-12-01T09:00:00Z',
    'diubah': '2026-12-02T10:00:00Z',
  };

  Future<http.Response> layani(http.Request request) async {
    if (request.url.path == '/api/slot') return _respons([_slot]);
    if (request.method == 'GET') return _respons([_bimbingan()]);
    expect(request.method, 'PATCH');
    expect(request.url.path, '/api/bimbingan/3');
    final isi = jsonDecode(request.body) as Map<String, dynamic>;
    expect(isi['nim'], '0000000000');
    final indeks = isi['butir'] as int;
    final nilai = isi['selesai'] as bool;
    permintaan.add((indeks, nilai));
    if (indeks == gagalSekaliPada) {
      gagalSekaliPada = null;
      return http.Response(jsonEncode({'error': 'Gagal menyimpan butir.'}), 500);
    }
    selesai[indeks] = nilai;
    return _respons(_bimbingan());
  }

  http.Response _respons(Object data) => http.Response(jsonEncode({'data': data}), 200);
}
