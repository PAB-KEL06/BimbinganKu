import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/detail_permintaan.dart';
import 'package:bimbingan_ku/ui/dosen/input_catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/kelola_slot_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/permintaan_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('SCRUM-31 slot di Beranda urut jam dan segar saat kembali dari tab lain', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    var terisi = false;
    final klien = MockClient((request) async {
      if (request.url.path != '/api/slot') return _respons([]);
      return _respons([
        {..._slot(1, 'Ruang siang'), 'jamMulai': '13.00', 'jamSelesai': '14.00'},
        _slot(2, 'Ruang pagi', terisi: terisi),
      ]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();
    expect(_angkaKartu('Slot tersedia', '02'), findsOneWidget);
    await tester.tap(find.widgetWithText(ChoiceChip, 'Slot Saya'));
    await tester.pumpAndSettle();
    expect(
      tester.getTopLeft(find.text('Ruang pagi')).dy,
      lessThan(tester.getTopLeft(find.text('Ruang siang')).dy),
    );

    terisi = true;
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beranda'));
    await tester.pumpAndSettle();
    expect(_angkaKartu('Slot tersedia', '01'), findsOneWidget);
  });

  for (final gelap in [false, true]) {
    testWidgets('SCRUM-31 Beranda dosen mengikuti desain 07, mode ${gelap ? 'gelap' : 'terang'}', (
      tester,
    ) async {
      _ukuranPonsel(tester);
      tester.platformDispatcher.platformBrightnessTestValue = gelap
          ? Brightness.dark
          : Brightness.light;
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      final klien = _klienDosen(
        (_) async => _respons([_permintaan(1, dibuat: '2099-12-14T09:00:00Z', topik: 'Revisi')]),
      );
      await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
      await tester.pumpAndSettle();

      final sapaan = find.textContaining('Halo, ');
      expect(tester.widget<Text>(sapaan).data, endsWith('! 👋'));
      final tema = Theme.of(tester.element(sapaan));
      expect(tema.brightness, gelap ? Brightness.dark : Brightness.light);
      expect(
        find.byWidgetPredicate((w) => w is CustomPaint && w.painter is PitaBeranda),
        findsOneWidget,
      );

      final angka = tester.widget<Material>(
        find
            .descendant(of: find.byType(KartuStatistikBeranda), matching: find.byType(Material))
            .first,
      );
      expect((angka.shape! as RoundedRectangleBorder).side, BorderSide.none);

      void periksaKartu(Finder isi) {
        final kartu = tester.widget<Card>(find.ancestor(of: isi, matching: find.byType(Card)));
        expect(kartu.color, permukaanAplikasi(tema));
        expect((kartu.shape! as RoundedRectangleBorder).side.color, garisAplikasi(tema));
      }

      periksaKartu(find.text('Revisi • Mahasiswa 1'));
      for (final chip in tester.widgetList<ChoiceChip>(find.byType(ChoiceChip))) {
        expect(chip.shape, isNull, reason: 'sudut chip diambil dari tema');
      }
      await tester.tap(find.widgetWithText(ChoiceChip, 'Slot Saya'));
      await tester.pumpAndSettle();
      periksaKartu(find.text('Ruang A'));
    });
  }

  testWidgets('Beranda menghitung permintaan menunggu dan menampilkan dua permintaan terbaru', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final klien = _klienDosen((_) async {
      return _respons([
        _permintaan(1, dibuat: '2099-12-10T09:00:00Z', topik: 'Permintaan lama'),
        _permintaan(2, dibuat: '2099-12-14T08:00:00Z', topik: 'Revisi Bab 3', status: 'disetujui'),
        _permintaan(3, dibuat: '2099-12-14T09:00:00Z', topik: 'Rancangan pengujian'),
        _permintaan(4, dibuat: '2099-12-13T09:00:00Z', topik: 'Konsultasi judul'),
      ]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();

    expect(_angkaKartu('Permintaan', '03'), findsOneWidget);
    expect(_angkaKartu('Slot tersedia', '02'), findsOneWidget);
    expect(find.text('Permintaan terbaru'), findsOneWidget);
    final terbaru = find.text('Rancangan pengujian • Mahasiswa 3');
    final kedua = find.text('Revisi Bab 3 • Mahasiswa 2');
    expect(terbaru, findsOneWidget);
    expect(kedua, findsOneWidget);
    expect(tester.getTopLeft(terbaru).dy, lessThan(tester.getTopLeft(kedua).dy));
    expect(find.text('Diajukan'), findsOneWidget);
    expect(find.text('Disetujui'), findsOneWidget);
    expect(find.textContaining('Permintaan lama'), findsNothing);
    expect(find.textContaining('Data beranda mahasiswa'), findsNothing);
  });

  testWidgets(
    'SCRUM-31 kartu Beranda tidak menampilkan permintaan dibatalkan, daftar penuh tetap',
    (tester) async {
      _ukuranPonsel(tester);
      final klien = _klienDosen((_) async {
        return _respons([
          _permintaan(
            1,
            dibuat: '2099-12-14T09:00:00Z',
            topik: 'Sudah batal',
            status: 'dibatalkan',
          ),
          _permintaan(2, dibuat: '2099-12-13T09:00:00Z', topik: 'Masih aktif'),
        ]);
      });
      await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
      await tester.pumpAndSettle();

      expect(find.text('Masih aktif • Mahasiswa 2'), findsOneWidget);
      expect(find.text('Sudah batal • Mahasiswa 1'), findsNothing);

      await tester.tap(find.text('Lihat semua permintaan'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Lainnya'));
      await tester.pumpAndSettle();
      expect(find.textContaining('Sudah batal'), findsOneWidget);
    },
  );

  testWidgets('SCRUM-31 mengetuk kartu permintaan di Beranda membuka Detail Permintaan', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final klien = _klienDosen((_) async {
      return _respons([
        _permintaan(1, dibuat: '2099-12-14T09:00:00Z', topik: 'Rancangan pengujian'),
      ]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();

    expect(
      find.text('Ketuk permintaan untuk melihat detail dan memberi keputusan.'),
      findsOneWidget,
    );
    await tester.tap(find.text('Rancangan pengujian • Mahasiswa 1'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Permintaan'), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsOneWidget);
  });

  testWidgets('SCRUM-31 Lihat semua permintaan membuka layar 09 dengan permintaan diajukan', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final klien = _klienDosen((_) async {
      return _respons([
        _permintaan(1, dibuat: '2099-12-14T09:00:00Z', topik: 'Rancangan pengujian'),
        _permintaan(2, dibuat: '2099-12-14T08:00:00Z', topik: 'Revisi Bab 3', status: 'disetujui'),
      ]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lihat semua permintaan'));
    await tester.pumpAndSettle();

    expect(find.byType(LayarPermintaanBimbingan), findsOneWidget);
    expect(find.text('Rancangan pengujian'), findsOneWidget);
    expect(find.text('Revisi Bab 3'), findsNothing);

    await tester.tap(find.text('Rancangan pengujian'));
    await tester.pumpAndSettle();

    expect(find.byType(LayarDetailPermintaan), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Setuju'), findsOneWidget);
  });

  testWidgets('SCRUM-33 Setuju lalu Isi Catatan Bimbingan membuka layar 11', (tester) async {
    _ukuranPonsel(tester);
    final data = _permintaan(1, dibuat: '2099-12-14T09:00:00Z', topik: 'Rancangan pengujian');
    final dasar = _klienDosen((_) async => _respons([data]));
    final klien = MockClient(
      (request) async => request.method == 'PATCH'
          ? _respons({...data, 'status': 'disetujui'})
          : http.Response.fromStream(await dasar.send(http.Request('GET', request.url))),
    );
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();

    await tester.tap(find.text('Lihat semua permintaan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Rancangan pengujian'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(FilledButton, 'Isi Catatan Bimbingan'));
    await tester.pumpAndSettle();

    expect(find.byType(LayarInputCatatanBimbingan), findsOneWidget);
    expect(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'), findsOneWidget);
  });

  testWidgets('Slot Saya mempratinjau slot dosen dan Kelola Slot membuka layar 08', (tester) async {
    _ukuranPonsel(tester);
    final klien = _klienDosen((_) async => _respons([]));
    await tester.pumpWidget(BimbinganKuApp(client: klien, peranAwal: PeranPengguna.dosen));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ChoiceChip, 'Slot Saya'));
    await tester.pumpAndSettle();
    expect(find.text('Slot saya'), findsOneWidget);
    expect(find.text('Ruang A'), findsOneWidget);
    expect(find.text('Ruang dosen lain'), findsNothing);
    expect(find.text('Permintaan terbaru'), findsNothing);

    await tester.tap(find.text('Kelola Slot Bimbingan'));
    await tester.pumpAndSettle();
    expect(find.byType(KelolaSlotBimbingan), findsOneWidget);
    expect(find.text('Kelola Slot Bimbingan'), findsOneWidget);
    expect(find.text('Ruang A'), findsOneWidget);
    expect(find.text('Ruang dosen lain'), findsNothing);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);
  });

  testWidgets('Mode Dosen membuka Beranda dan dapat memuat ulang permintaan yang gagal', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final pertama = Completer<http.Response>();
    var jumlah = 0;
    final klien = _klienDosen((_) async {
      if (++jumlah == 1) return pertama.future;
      return _respons([_permintaan(1, dibuat: '2099-12-14T12:00:00Z', topik: 'Konsultasi ulang')]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: klien));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dosen'));
    await tester.drag(find.byType(ListView).first, const Offset(0, -300));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tombol-simpan-profil')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Beranda'));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.text('Beranda Dosen'), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(_angkaKartu('Permintaan', '—'), findsOneWidget);
    pertama.complete(http.Response(jsonEncode({'error': 'Permintaan gagal dimuat.'}), 500));
    await tester.pumpAndSettle();
    expect(find.text('Permintaan gagal dimuat.'), findsOneWidget);

    await tester.tap(find.text('Coba lagi'));
    await tester.pumpAndSettle();
    expect(jumlah, 2);
    expect(_angkaKartu('Permintaan', '01'), findsOneWidget);
    expect(find.text('Konsultasi ulang • Mahasiswa 1'), findsOneWidget);
  });
}

Finder _angkaKartu(String label, String angka) => find.descendant(
  of: find.widgetWithText(KartuStatistikBeranda, label),
  matching: find.text(angka),
);

void _ukuranPonsel(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

MockClient _klienDosen(Future<http.Response> Function(http.Request) tanganiDosen) =>
    MockClient((request) async {
      expect(request.method, 'GET');
      if (request.url.path == '/api/slot') {
        return _respons([
          _slot(1, 'Ruang A'),
          _slot(2, 'Ruang B'),
          _slot(3, 'Ruang terisi', terisi: true),
          _slot(4, 'Ruang lama', tanggal: '2024-12-12'),
          _slot(5, 'Ruang dosen lain', dosen: 'Dosen lain'),
        ]);
      }
      if (request.url.queryParameters.containsKey('dosen')) {
        expect(request.url.queryParameters, {'dosen': 'Dr. Rina Amelia'});
        return tanganiDosen(request);
      }
      expect(request.url.queryParameters, {'mahasiswa': 'Mahasiswa Contoh'});
      return _respons([
        {
          ..._permintaan(9, dibuat: '2099-12-15T09:00:00Z', topik: 'Data beranda mahasiswa'),
          'mahasiswa': 'Mahasiswa Contoh',
          'nim': '0000000000',
        },
      ]);
    });

http.Response _respons(Object data) => http.Response(jsonEncode({'data': data}), 200);

Map<String, Object> _slot(
  int id,
  String lokasi, {
  String dosen = 'Dr. Rina Amelia',
  String tanggal = '2099-12-17',
  bool terisi = false,
}) => {
  'id': id,
  'dosen': dosen,
  'tanggal': tanggal,
  'jamMulai': '10.00',
  'jamSelesai': '11.00',
  'lokasi': lokasi,
  'terisi': terisi,
};

Map<String, Object> _permintaan(
  int id, {
  required String dibuat,
  required String topik,
  String status = 'diajukan',
}) => {
  'id': id,
  'slotId': id,
  'slot': _slot(id, 'Ruang permintaan'),
  'mahasiswa': 'Mahasiswa $id',
  'nim': '452221000$id',
  'topik': topik,
  'status': status,
  'tindakLanjut': const [],
  'dibuat': dibuat,
  'diubah': dibuat,
};
