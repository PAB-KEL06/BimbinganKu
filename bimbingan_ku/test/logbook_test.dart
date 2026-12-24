import 'dart:convert';

import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/logbook.dart';
import 'package:bimbingan_ku/data/services/teks_pdf.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/riwayat/logbook.dart';
import 'package:bimbingan_ku/ui/riwayat/pratinjau_logbook.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Bimbingan _b(
  int id,
  StatusBimbingan status, {
  String tanggal = '2026-05-04',
  String jam = '10.00',
  String nim = '0000000000',
  String? catatan,
  List<TindakLanjut> tindakLanjut = const [],
}) => Bimbingan(
  id: id,
  slotId: id,
  slot: JadwalBimbingan(tanggal: tanggal, jamMulai: jam, jamSelesai: '11.00', lokasi: 'Ruang 1'),
  dosen: 'Dosen Contoh A',
  mahasiswa: 'Mahasiswa Contoh',
  nim: nim,
  topik: 'Bab $id',
  tautanDokumen: null,
  status: status,
  alasanTolak: null,
  catatan: catatan,
  tindakLanjut: tindakLanjut,
  dibuat: '2026-01-01T00:00:00Z',
  diubah: '2026-01-01T00:00:00Z',
  kesiapan: null,
);

String _tanpaSpasi(String s) => s.replaceAll(RegExp(r'\s'), '');

void main() {
  test('SCRUM-41 logbook hanya memuat sesi selesai milik NIM, urut dari yang terlama', () {
    final hasil = sesiLogbook([
      _b(1, StatusBimbingan.selesai, tanggal: '2026-05-20'),
      _b(2, StatusBimbingan.disetujui, tanggal: '2026-05-01'),
      _b(3, StatusBimbingan.selesai, tanggal: '2026-05-04', jam: '13.00'),
      _b(4, StatusBimbingan.selesai, tanggal: '2026-05-04', jam: '09.00'),
      _b(5, StatusBimbingan.selesai, nim: '1111111111'),
      _b(6, StatusBimbingan.dibatalkan),
      _b(7, StatusBimbingan.ditolak),
      _b(8, StatusBimbingan.diajukan),
    ], nim: '0000000000');
    expect([for (final b in hasil) b.id], [4, 3, 1]);
    expect(sesiLogbook([_b(2, StatusBimbingan.disetujui)], nim: '0000000000'), isEmpty);
  });

  test('SCRUM-41 teks sel dipotong per baris tanpa ada huruf yang hilang', () {
    double ukur(String s) => s.length.toDouble();
    final teks = '${'kata panjang ' * 200}\n${'x' * 90}\n\nakhir';
    final potongan = potongTeks(teks, lebar: 20, ukur: ukur, maksBaris: 25);
    expect(potongan.length, greaterThan(1));
    for (final p in potongan) {
      final baris = p.split('\n');
      expect(baris.length, lessThanOrEqualTo(25));
      expect(baris.every((b) => b.length <= 20), isTrue);
    }
    expect(_tanpaSpasi(potongan.join()), _tanpaSpasi(teks));
    expect(potongTeks('', lebar: 20, ukur: ukur), ['']);
  });

  test('SCRUM-41 karakter di luar fon PDF diganti, huruf Latin tetap', () {
    expect(teksPdf('10.00–11.00 • “ok” ‘ya’ … é 😀'), '10.00-11.00 - "ok" \'ya\' ... é ?');
  });

  test('SCRUM-41 banyak sesi dan catatan sangat panjang berlanjut ke halaman berikutnya', () async {
    final sesi = [
      for (var i = 1; i <= 40; i++)
        _b(
          i,
          StatusBimbingan.selesai,
          catatan: i == 1 ? '${'catatan panjang sekali ' * 800}${'y' * 500}' : 'Catatan $i',
          tindakLanjut: [
            for (var j = 0; j < (i == 2 ? 120 : 2); j++)
              TindakLanjut(teks: 'Butir $j', selesai: j.isEven),
          ],
        ),
    ];
    final dokumen = susunLogbook(
      nama: 'Mahasiswa Contoh',
      nim: '0000000000',
      sesi: sesi,
      dicetak: DateTime(2026, 12, 22),
    );
    await dokumen.save();
    expect(dokumen.document.pdfPageList.pages.length, greaterThan(3));
  });

  test('SCRUM-41 catatan huruf besar yang lebar tidak membuat pembuatan PDF macet', () async {
    final dokumen = susunLogbook(
      nama: 'Mahasiswa Contoh',
      nim: '0000000000',
      sesi: [_b(1, StatusBimbingan.selesai, catatan: '${'W' * 13} ' * 70)],
      dicetak: DateTime(2026, 12, 22),
    );
    await dokumen.save();
    expect(dokumen.document.pdfPageList.pages.length, lessThan(10));
  });

  test('SCRUM-41 logbook lebih dari 20 halaman tetap jadi PDF', () async {
    final dokumen = susunLogbook(
      nama: 'Mahasiswa Contoh',
      nim: '0000000000',
      sesi: [_b(1, StatusBimbingan.selesai, catatan: 'catatan panjang sekali ' * 4000)],
      dicetak: DateTime(2026, 12, 22),
    );
    await dokumen.save();
    expect(dokumen.document.pdfPageList.pages.length, greaterThan(21));
  });

  group('SCRUM-41 layar Logbook Bimbingan', () {
    Future<void> buka(WidgetTester tester, BimbinganStore store) async {
      tester.view.physicalSize = const Size(400, 1200);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      // Pratinjau PDF memanggil plugin printing; di tes cukup dijawab kosong.
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('net.nfet.printing'),
        (_) async => <String, Object>{},
      );
      await tester.pumpWidget(
        ChangeNotifierProvider.value(
          value: store,
          child: MaterialApp(key: UniqueKey(), home: const LayarLogbook()),
        ),
      );
      await tester.pumpAndSettle();
    }

    Finder ekspor() =>
        find.ancestor(of: find.text('Ekspor PDF'), matching: find.bySubtype<TextButton>());

    testWidgets('terisi otomatis setelah dosen menyelesaikan bimbingan', (tester) async {
      var status = StatusBimbingan.disetujui;
      var gagal = false;
      final client = MockClient((r) async {
        if (gagal) return http.Response('{"error":"Server sibuk"}', 500);
        final data = r.url.path == '/api/slot'
            ? const <Object>[] // Slotnya sudah dihapus dosen.
            : [
                {
                  ..._b(
                    1,
                    status,
                    catatan: status == StatusBimbingan.selesai ? 'Perbaiki sitasi' : null,
                    tindakLanjut: status == StatusBimbingan.selesai
                        ? const [TindakLanjut(teks: 'Tambah jurnal', selesai: false)]
                        : const [],
                  ).toJson(),
                  'kesiapan': null,
                },
              ];
        return http.Response(jsonEncode({'data': data}), 200);
      });
      final store = BimbinganStore(
        ApiBimbingan(Uri.parse('http://server.uji'), client: client),
        nim: '0000000000',
      );
      await store.muat();
      await buka(tester, store);
      expect(
        find.text('Logbook masih kosong. Entri terisi otomatis setelah bimbingan selesai.'),
        findsOneWidget,
      );
      expect(tester.widget<TextButton>(ekspor()).onPressed, isNull);

      status = StatusBimbingan.selesai;
      await tester.drag(find.byType(TampilanKosong), const Offset(0, 400));
      await tester.pumpAndSettle();
      expect(find.text('1. Bab 1'), findsOneWidget);

      await buka(tester, store);
      expect(find.text('1. Bab 1'), findsOneWidget);
      expect(find.text('Sudah 1 kali bimbingan'), findsOneWidget);
      expect(find.text('Dosen Contoh A • Ruang 1'), findsOneWidget);
      expect(find.text('Perbaiki sitasi'), findsOneWidget);
      expect(find.text('- Tambah jurnal (belum)'), findsOneWidget);
      expect(tester.widget<TextButton>(ekspor()).onPressed, isNotNull);

      gagal = true;
      await store.muat();
      await tester.pumpAndSettle();
      expect(find.text('Server sibuk'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('1. Bab 1'), findsOneWidget);
    });

    Future<void> bukaPratinjau(
      WidgetTester tester,
      Future<Object?> Function(MethodCall) plugin,
    ) async {
      await buka(tester, BimbinganStore.contoh()..muatDataContoh());
      tester.binding.defaultBinaryMessenger.setMockMethodCallHandler(
        const MethodChannel('net.nfet.printing'),
        (panggilan) async =>
            panggilan.method == 'sharePdf' ? plugin(panggilan) : <String, Object>{},
      );
      await tester.tap(ekspor());
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      expect(find.text('Pratinjau Logbook'), findsOneWidget);
      expect(find.text('Cetak'), findsOneWidget);
    }

    testWidgets('pratinjau: Bagikan mengirim berkas bernama NIM, lalu bisa kembali', (
      tester,
    ) async {
      final dibagikan = <Object?>[];
      await bukaPratinjau(tester, (panggilan) async {
        dibagikan.add((panggilan.arguments as Map)['name']);
        return 1;
      });
      await tester.tap(find.text('Bagikan'));
      await tester.pump();
      expect(dibagikan, ['logbook-bimbingan-4522210001.pdf']);

      await tester.tap(find.text('‹ Kembali'));
      await tester.pumpAndSettle();
      expect(find.byType(LayarPratinjauLogbook), findsNothing);
    });

    testWidgets('pratinjau: gagal membagikan menampilkan pesan', (tester) async {
      await bukaPratinjau(tester, (_) async => throw PlatformException(code: 'gagal'));
      await tester.tap(find.text('Bagikan'));
      await tester.pump();
      await tester.pump();
      expect(find.text('Logbook gagal dicetak atau dibagikan. Coba lagi.'), findsOneWidget);
    });
  });
}
