import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/form_ajukan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('SCRUM-12 pengajuan yang lewat tanpa keputusan tidak dihitung jadwal aktif', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final jadwal = _slot(1, tanggal: '2024-12-14', lokasi: 'https://meet.example.com/abc');
    final client = MockClient(
      (request) async => request.url.path == '/api/slot'
          ? _respons([jadwal])
          : _respons([_bimbingan(jadwal, 'diajukan')]),
    );
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    expect(find.text('00'), findsNWidgets(2));
    expect(find.text('01'), findsNothing);

    await _bukaDariRiwayat(tester);
    expect(find.text('Jadwal sudah lewat'), findsOneWidget);
    expect(find.text('Menunggu persetujuan dosen'), findsNothing);
    expect(find.text('Batalkan Pengajuan'), findsOneWidget);
    expect(find.widgetWithText(SelectableText, 'https://meet.example.com/abc'), findsOneWidget);
  });

  testWidgets('Detail dari Beranda memperbarui status hanya setelah pembatalan berhasil', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    var status = 'diajukan';
    var jumlahPembatalan = 0;
    final jadwal = _slot(1, lokasi: 'Ruang Pembimbing A');
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') return _respons([jadwal]);
      if (request.method == 'GET') return _respons([_bimbingan(jadwal, status)]);

      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/bimbingan/1');
      expect(jsonDecode(request.body), {'status': 'dibatalkan', 'nim': '0000000000'});
      if (++jumlahPembatalan == 1) return _respons({'error': 'Server sedang sibuk'}, kode: 500);
      status = 'dibatalkan';
      return _respons(_bimbingan(jadwal, status));
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang Pembimbing A'));
    await tester.pumpAndSettle();

    expect(find.text('Detail Bimbingan'), findsOneWidget);
    expect(find.text('Diajukan'), findsOneWidget);
    expect(find.text('Dr. Rina Amelia'), findsOneWidget);
    expect(find.text('https://example.com/dokumen'), findsOneWidget);
    expect(find.textContaining('17 Desember 2099 • 10.00–11.00 WIB'), findsOneWidget);

    final batalkan = find.text('Batalkan Pengajuan');
    await tester.ensureVisible(batalkan);
    // Batal di dialog tidak mengirim apa pun.
    await tester.tap(batalkan);
    await tester.pumpAndSettle();
    expect(find.text('Batalkan pengajuan?'), findsOneWidget);
    await tester.tap(find.text('Tidak'));
    await tester.pumpAndSettle();
    expect(jumlahPembatalan, 0);

    await tester.tap(batalkan);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();
    expect(find.text('Server sedang sibuk'), findsOneWidget);
    expect(find.text('Diajukan'), findsOneWidget);

    await tester.tap(batalkan);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, batalkan'));
    await tester.pumpAndSettle();
    expect(jumlahPembatalan, 2);
    expect(find.text('Server sedang sibuk'), findsNothing);
    expect(find.text('Dibatalkan'), findsOneWidget);
    expect(batalkan, findsNothing);
  });

  testWidgets(
    'SCRUM-12 nama dosen tetap tampil di Beranda dan Detail walau data slot gagal dimuat',
    (tester) async {
      _ukuranPonsel(tester);
      final client = MockClient(
        (request) async => request.url.path == '/api/slot'
            ? _respons({'error': 'Server sibuk'}, kode: 500)
            : _respons([_bimbingan(_slot(1, lokasi: 'Ruang Pembimbing A'), 'diajukan')]),
      );
      await tester.pumpWidget(BimbinganKuApp(client: client));
      await tester.pumpAndSettle();
      expect(find.textContaining('Dr. Rina Amelia'), findsOne);
      await tester.tap(find.text('Ruang Pembimbing A'));
      await tester.pumpAndSettle();
      expect(find.text('Detail Bimbingan'), findsOne);
      expect(find.text('Dr. Rina Amelia'), findsOne);
    },
  );

  testWidgets('Detail disetujui dari Riwayat tetap menampilkan lokasi tanpa aksi pembatalan', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final jadwal = _slot(1, lokasi: 'Ruang Bimbingan 03a');
    final client = MockClient((request) async {
      expect(request.method, 'GET');
      return request.url.path == '/api/slot'
          ? _respons([jadwal])
          : _respons([_bimbingan(jadwal, 'disetujui')]);
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await _bukaDariRiwayat(tester);

    expect(find.byType(DetailBimbingan), findsOneWidget);
    expect(find.text('Disetujui'), findsOneWidget);
    expect(find.text('Bimbingan disetujui'), findsOneWidget);
    expect(find.text('Ruang Bimbingan 03a'), findsOneWidget);
    expect(find.text('Batalkan Pengajuan'), findsNothing);
    expect(find.text('Ajukan Ulang'), findsNothing);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);
  });

  testWidgets('Detail ditolak menampilkan alasan dan pengajuan ulang kembali ke Beranda', (
    tester,
  ) async {
    _ukuranPonsel(tester);
    final jadwalLama = _slot(1, tanggal: '2024-12-14', lokasi: 'Ruang Slot Lama');
    final jadwalBaru = _slot(2, lokasi: 'Ruang Slot Baru');
    final ditolak = _bimbingan(jadwalLama, 'ditolak', alasan: 'Jadwal bentrok dengan rapat.');
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') return _respons([jadwalLama, jadwalBaru]);
      if (request.method == 'GET') return _respons([ditolak]);
      expect(request.method, 'POST');
      expect(jsonDecode(request.body), {
        'slotId': 2,
        'mahasiswa': 'Mahasiswa Contoh',
        'nim': '0000000000',
        'topik': 'Revisi Bab 3',
        'tautanDokumen': 'https://example.com/dokumen',
      });
      return _respons(_bimbingan(jadwalBaru, 'diajukan'), kode: 201);
    });
    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await _bukaDariRiwayat(tester);

    expect(find.text('Pengajuan ditolak'), findsOneWidget);
    expect(find.textContaining('Jadwal bentrok dengan rapat.'), findsOneWidget);
    expect(find.text('Batalkan Pengajuan'), findsNothing);
    await tester.tap(find.text('Ajukan Ulang'));
    await tester.pumpAndSettle();

    expect(find.byType(FormAjukan), findsOneWidget);
    expect(find.text('Revisi Bab 3'), findsOneWidget);
    expect(find.text('https://example.com/dokumen'), findsOneWidget);
    expect(find.text('Ruang Slot Lama'), findsNothing);
    await tester.tap(find.text('Ruang Slot Baru'));
    await tester.ensureVisible(find.text('Kirim Pengajuan'));
    await tester.tap(find.text('Kirim Pengajuan'));
    await tester.pumpAndSettle();

    expect(find.text('Beranda Mahasiswa'), findsOneWidget);
    expect(find.text('Pengajuan terkirim'), findsOneWidget);
    await tester.pump(const Duration(seconds: 2));
  });
}

void _ukuranPonsel(WidgetTester tester) {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 844);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
}

Future<void> _bukaDariRiwayat(WidgetTester tester) async {
  await tester.tap(find.text('Riwayat'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Revisi Bab 3'));
  await tester.pumpAndSettle();
}

http.Response _respons(Object data, {int kode = 200}) =>
    http.Response(jsonEncode(kode < 400 ? {'data': data} : data), kode);

Map<String, Object> _slot(int id, {String tanggal = '2099-12-17', required String lokasi}) => {
  'id': id,
  'dosen': 'Dr. Rina Amelia',
  'tanggal': tanggal,
  'jamMulai': '10.00',
  'jamSelesai': '11.00',
  'lokasi': lokasi,
  'terisi': false,
};

Map<String, Object> _bimbingan(Map<String, Object> slot, String status, {String? alasan}) => {
  'id': slot['id']!,
  'slotId': slot['id']!,
  'slot': slot,
  'dosen': slot['dosen']!,
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Revisi Bab 3',
  'tautanDokumen': 'https://example.com/dokumen',
  'status': status,
  'alasanTolak': ?alasan,
  'tindakLanjut': const [],
  'dibuat': '2024-11-20T09:00:00Z',
  'diubah': '2024-11-20T09:00:00Z',
};
