// E2E alur mahasiswa dan dosen: aplikasi Flutter sungguhan lewat HTTP ke server Node.js sungguhan.
// Jalankan: flutter test test_e2e  (butuh `node` di PATH dan `npm install` di server/; port bebas, database sementara).
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _sandi = 'bimbingan123';
const _nim = '0000000000';
const _nipDosen = '198001012005011001';

late Process _server;
late Directory _kerja;
late Uri _alamat;

Future<Map<String, dynamic>> _api(String metode, String jalur, {String? token, Object? isi}) async {
  final req = http.Request(metode, _alamat.resolve(jalur));
  if (token != null) req.headers['Authorization'] = 'Bearer $token';
  if (isi != null) {
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode(isi);
  }
  final res = await http.Response.fromStream(await req.send());
  return jsonDecode(res.body) as Map<String, dynamic>;
}

Future<String> _masuk(String username) async {
  final res = await _api('POST', '/api/login', isi: {'username': username, 'password': _sandi});
  return res['data']['token'] as String;
}

Future<List<Map<String, dynamic>>> _bimbinganMahasiswa(WidgetTester tester, String token) async {
  final res = await tester.runAsync(
    () => _api('GET', '/api/bimbingan?mahasiswa=Mahasiswa+Contoh', token: token),
  );
  return (res!['data'] as List).cast<Map<String, dynamic>>();
}

/// Menunggu respons jaringan nyata: waktu nyata lewat runAsync, lalu satu frame.
Future<void> _tunggu(WidgetTester tester, Finder cari, {int detik = 15}) async {
  for (var i = 0; i < detik * 20 && cari.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  expect(cari, findsWidgets, reason: 'tidak muncul dalam $detik detik: $cari');
}

/// Dosen membuka slot lewat API, lalu mahasiswa mengajukannya; mengembalikan id bimbingan.
Future<int> _siapkanPengajuan(
  WidgetTester tester, {
  required String jam,
  required String topik,
}) async {
  final tokenDosen = (await tester.runAsync(() => _masuk(_nipDosen)))!;
  final tokenMhs = (await tester.runAsync(() => _masuk(_nim)))!;
  final slot = (await tester.runAsync(
    () => _api(
      'POST',
      '/api/slot',
      token: tokenDosen,
      isi: {
        'dosen': 'Dosen Contoh A',
        'tanggal': '2099-12-18',
        'jamMulai': '$jam.00',
        'jamSelesai': '${int.parse(jam) + 1}.00',
        'lokasi': 'Ruang E2E $jam',
      },
    ),
  ))!;
  final diajukan = (await tester.runAsync(
    () => _api(
      'POST',
      '/api/bimbingan',
      token: tokenMhs,
      isi: {
        'slotId': slot['data']['id'],
        'mahasiswa': 'Mahasiswa Contoh',
        'nim': _nim,
        'topik': topik,
        'tautanDokumen': null,
      },
    ),
  ))!;
  expect(diajukan['data'], isNotNull, reason: '$diajukan');
  return diajukan['data']['id'] as int;
}

Future<Map<String, dynamic>> _bimbinganById(WidgetTester tester, int id) async {
  final token = (await tester.runAsync(() => _masuk(_nim)))!;
  final res = await tester.runAsync(
    () => _api('GET', '/api/bimbingan?mahasiswa=Mahasiswa+Contoh', token: token),
  );
  return (res!['data'] as List).cast<Map<String, dynamic>>().firstWhere((b) => b['id'] == id);
}

/// Login sebagai dosen lalu membuka layar Permintaan Bimbingan dari Beranda Dosen.
Future<void> _masukSebagaiDosen(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final sesi = SesiLogin(_alamat);
  await tester.pumpWidget(BimbinganKuApp(alamatApi: _alamat, sesi: sesi));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, _nipDosen);
  await tester.enterText(find.byType(TextFormField).last, _sandi);
  await tester.tap(find.text('Masuk'));
  await _tunggu(tester, find.text('Beranda Dosen'));
  await _tunggu(tester, find.text('Lihat semua permintaan'));
  await tester.tap(find.text('Lihat semua permintaan'));
  await tester.pump();
}

Future<void> _akhiri(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 15));
}

void main() {
  setUpAll(() async {
    HttpOverrides.global = null;
    final proyek = Directory.current.parent.path;
    _kerja = Directory.systemTemp.createTempSync('bimbinganku_e2e_');
    Directory('${_kerja.path}/data').createSync();
    File('$proyek/server/data/seed.json').copySync('${_kerja.path}/data/seed.json');

    final soket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
    final port = soket.port;
    await soket.close();
    _alamat = Uri.parse('http://127.0.0.1:$port');
    // Tanpa cangkang agar PID yang dimatikan adalah proses node itu sendiri.
    _server = await Process.start(
      'node',
      ['--disable-warning=ExperimentalWarning', '$proyek/server/src/server.js'],
      workingDirectory: _kerja.path,
      environment: {'PORT': '$port'},
    );
    unawaited(_server.stdout.drain<void>());
    unawaited(_server.stderr.drain<void>());

    final batas = DateTime.now().add(const Duration(seconds: 60));
    while (true) {
      try {
        await http.get(_alamat).timeout(const Duration(seconds: 1));
        break;
      } on Object {
        if (DateTime.now().isAfter(batas)) fail('server tidak berjalan di $_alamat');
        await Future<void>.delayed(const Duration(milliseconds: 300));
      }
    }
  });

  tearDownAll(() async {
    if (Platform.isWindows) {
      // /T mematikan juga proses anak, jika ada.
      await Process.run('taskkill', ['/PID', '${_server.pid}', '/T', '/F']);
    } else {
      _server.kill();
    }
    await _server.exitCode.timeout(const Duration(seconds: 10), onTimeout: () => -1);
    try {
      _kerja.deleteSync(recursive: true);
    } on FileSystemException {
      // berkas database masih terkunci sebentar; folder sementara dibersihkan OS
    }
  });

  // ignore: invalid_use_of_visible_for_testing_member
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('E2E token wajib: tanpa token 401, login salah 401, login benar 200', () async {
    expect((await _api('GET', '/api/bimbingan'))['error'], isNotNull);
    final salah = await _api('POST', '/api/login', isi: {'username': _nim, 'password': 'salah'});
    expect(salah['error'], isNotNull);
    expect(await _masuk(_nim), isNotEmpty);
  });

  testWidgets('E2E mahasiswa: login, ajukan bimbingan, lihat di Beranda, batalkan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    // Dosen membuka slot lewat API (seed berisi slot lampau).
    final tokenDosen = (await tester.runAsync(() => _masuk(_nipDosen)))!;
    final slot = (await tester.runAsync(
      () => _api(
        'POST',
        '/api/slot',
        token: tokenDosen,
        isi: {
          'dosen': 'Dosen Contoh A',
          'tanggal': '2099-12-17',
          'jamMulai': '10.00',
          'jamSelesai': '11.00',
          'lokasi': 'Ruang E2E 01',
        },
      ),
    ))!;
    expect(slot['data'], isNotNull, reason: '$slot');

    final sesi = SesiLogin(_alamat);
    await tester.pumpWidget(BimbinganKuApp(alamatApi: _alamat, sesi: sesi));
    await tester.pumpAndSettle();

    // Login salah menampilkan galat dari server; layar tetap login.
    await tester.enterText(find.byType(TextFormField).first, _nim);
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await _tunggu(tester, find.text('Username atau password salah'));
    expect(sesi.sudahMasuk, isFalse);

    // Login benar: masuk ke Beranda mahasiswa.
    await tester.enterText(find.byType(TextFormField).last, _sandi);
    await tester.tap(find.text('Masuk'));
    await _tunggu(tester, find.text('Beranda Mahasiswa'));
    expect(sesi.sudahMasuk, isTrue);

    // Ajukan bimbingan pada slot yang dibuka dosen.
    await _tunggu(tester, find.text('Ajukan Bimbingan'));
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pump();
    await _tunggu(tester, find.text('Ruang E2E 01'));
    await tester.tap(find.text('Ruang E2E 01'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'Topik E2E');
    final kirim = find.text('Kirim Pengajuan');
    await tester.ensureVisible(kirim);
    await tester.tap(kirim);
    await _tunggu(tester, find.text('Pengajuan terkirim'));

    // Server mencatat pengajuan berstatus diajukan atas nama mahasiswa.
    final tokenMhs = (await tester.runAsync(() => _masuk(_nim)))!;
    final daftar = await _bimbinganMahasiswa(tester, tokenMhs);
    final dibuat = daftar.firstWhere((b) => b['topik'] == 'Topik E2E');
    expect(dibuat['status'], 'diajukan');
    expect(dibuat['nim'], _nim);

    // Beranda menampilkan jadwal; buka Detail lalu batalkan.
    await _tunggu(tester, find.text('Ruang E2E 01'));
    await tester.tap(find.text('Ruang E2E 01').first);
    await _tunggu(tester, find.text('Detail Bimbingan'));
    final batalkan = find.text('Batalkan Pengajuan');
    await _tunggu(tester, batalkan);
    await tester.ensureVisible(batalkan);
    await tester.tap(batalkan);
    await _tunggu(tester, find.text('Dibatalkan'));

    final akhir = await _bimbinganMahasiswa(tester, tokenMhs);
    expect(akhir.firstWhere((b) => b['topik'] == 'Topik E2E')['status'], 'dibatalkan');

    // Lepaskan pohon widget dan habiskan timer (banner, batas waktu HTTP) sebelum tes berakhir.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('E2E dosen: login, setujui permintaan, isi catatan dan selesaikan', (tester) async {
    final id = await _siapkanPengajuan(tester, jam: '10', topik: 'Topik Dosen Setuju');
    await _masukSebagaiDosen(tester);

    await _tunggu(tester, find.text('Topik Dosen Setuju'));
    await tester.tap(find.text('Topik Dosen Setuju'));
    await _tunggu(tester, find.text('Detail Permintaan'));
    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await _tunggu(tester, find.text('Isi Catatan Bimbingan'));
    expect((await _bimbinganById(tester, id))['status'], 'disetujui');

    await tester.tap(find.widgetWithText(FilledButton, 'Isi Catatan Bimbingan'));
    await _tunggu(tester, find.text('Input Catatan Bimbingan'));
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pump();
    expect(find.text('Catatan bimbingan wajib diisi.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Bab 3 sudah baik.');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Revisi diagram alur');
    final simpan = find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan');
    await tester.ensureVisible(simpan);
    await tester.tap(simpan);
    await _tunggu(tester, find.text('Catatan disimpan'));

    final akhir = await _bimbinganById(tester, id);
    expect(akhir['status'], 'selesai');
    expect(akhir['catatan'], 'Bab 3 sudah baik.');
    expect((akhir['tindakLanjut'] as List).single['teks'], 'Revisi diagram alur');
    await _akhiri(tester);
  });

  testWidgets('E2E dosen: tolak wajib alasan, lalu status ditolak tercatat di server', (
    tester,
  ) async {
    final id = await _siapkanPengajuan(tester, jam: '13', topik: 'Topik Dosen Tolak');
    await _masukSebagaiDosen(tester);

    await _tunggu(tester, find.text('Topik Dosen Tolak'));
    await tester.tap(find.text('Topik Dosen Tolak'));
    await _tunggu(tester, find.text('Detail Permintaan'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pump();
    expect(find.text('Alasan penolakan wajib diisi.'), findsOneWidget);
    expect((await _bimbinganById(tester, id))['status'], 'diajukan');

    await tester.enterText(find.byType(TextField), 'Lengkapi dokumen dulu.');
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await _tunggu(tester, find.text('Pengajuan ditolak'));

    final akhir = await _bimbinganById(tester, id);
    expect(akhir['status'], 'ditolak');
    expect(akhir['alasanTolak'], 'Lengkapi dokumen dulu.');
    await _akhiri(tester);
  });
}
