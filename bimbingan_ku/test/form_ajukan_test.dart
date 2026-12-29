import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:bimbingan_ku/ui/form/form_ajukan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('SCRUM-26 pengajuan kedua ditolak: slot tetap terpilih dan galat tidak bocor', (
    tester,
  ) async {
    const pesan = 'Masih ada pengajuan bimbingan yang aktif.';
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final client = MockClient((request) async {
      if (request.method == 'POST') return http.Response(jsonEncode({'error': pesan}), 409);
      return _respons(request.url.path == '/api/slot' ? [_slot(2, 'Ruang tersedia')] : []);
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang tersedia'));
    await tester.enterText(find.byType(TextFormField).first, 'Revisi Bab 3');
    await tester.ensureVisible(find.text('Kirim Pengajuan'));
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();
    expect(find.text(pesan), findsOneWidget);
    expect(find.text('Pilih slot bimbingan.'), findsNothing);

    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    expect(find.byType(FormAjukan), findsNothing);
    expect(find.text(pesan), findsNothing);
  });

  testWidgets('SCRUM-26 slot yang dihapus dosen (404) hilang dari pilihan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    var dihapus = false;
    final client = MockClient((request) async {
      if (request.method == 'POST') {
        dihapus = true;
        return http.Response(jsonEncode({'error': 'Slot tidak ditemukan'}), 404);
      }
      return _respons(
        request.url.path == '/api/slot' && !dihapus ? [_slot(2, 'Ruang tersedia')] : [],
      );
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang tersedia'));
    await tester.enterText(find.byType(TextFormField).first, 'Revisi Bab 3');
    await tester.ensureVisible(find.text('Kirim Pengajuan'));
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();
    expect(find.text('Slot tidak ditemukan'), findsOneWidget);
    expect(find.text('Ruang tersedia'), findsNothing);
    expect(find.text('Revisi Bab 3'), findsOneWidget);
  });

  testWidgets('SCRUM-26 isian form tidak hilang tanpa konfirmasi', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.reset);
    final client = MockClient(
      (r) async => _respons(r.url.path == '/api/slot' ? [_slot(2, 'Ruang tersedia')] : []),
    );
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(FormAjukan), findsNothing);

    for (final (bidang, keluar) in [(0, '‹ Kembali'), (1, 'Beranda'), (0, 'Riwayat')]) {
      await tester.tap(find.text('Ajukan Bimbingan'));
      await tester.pumpAndSettle();
      await tester.enterText(find.byType(TextFormField).at(bidang), 'Belum terkirim');
      await tester.pumpAndSettle();
      await tester.tap(find.text(keluar).last);
      await tester.pumpAndSettle();
      expect(find.text('Buang perubahan?'), findsOneWidget, reason: keluar);
      await tester.tap(find.text('Tetap di sini'));
      await tester.pumpAndSettle();
      expect(find.text('Belum terkirim'), findsOneWidget, reason: keluar);

      await tester.tap(find.text(keluar).last);
      await tester.pumpAndSettle();
      await tester.tap(find.text('Buang'));
      await tester.pumpAndSettle();
      expect(find.byType(FormAjukan), findsNothing, reason: keluar);
    }
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
  });

  test('SCRUM-26 tautan lebih dari 2000 huruf ditolak di form', () {
    String tautan(int panjang) => 'https://a.id/'.padRight(panjang, 'a');
    expect(validasiTautan(tautan(2000)), isNull);
    expect(validasiTautan(tautan(2001)), 'Tautan maksimal 2000 huruf');
  });

  testWidgets('SCRUM-26 topik lebih dari 200 huruf ditolak di form', (tester) async {
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      return _respons(request.url.path == '/api/slot' ? [_slot(2, 'Ruang tersedia')] : []);
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang tersedia'));
    await tester.enterText(find.byType(TextFormField).first, 'a' * 201);
    await tester.ensureVisible(find.text('Kirim Pengajuan'));
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();
    expect(find.text('Topik maksimal 200 huruf'), findsOneWidget);
  });

  testWidgets('SCRUM-26 slot yang sudah mulai tidak ditawarkan karena server menolaknya', (
    tester,
  ) async {
    final hariIni = DateTime.now().toUtc().add(const Duration(hours: 7)).toIso8601String();
    final berlangsung = {
      ..._slot(7, 'Ruang berlangsung', tanggal: hariIni.substring(0, 10)),
      'jamMulai': '00.00',
      'jamSelesai': '23.59',
    };
    final client = MockClient(
      (r) async =>
          _respons(r.url.path == '/api/slot' ? [_slot(2, 'Ruang tersedia'), berlangsung] : []),
    );
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    expect(find.text('Ruang tersedia'), findsOneWidget);
    expect(find.text('Ruang berlangsung'), findsNothing);
  });

  testWidgets('Form memfilter slot per dosen dan menyimpan centang dari referensi kesiapan', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final slotLalu = _slot(9, 'Ruang pertemuan lalu', tanggal: '2024-12-02');
    final slotPengajuan = _slot(6, 'Ruang pengajuan aktif');
    var butirSelesai = false;
    var jumlahCentang = 0;
    Map<String, Object> pertemuanLalu() => _bimbingan(
      9,
      slotLalu,
      'selesai',
      tindakLanjut: [
        {'teks': 'Tambahkan referensi terbaru', 'selesai': butirSelesai},
      ],
    );

    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') {
        return _respons([
          _slot(2, 'Ruang tersedia'),
          _slot(3, 'Ruang terisi', terisi: true),
          _slot(4, 'Ruang lampau', tanggal: '2024-12-04'),
          _slot(5, 'Ruang Dosen B', dosen: 'Dosen B'),
          slotPengajuan,
        ]);
      }
      if (request.method == 'GET') {
        return _respons([
          pertemuanLalu(),
          _bimbingan(
            10,
            slotPengajuan,
            'diajukan',
            kesiapan: {'selesai': butirSelesai ? 1 : 0, 'total': 1, 'dariBimbinganId': 9},
          ),
        ]);
      }
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/bimbingan/9');
      expect(jsonDecode(request.body), {'nim': '0000000000', 'butir': 0, 'selesai': true});
      jumlahCentang++;
      butirSelesai = true;
      return _respons(pertemuanLalu());
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    final form = find.byType(FormAjukan);
    Finder teksForm(String teks) => find.descendant(of: form, matching: find.text(teks));
    expect(teksForm('Ruang tersedia'), findsOneWidget);
    for (final ruang in [
      'Ruang terisi',
      'Ruang lampau',
      'Ruang Dosen B',
      'Ruang pengajuan aktif',
    ]) {
      expect(teksForm(ruang), findsNothing);
    }

    expect(teksForm('Tindak lanjut pertemuan lalu'), findsOneWidget);
    expect(teksForm('0 dari 1 selesai'), findsOneWidget);
    final butir = teksForm('Tambahkan referensi terbaru');
    await tester.ensureVisible(butir);
    await tester.tap(butir);
    await tester.pumpAndSettle();
    expect(jumlahCentang, 1);
    expect(teksForm('1 dari 1 selesai'), findsOneWidget);
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);

    await tester.tap(teksForm('Ruang tersedia'));
    final dosen = find.byType(DropdownButton<String>);
    await tester.ensureVisible(dosen);
    await tester.tap(dosen);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Dosen B').last);
    await tester.pumpAndSettle();
    expect(teksForm('Ruang Dosen B'), findsOneWidget);
    expect(teksForm('Ruang tersedia'), findsNothing);
    expect(teksForm('Tindak lanjut pertemuan lalu'), findsNothing);
    await tester.tap(teksForm('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.byType(FormAjukan), findsNothing);
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
  });

  testWidgets('Respons pengajuan tak terduga menampilkan galat dan tidak mengunci form', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final client = MockClient((request) async {
      if (request.method == 'POST') return _respons({'id': 'bukan-angka'});
      if (request.url.path == '/api/slot') return _respons([_slot(2, 'Ruang tersedia')]);
      return _respons([]);
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    final form = find.byType(FormAjukan);
    await tester.tap(find.descendant(of: form, matching: find.text('Ruang tersedia')));
    await tester.enterText(
      find.descendant(of: form, matching: find.byType(TextFormField)).first,
      'Revisi Bab 3',
    );
    final kirim = find.descendant(of: form, matching: find.text('Kirim Pengajuan'));
    await tester.ensureVisible(kirim);
    await tester.tap(kirim);
    await tester.pumpAndSettle();

    expect(find.text('Terjadi kesalahan. Coba lagi.'), findsOneWidget);
    expect(find.text('Mengirim…'), findsNothing);
    expect(find.text('Kirim Pengajuan'), findsOneWidget);
  });
}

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

Map<String, Object> _bimbingan(
  int id,
  Map<String, Object> slot,
  String status, {
  List<Map<String, Object>> tindakLanjut = const [],
  Map<String, int>? kesiapan,
}) => {
  'id': id,
  'slotId': slot['id']!,
  'slot': slot,
  'dosen': slot['dosen']!,
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Revisi Bab 3',
  'status': status,
  'tindakLanjut': tindakLanjut,
  'dibuat': '2024-11-20T09:00:00Z',
  'diubah': '2024-11-20T09:00:00Z',
  'kesiapan': ?kesiapan,
};
