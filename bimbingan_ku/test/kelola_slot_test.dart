import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/dosen/kartu_slot_dosen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

Map<String, Object> _slot(
  int id,
  String lokasi, {
  String jam = '10.00',
  String selesai = '11.00',
  bool terisi = false,
}) => {
  'id': id,
  'dosen': 'Dr. Rina Amelia',
  'tanggal': '2099-12-17',
  'jamMulai': jam,
  'jamSelesai': selesai,
  'lokasi': lokasi,
  'terisi': terisi,
};

Map<String, Object?> _bimbingan(int slotId, String status) => {
  'id': slotId,
  'slotId': slotId,
  'slot': {
    'tanggal': '2099-12-17',
    'jamMulai': '15.00',
    'jamSelesai': '16.00',
    'lokasi': 'Ruang Penuh',
  },
  'dosen': 'Dr. Rina Amelia',
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Bab 3',
  'tautanDokumen': null,
  'status': status,
  'alasanTolak': null,
  'catatan': null,
  'tindakLanjut': <Object>[],
  'dibuat': '2026-12-01T03:00:00.000Z',
  'diubah': '2026-12-01T03:00:00.000Z',
  'kesiapan': null,
};

class _Server {
  _Server({
    this.tolakSimpan,
    List<Map<String, Object>> tambahan = const [],
    this.bimbingan = const [],
    this.tundaBimbingan,
    this.tundaSimpan,
  }) {
    slot.addAll(tambahan);
  }

  final String? tolakSimpan;
  final List<Map<String, Object?>> bimbingan;
  final Future<void>? tundaBimbingan;
  final Future<void>? tundaSimpan;
  int muatBimbingan = 0;
  final slot = <Map<String, Object>>[
    _slot(1, 'Ruang A'),
    _slot(2, 'Ruang B', jam: '13.00', selesai: '14.00'),
  ];
  final permintaan = <http.Request>[];

  bool putus = false;

  MockClient get klien => MockClient((request) async {
    if (putus) throw http.ClientException('putus');
    if (request.url.path == '/api/slot' && request.method == 'GET') return _ok(slot);
    if (request.url.path.startsWith('/api/slot')) {
      permintaan.add(request);
      await tundaSimpan;
      if (tolakSimpan != null && request.method != 'DELETE') {
        return http.Response(jsonEncode({'error': tolakSimpan}), 409);
      }
      if (request.method == 'DELETE') {
        final id = int.parse(request.url.pathSegments.last);
        slot.removeWhere((item) => item['id'] == id);
        return http.Response('', 204);
      }
      final isi = jsonDecode(request.body) as Map<String, dynamic>;
      final id = request.method == 'PUT' ? int.parse(request.url.pathSegments.last) : 9;
      final baru = {...isi, 'id': id, 'terisi': false};
      slot
        ..removeWhere((item) => item['id'] == id)
        ..add(baru.cast<String, Object>());
      return http.Response(jsonEncode({'data': baru}), request.method == 'PUT' ? 200 : 201);
    }
    muatBimbingan++;
    await tundaBimbingan;
    return _ok(bimbingan);
  });
}

http.Response _ok(Object data) => http.Response(jsonEncode({'data': data}), 200);

Future<void> _bukaKelolaSlot(WidgetTester tester, _Server server) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1400);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(BimbinganKuApp(client: server.klien, peranAwal: PeranPengguna.dosen));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Slot Saya').last);
  await tester.pumpAndSettle();
}

Future<void> _pindahTab(WidgetTester tester, String nama) async {
  await tester.tap(find.text(nama).last);
  await tester.pumpAndSettle();
}

bool _tanggalKosong(WidgetTester tester) => tester
    .widget<InputDecorator>(
      find.descendant(of: find.byKey(const Key('tanggal')), matching: find.byType(InputDecorator)),
    )
    .isEmpty;

Future<void> _isiForm(WidgetTester tester) async {
  await tester.tap(find.byKey(const Key('tanggal')));
  await tester.pumpAndSettle();
  // Bulan depan, agar jam 09.00 tidak pernah sudah lewat.
  await tester.tap(find.byTooltip('Bulan berikutnya'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('15'));
  await tester.tap(find.text('OKE'));
  await tester.pumpAndSettle();
  await tester.enterText(find.byKey(const Key('jamMulai')), '09.00');
  await tester.enterText(find.byKey(const Key('jamSelesai')), '10.00');
  await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang Baru');
}

void main() {
  testWidgets('SCRUM-30 slot hari ini dengan jam mulai yang sudah lewat ditolak di form', (
    tester,
  ) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);
    await tester.tap(find.byKey(const Key('tanggal')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OKE'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('jamMulai')), '00.00');
    await tester.enterText(find.byKey(const Key('jamSelesai')), '23.59');
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang Baru');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();
    expect(find.text('Jam mulai sudah lewat.'), findsOneWidget);
    expect(server.permintaan, isEmpty);
  });

  testWidgets('SCRUM-30 lokasi slot yang sudah mulai tetap bisa diubah', (tester) async {
    final hariIni = DateTime.now().toIso8601String().substring(0, 10);
    final server = _Server()..slot.clear();
    server.slot.add({
      ..._slot(9, 'Ruang Lama', jam: '00.00', selesai: '23.59'),
      'tanggal': hariIni,
    });
    await _bukaKelolaSlot(tester, server);
    await tester.tap(find.widgetWithText(TextButton, 'Ubah'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang Pengganti');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();
    expect(find.text('Jam mulai sudah lewat.'), findsNothing);
    expect(server.permintaan.single.method, 'PUT');
  });

  test('SCRUM-30 slot yang sudah mulai berstatus Lewat karena server menolak pengajuannya', () {
    final slot = Slot.fromJson(_slot(1, 'Ruang A'));
    DateTime wib(String jam) => DateTime.parse('2099-12-17T$jam:00+07:00');
    expect(statusSlotDosen(slot, wib('09:59')), 'Tersedia');
    expect(statusSlotDosen(slot, wib('10:00')), 'Lewat');
    expect(statusSlotDosen(slot, wib('10:30')), 'Lewat');
  });

  testWidgets('SCRUM-30 buka slot: Simpan Slot mengirim POST dan slot muncul di Slot saya', (
    tester,
  ) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);

    await _isiForm(tester);
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();

    final post = server.permintaan.single;
    expect(post.method, 'POST');
    final isi = jsonDecode(post.body) as Map<String, dynamic>;
    expect(isi['dosen'], 'Dr. Rina Amelia');
    expect(isi['jamMulai'], '09.00');
    expect(isi['jamSelesai'], '10.00');
    expect(isi['lokasi'], 'Ruang Baru');
    expect(find.text('Ruang Baru'), findsOneWidget);
  });

  testWidgets('SCRUM-30 jam dengan titik dua diterima dan dikirim sebagai HH.mm', (tester) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);
    await _isiForm(tester);
    await tester.enterText(find.byKey(const Key('jamMulai')), '09:00');
    await tester.enterText(find.byKey(const Key('jamSelesai')), '10:30');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();
    final isi = jsonDecode(server.permintaan.single.body) as Map<String, dynamic>;
    expect([isi['jamMulai'], isi['jamSelesai']], ['09.00', '10.30']);
  });

  testWidgets('SCRUM-30 isian slot tetap ada setelah pindah tab', (tester) async {
    await _bukaKelolaSlot(tester, _Server());
    await tester.tap(find.byKey(const Key('tanggal')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('OKE'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('jamMulai')), '08.00');
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang draf');
    await _pindahTab(tester, 'Riwayat');
    // Papan ketik tidak boleh tetap terbuka untuk kolom yang tersembunyi.
    expect(tester.testTextInput.isVisible, isFalse);
    expect(find.text('Ruang draf'), findsNothing);
    await _pindahTab(tester, 'Slot Saya');
    expect(find.text('08.00'), findsOneWidget);
    expect(find.text('Ruang draf'), findsOneWidget);
    expect(_tanggalKosong(tester), isFalse);

    // Mode ubah juga dipertahankan supaya simpan tidak membuat slot baru.
    await tester.tap(find.text('Ubah').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang ubah');
    await _pindahTab(tester, 'Beranda');
    await _pindahTab(tester, 'Slot Saya');
    expect(find.text('Ruang ubah'), findsOneWidget);
    expect(find.text('Batal ubah'), findsOneWidget);
    await tester.tap(find.text('Batal ubah'));
    await tester.pumpAndSettle();
    await _pindahTab(tester, 'Beranda');
    await _pindahTab(tester, 'Slot Saya');
    expect(find.text('Ruang ubah'), findsNothing);
    expect(_tanggalKosong(tester), isTrue);
  });

  testWidgets('SCRUM-30 daftar slot dimuat ulang setiap kembali ke tab Slot Saya', (tester) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);
    await _pindahTab(tester, 'Riwayat');
    server.slot.add(_slot(5, 'Ruang susulan', jam: '16.00', selesai: '17.00'));
    await _pindahTab(tester, 'Slot Saya');
    expect(find.text('Ruang susulan'), findsOneWidget);
  });

  for (final (cara, muatUlang) in [
    (
      'kembali ke tab',
      (WidgetTester tester) async {
        await _pindahTab(tester, 'Riwayat');
        await _pindahTab(tester, 'Slot Saya');
      },
    ),
    (
      'tarik-segarkan',
      (WidgetTester tester) async {
        await tester.fling(find.text('Slot saya'), const Offset(0, 500), 1000);
        await tester.pumpAndSettle();
      },
    ),
  ]) {
    testWidgets('SCRUM-30 galat muat daftar tampil saat $cara setelah simpan gagal luring', (
      tester,
    ) async {
      final server = _Server();
      await _bukaKelolaSlot(tester, server);
      await tester.tap(find.text('Ubah').first);
      await tester.pumpAndSettle();
      server.putus = true;
      await tester.tap(find.text('Simpan Slot'));
      await tester.pumpAndSettle();
      expect(find.text('Coba lagi'), findsNothing);
      await muatUlang(tester);
      expect(find.text('Coba lagi'), findsOneWidget);
      expect(find.text('Batal ubah'), findsOneWidget);
    });
  }

  testWidgets('SCRUM-30 isian kosong setelah tersimpan walau dosen pindah tab saat menyimpan', (
    tester,
  ) async {
    final tunda = Completer<void>();
    final server = _Server(tundaSimpan: tunda.future);
    await _bukaKelolaSlot(tester, server);
    await tester.tap(find.text('Ubah').first);
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang baru');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pump();
    await tester.tap(find.text('Riwayat').last);
    await tester.pump();
    tunda.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Slot Saya').last);
    await tester.pumpAndSettle();
    expect(server.permintaan, hasLength(1));
    expect(find.text('Ruang baru'), findsOneWidget);
    expect(find.text('Batal ubah'), findsNothing);
    expect(_tanggalKosong(tester), isTrue);
  });

  testWidgets('SCRUM-30 08a: bentrok 409 tampil di form dan slot tidak tersimpan', (tester) async {
    final server = _Server(tolakSimpan: 'Waktu bentrok dengan slot lain milik dosen ini');
    await _bukaKelolaSlot(tester, server);

    await _isiForm(tester);
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();

    expect(find.text('Waktu bentrok dengan slot lain milik dosen ini'), findsOneWidget);
    expect(find.widgetWithText(Card, 'Ruang Baru'), findsNothing);
    expect(find.widgetWithText(TextField, 'Ruang Baru'), findsOneWidget);
    expect(find.text('Ruang A'), findsOneWidget);
  });

  testWidgets('SCRUM-30 08a: galat 409 tidak muncul lagi di daftar setelah Ubah ditekan', (
    tester,
  ) async {
    final server = _Server(tolakSimpan: 'Waktu bentrok dengan slot lain milik dosen ini');
    await _bukaKelolaSlot(tester, server);

    await _isiForm(tester);
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();
    await tester.tap(find.widgetWithText(TextButton, 'Ubah').first);
    await tester.pumpAndSettle();

    expect(find.text('Waktu bentrok dengan slot lain milik dosen ini'), findsNothing);
    expect(find.text('Coba lagi'), findsNothing);
  });

  testWidgets('SCRUM-30 slot terisi tidak dapat diubah atau dihapus dari daftar', (tester) async {
    final server = _Server(
      tambahan: [_slot(3, 'Ruang Penuh', jam: '15.00', selesai: '16.00', terisi: true)],
    );
    await _bukaKelolaSlot(tester, server);

    final ubah = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Ubah').last);
    final hapus = tester.widget<TextButton>(find.widgetWithText(TextButton, 'Hapus').last);
    expect(ubah.onPressed, isNull);
    expect(hapus.onPressed, isNull);
    expect(
      tester.widget<TextButton>(find.widgetWithText(TextButton, 'Ubah').first).onPressed,
      isNotNull,
    );
  });

  for (final (status, terisi, bisaDihapus) in [
    ('selesai', true, true),
    ('disetujui', true, false),
    ('diajukan', true, false),
    ('ditolak', false, true),
    ('dibatalkan', false, true),
  ]) {
    testWidgets('SCRUM-30 bimbingan $status: Ubah nonaktif, Hapus aktif = $bisaDihapus', (
      tester,
    ) async {
      final server = _Server(
        tambahan: [_slot(3, 'Ruang Penuh', jam: '15.00', selesai: '16.00', terisi: terisi)],
        bimbingan: [_bimbingan(3, status)],
      );
      await _bukaKelolaSlot(tester, server);

      final hapus = find.widgetWithText(TextButton, 'Hapus').last;
      final ubah = find.widgetWithText(TextButton, 'Ubah').last;
      expect(tester.widget<TextButton>(ubah).onPressed, isNull);
      expect(tester.widget<TextButton>(hapus).onPressed, bisaDihapus ? isNotNull : isNull);
      expect(
        find.text('Pernah diajukan. Hapus lalu buat slot baru untuk mengganti jadwal.'),
        bisaDihapus ? findsOneWidget : findsNothing,
      );
      if (!bisaDihapus) return;

      await tester.tap(hapus);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Hapus')));
      await tester.pumpAndSettle();
      expect(server.permintaan.single.method, 'DELETE');
      expect(server.permintaan.single.url.path, '/api/slot/3');
      expect(find.text('Ruang Penuh'), findsNothing);
    });
  }

  testWidgets('SCRUM-30 Ubah menunggu daftar permintaan selesai dimuat', (tester) async {
    final tunda = Completer<void>();
    final server = _Server(tundaBimbingan: tunda.future);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 1400);
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BimbinganKuApp(client: server.klien, peranAwal: PeranPengguna.dosen));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.tap(find.text('Slot Saya').last);
    await tester.pump(const Duration(milliseconds: 500));

    final ubah = find.widgetWithText(TextButton, 'Ubah').first;
    expect(tester.widget<TextButton>(ubah).onPressed, isNull);

    tunda.complete();
    await tester.pumpAndSettle();
    expect(tester.widget<TextButton>(ubah).onPressed, isNotNull);
  });

  testWidgets('SCRUM-30 tarik-segarkan memuat ulang permintaan bimbingan', (tester) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);
    final sebelum = server.muatBimbingan;
    await tester.fling(find.text('Slot saya'), const Offset(0, 500), 1000);
    await tester.pumpAndSettle();
    expect(server.muatBimbingan, greaterThan(sebelum));
  });

  testWidgets('SCRUM-30 alasan Ubah nonaktif muat di layar sempit dengan huruf besar', (
    tester,
  ) async {
    final server = _Server(
      tambahan: [_slot(3, 'Ruang Penuh', jam: '15.00', selesai: '16.00')],
      bimbingan: [_bimbingan(3, 'ditolak')],
    );
    await _bukaKelolaSlot(tester, server);
    tester.view.physicalSize = const Size(320, 2400);
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    await tester.pumpAndSettle();
    final alasan = find.textContaining('Pernah diajukan.');
    await tester.scrollUntilVisible(alasan, 300, scrollable: find.byType(Scrollable).first);
    expect(tester.takeException(), isNull);
    // Selebar kartu, bukan terjepit di samping tombol.
    expect(tester.getSize(alasan).width, greaterThan(200));
  });

  testWidgets('SCRUM-30 tanggal lampau ditolak saat menyimpan', (tester) async {
    final lampau = {..._slot(3, 'Ruang Lama', jam: '08.00'), 'tanggal': '2020-01-06'};
    final server = _Server(tambahan: [lampau]);
    await _bukaKelolaSlot(tester, server);

    await tester.tap(find.widgetWithText(TextButton, 'Ubah').first);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();

    expect(server.permintaan, isEmpty);
    expect(find.text('Tanggal tidak boleh sebelum hari ini.'), findsOneWidget);
  });

  testWidgets('SCRUM-30 form tidak mengirim jam tidak valid', (tester) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);

    await _isiForm(tester);
    await tester.enterText(find.byKey(const Key('jamSelesai')), '08.00');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();

    expect(server.permintaan, isEmpty);
    expect(find.text('Harus setelah jam mulai'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('jamMulai')), '9:00');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();
    expect(server.permintaan, isEmpty);
    expect(find.text('Format HH.mm'), findsOneWidget);
  });

  testWidgets('SCRUM-30 08b: Ubah mengisi form dengan data slot lalu PUT', (tester) async {
    final server = _Server();
    await _bukaKelolaSlot(tester, server);

    await tester.tap(find.widgetWithText(TextButton, 'Ubah').last);
    await tester.pumpAndSettle();
    expect(find.widgetWithText(TextField, 'Ruang B'), findsOneWidget);
    expect(find.widgetWithText(TextField, '13.00'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('jamMulai')), '13:15');
    await tester.enterText(find.byKey(const Key('lokasi')), 'Ruang C');
    await tester.tap(find.text('Simpan Slot'));
    await tester.pumpAndSettle();

    final put = server.permintaan.single;
    expect(put.method, 'PUT');
    expect((jsonDecode(put.body) as Map<String, dynamic>)['jamMulai'], '13.15');
    expect(put.url.path, '/api/slot/2');
    expect(find.text('Ruang C'), findsOneWidget);
    expect(find.text('Ruang B'), findsNothing);
  });

  testWidgets(
    'SCRUM-30 08c: Hapus meminta konfirmasi; batal tidak menghapus, konfirmasi menghapus',
    (tester) async {
      final server = _Server();
      await _bukaKelolaSlot(tester, server);

      await tester.tap(find.widgetWithText(TextButton, 'Hapus').first);
      await tester.pumpAndSettle();
      expect(find.byType(AlertDialog), findsOneWidget);
      await tester.tap(find.text('Batal'));
      await tester.pumpAndSettle();
      expect(server.permintaan, isEmpty);
      expect(find.text('Ruang A'), findsOneWidget);

      await tester.tap(find.widgetWithText(TextButton, 'Hapus').first);
      await tester.pumpAndSettle();
      await tester.tap(find.descendant(of: find.byType(AlertDialog), matching: find.text('Hapus')));
      await tester.pumpAndSettle();

      expect(server.permintaan.single.method, 'DELETE');
      expect(server.permintaan.single.url.path, '/api/slot/1');
      expect(find.text('Ruang A'), findsNothing);
      expect(find.text('Ruang B'), findsOneWidget);
    },
  );
}
