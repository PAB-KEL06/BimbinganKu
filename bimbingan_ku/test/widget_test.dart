import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('Beranda menampilkan jadwal terdekat dan status dari penyegaran API', (tester) async {
    var status = 'diajukan';
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') {
        return _respons([_slot(1), _slot(2, tanggal: '2099-12-20')]);
      }
      expect(request.url.queryParameters, {'mahasiswa': 'Mahasiswa Contoh'});
      return _respons([
        _bimbingan(2, 'diajukan', tanggal: '2099-12-20'),
        _bimbingan(1, status),
        _bimbingan(3, 'dibatalkan', tanggal: '2099-12-01'),
      ]);
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    expect(find.text('Beranda Mahasiswa'), findsOneWidget);
    expect(find.text('02'), findsOneWidget);
    expect(find.textContaining('14 Desember 2099 • 09.00–10.00 WIB'), findsOneWidget);
    expect(find.text('Diajukan'), findsOneWidget);

    status = 'disetujui';
    await tester.widget<RefreshIndicator>(find.byType(RefreshIndicator)).onRefresh();
    await tester.pumpAndSettle();
    expect(find.text('Disetujui'), findsOneWidget);
    expect(find.text('Diajukan'), findsNothing);
  });

  testWidgets('Tindak lanjut dapat dicentang dan hitungan berkurang setelah disimpan', (
    tester,
  ) async {
    final catatan = _bimbingan(
      9,
      'selesai',
      tanggal: '2024-12-02',
      tindakLanjut: [
        {'teks': 'Tambahkan referensi terbaru', 'selesai': false},
      ],
    );
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') return _respons([]);
      if (request.method == 'GET') return _respons([catatan]);
      expect(request.method, 'PATCH');
      expect(request.url.path, '/api/bimbingan/9');
      expect(jsonDecode(request.body), {'nim': '0000000000', 'butir': 0, 'selesai': true});
      return _respons({
        ...catatan,
        'tindakLanjut': [
          {'teks': 'Tambahkan referensi terbaru', 'selesai': true},
        ],
      });
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    expect(find.text('01'), findsOneWidget);

    await tester.tap(find.text('Tambahkan referensi terbaru'));
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(find.byType(CheckboxListTile)).value, isTrue);
    expect(find.text('01'), findsNothing);
    expect(find.text('00'), findsNWidgets(2));
  });

  testWidgets('Navigasi Beranda membuka riwayat, profil, dan pembaruan status', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 760);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') return _respons([_slot(1)]);
      return _respons([_bimbingan(1, 'diajukan')]);
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    expect(find.text('Halo, Mahasiswa! 👋'), findsOneWidget);
    expect(find.text('Jadwal Aktif'), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 0);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
    expect(find.text('Revisi Bab 3'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Mahasiswa'), findsOneWidget);
    expect(find.text('Mahasiswa Contoh'), findsOneWidget);
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();

    await tester.tap(find.byTooltip('Notifikasi'));
    await tester.pumpAndSettle();
    expect(find.text('Notifikasi'), findsOneWidget);
    expect(find.text('Revisi Bab 3'), findsOneWidget);
  });

  testWidgets('Banner tampil selama dua detik setelah pengajuan berhasil', (tester) async {
    var percobaan = 0;
    final client = MockClient((request) async {
      if (request.url.path == '/api/slot') return _respons([_slot(1)]);
      if (request.method == 'GET') return _respons([]);
      expect(request.method, 'POST');
      expect(jsonDecode(request.body), {
        'slotId': 1,
        'mahasiswa': 'Mahasiswa Contoh',
        'nim': '0000000000',
        'topik': 'Revisi Bab 3',
        'tautanDokumen': null,
      });
      if (++percobaan == 1) {
        return http.Response(jsonEncode({'error': 'Server sedang sibuk'}), 500);
      }
      return _respons(_bimbingan(1, 'diajukan'), status: 201);
    });

    await tester.pumpWidget(BimbinganKuApp(client: client));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ruang 1'));
    await tester.pumpAndSettle();

    final kirim = find.text('Kirim Pengajuan');
    await tester.enterText(find.byType(TextFormField).first, '   ');
    await tester.ensureVisible(kirim);
    await tester.tap(kirim);
    await tester.pumpAndSettle();
    expect(find.text('Topik wajib diisi'), findsOneWidget);
    expect(percobaan, 0);

    await tester.enterText(find.byType(TextFormField).first, '  Revisi Bab 3  ');
    await tester.ensureVisible(kirim);
    await tester.tap(kirim);
    await tester.pumpAndSettle();
    expect(find.text('Topik wajib diisi'), findsNothing);
    expect(find.text('Server sedang sibuk'), findsOneWidget);
    expect(find.byType(BannerPengajuan), findsNothing);

    await tester.tap(kirim);
    await tester.pump();
    final banner = find.text('Pengajuan terkirim');
    for (var i = 0; i < 600 && banner.evaluate().isEmpty; i++) {
      await tester.pump(const Duration(milliseconds: 1));
    }
    expect(find.text('Beranda Mahasiswa'), findsOneWidget);
    expect(find.text('Diajukan'), findsOneWidget);
    expect(banner, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1999));
    expect(banner, findsOneWidget);
    await tester.pump(const Duration(milliseconds: 1));
    expect(banner, findsNothing);
  });

  for (final ukuran in [const Size(360, 760), const Size(800, 1200)]) {
    testWidgets(
      'Alur gabungan mahasiswa dan dosen berjalan lancar pada ukuran ${ukuran.width.toInt()}x${ukuran.height.toInt()}',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = ukuran;
        addTearDown(tester.view.resetDevicePixelRatio);
        addTearDown(tester.view.resetPhysicalSize);

        final client = MockClient((request) async {
          if (request.url.path == '/api/slot') {
            return _respons([_slot(1, dosen: 'Dr. Rina Amelia')]);
          }
          return _respons([_bimbingan(1, 'disetujui')]);
        });

        await tester.pumpWidget(BimbinganKuApp(client: client));
        await tester.pumpAndSettle();

        // 1. Alur Mahasiswa: Beranda -> Riwayat -> Profil
        expect(find.text('Beranda Mahasiswa'), findsOneWidget);
        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();
        expect(find.text('Riwayat Bimbingan'), findsOneWidget);
        expect(find.text('Revisi Bab 3'), findsOneWidget);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Profil Mahasiswa'), findsOneWidget);

        // 2. Ganti peran ke Dosen dan simpan
        await tester.tap(find.text('Dosen'));
        await tester.enterText(find.byKey(const Key('input-nama-pengguna')), 'Dr. Rina');
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tombol-simpan-profil')));
        await tester.pumpAndSettle();

        // 3. Alur Dosen: Beranda -> Slot Saya -> Riwayat -> Profil
        await tester.tap(find.text('Beranda'));
        await tester.pumpAndSettle();
        expect(find.text('Beranda Dosen'), findsOneWidget);
        expect(find.textContaining('Revisi Bab 3'), findsOneWidget);

        await tester.tap(
          find.descendant(of: find.byType(BottomNavigationBar), matching: find.text('Slot Saya')),
        );
        await tester.pumpAndSettle();
        expect(find.text('Slot Saya'), findsWidgets);
        expect(find.text('Ruang 1'), findsOneWidget);

        await tester.tap(find.text('Riwayat'));
        await tester.pumpAndSettle();
        expect(find.text('Riwayat Bimbingan Dosen'), findsOneWidget);
        expect(find.text('Bimbingan 1 • Mahasiswa Contoh'), findsOneWidget);
        expect(find.textContaining('Revisi Bab 3'), findsOneWidget);

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();
        expect(find.text('Profil Dosen'), findsOneWidget);
        expect(find.text('Peran aktif: Dosen Pembimbing'), findsOneWidget);

        // 4. Kembali ke Mahasiswa
        await tester.tap(find.text('Mahasiswa'));
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tombol-simpan-profil')));
        await tester.pumpAndSettle();

        expect(
          tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).items.length,
          4,
        );
      },
    );
  }
}

http.Response _respons(Object data, {int status = 200}) =>
    http.Response(jsonEncode({'data': data}), status);

Map<String, Object> _slot(int id, {String tanggal = '2099-12-14', String? dosen}) => {
  'id': id,
  'dosen': dosen ?? 'Dosen $id',
  'tanggal': tanggal,
  'jamMulai': '09.00',
  'jamSelesai': '10.00',
  'lokasi': 'Ruang $id',
  'terisi': false,
};

Map<String, Object> _bimbingan(
  int id,
  String status, {
  String tanggal = '2099-12-14',
  List<Map<String, Object>> tindakLanjut = const [],
}) => {
  'id': id,
  'slotId': id,
  'slot': _slot(id, tanggal: tanggal),
  'dosen': 'Dosen $id',
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Revisi Bab 3',
  'status': status,
  'tindakLanjut': tindakLanjut,
  'dibuat': '2024-11-20T09:00:00Z',
  'diubah': '2024-11-20T09:00:00Z',
};
