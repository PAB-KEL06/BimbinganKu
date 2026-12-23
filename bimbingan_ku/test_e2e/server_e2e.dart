// Harness E2E bersama: server Node.js sungguhan di port bebas dengan database sementara.
import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;

const sandi = 'bimbingan123';
const nim = '0000000000';
// Mahasiswa kedua: satu mahasiswa hanya boleh punya satu pengajuan aktif, jadi tes dua pengajuan butuh dua akun.
const nimDua = '0000000001';
const nipDosen = '198001012005011001';
const nipDosenB = '198101012006011002';

late Process _server;
late Directory _kerja;
late Uri alamat;

Future<Map<String, dynamic>> api(String metode, String jalur, {String? token, Object? isi}) async {
  final req = http.Request(metode, alamat.resolve(jalur));
  if (token != null) req.headers['Authorization'] = 'Bearer $token';
  if (isi != null) {
    req.headers['Content-Type'] = 'application/json';
    req.body = jsonEncode(isi);
  }
  final res = await http.Response.fromStream(await req.send());
  return res.body.isEmpty
      ? {'status': res.statusCode}
      : {...jsonDecode(res.body) as Map<String, dynamic>, 'status': res.statusCode};
}

Future<String> masuk(String username) async {
  final res = await api('POST', '/api/login', isi: {'username': username, 'password': sandi});
  return res['data']['token'] as String;
}

/// Menunggu respons jaringan nyata: waktu nyata lewat runAsync, lalu satu frame.
Future<void> tunggu(WidgetTester tester, Finder cari, {int detik = 15}) async {
  for (var i = 0; i < detik * 20 && cari.evaluate().isEmpty; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 50)));
    await tester.pump();
  }
  expect(cari, findsWidgets, reason: 'tidak muncul dalam $detik detik: $cari');
}

Future<void> mulaiServer() async {
  HttpOverrides.global = null;
  final proyek = Directory.current.parent.path;
  _kerja = Directory.systemTemp.createTempSync('bimbinganku_e2e_');
  Directory('${_kerja.path}/data').createSync();
  final seed =
      jsonDecode(File('$proyek/server/data/seed.json').readAsStringSync()) as Map<String, dynamic>;
  final pengguna = (seed['pengguna'] as List).cast<Map<String, dynamic>>();
  pengguna.add({
    ...pengguna.first,
    'id': pengguna.length + 1,
    'username': nimDua,
    'nama': 'Mahasiswa Dua',
  });
  // Tanpa pengajuan seed: slot seed kini jatuh besok, jadi pengajuannya masih aktif dan memblokir mahasiswa seed.
  seed['bimbingan'] = [];
  for (final slot in (seed['slot'] as List).cast<Map<String, dynamic>>()) {
    slot['terisi'] = 0;
  }
  File('${_kerja.path}/data/seed.json').writeAsStringSync(jsonEncode(seed));

  final soket = await ServerSocket.bind(InternetAddress.loopbackIPv4, 0);
  final port = soket.port;
  await soket.close();
  alamat = Uri.parse('http://127.0.0.1:$port');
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
      await http.get(alamat).timeout(const Duration(seconds: 1));
      break;
    } on Object {
      if (DateTime.now().isAfter(batas)) fail('server tidak berjalan di $alamat');
      await Future<void>.delayed(const Duration(milliseconds: 300));
    }
  }
}

Future<void> hentikanServer() async {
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
}
