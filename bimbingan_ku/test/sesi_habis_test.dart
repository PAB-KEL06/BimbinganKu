import 'dart:convert';
import 'dart:io';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/ui/dosen/input_catatan_bimbingan.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _alamat = Uri.parse('https://server.uji');
const _pesanHabis = 'Sesi berakhir. Masuk lagi untuk melanjutkan.';

http.Response _json(int status, Object isi) =>
    http.Response(jsonEncode(isi), status, headers: {'content-type': 'application/json'});

/// Server tiruan: tiap login memberi token baru dan [berlaku] menentukan apakah token diterima.
class _Server {
  bool berlaku = true;
  int _login = 0;

  late final client = MockClient((r) async {
    if (r.url.path == '/api/login') {
      berlaku = true;
      final username = jsonDecode(r.body)['username'] as String;
      return _json(200, {
        'data': {
          'token': 'token-${++_login}',
          'kedaluwarsa': DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
          'pengguna': {'username': username, 'nama': 'Dr. Rina Amelia', 'peran': 'dosen'},
        },
      });
    }
    if (!berlaku) return _json(401, {'error': 'Token tidak valid atau kedaluwarsa'});
    if (r.url.path == '/api/slot') return _json(200, {'data': <Object>[]});
    final disetujui = buatBimbinganContoh().firstWhere((b) => b.id == 104).toJson();
    return _json(200, {
      'data': [disetujui],
    });
  });
}

Future<void> _masuk(WidgetTester tester, String username) async {
  await tester.enterText(find.byType(TextFormField).first, username);
  await tester.enterText(find.byType(TextFormField).last, 'sandi');
  await tester.tap(find.text('Masuk'));
  await tester.pumpAndSettle();
}

Future<void> _bukaCatatan(WidgetTester tester) async {
  final kartu = find.textContaining(' • Aulia Rahman');
  await tester.ensureVisible(kartu);
  await tester.tap(kartu);
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Isi Catatan Bimbingan'));
  await tester.tap(find.text('Isi Catatan Bimbingan'));
  await tester.pumpAndSettle();
}

String _isi(WidgetTester tester, Key kunci) =>
    tester.widget<TextField>(find.byKey(kunci)).controller!.text;

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  Future<_Server> mulai(WidgetTester tester) async {
    tester.view.physicalSize = const Size(400, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final server = _Server();
    final sesi = SesiLogin(_alamat, client: server.client);
    await tester.pumpWidget(BimbinganKuApp(client: server.client, sesi: sesi));
    return server;
  }

  Future<void> tulisLaluHabis(WidgetTester tester, _Server server) async {
    await _bukaCatatan(tester);
    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Bab 2 perlu sumber baru');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Cari lima jurnal');
    server.berlaku = false;
    await tester.ensureVisible(find.text('Simpan Catatan & Selesaikan'));
    await tester.tap(find.text('Simpan Catatan & Selesaikan'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarInputCatatanBimbingan), findsNothing);
  }

  testWidgets('SCRUM-40 sesi habis dijelaskan di login dan catatan dosen dipulihkan', (
    tester,
  ) async {
    final server = await mulai(tester);
    expect(find.text(_pesanHabis), findsNothing);
    await _masuk(tester, '1980');
    await tulisLaluHabis(tester, server);
    expect(find.text(_pesanHabis), findsOneWidget);

    await _masuk(tester, '1980');
    await _bukaCatatan(tester);
    expect(_isi(tester, const Key('isian-catatan')), 'Bab 2 perlu sumber baru');
    expect(_isi(tester, const Key('tindak-lanjut-0')), 'Cari lima jurnal');

    // Draf yang sengaja dibuang tidak muncul lagi.
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    await tester.tap(find.text('Buang'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Isi Catatan Bimbingan'));
    await tester.pumpAndSettle();
    expect(_isi(tester, const Key('isian-catatan')), isEmpty);
  });

  testWidgets('SCRUM-40 draf catatan tidak terbuka untuk akun lain', (tester) async {
    final server = await mulai(tester);
    await _masuk(tester, '1980');
    await tulisLaluHabis(tester, server);
    await _masuk(tester, '1981');
    await _bukaCatatan(tester);
    expect(_isi(tester, const Key('isian-catatan')), isEmpty);
  });

  testWidgets('SCRUM-40 token yang kedaluwarsa saat aplikasi tertutup juga dijelaskan', (
    tester,
  ) async {
    FlutterSecureStorage.setMockInitialValues({'sesi.token': 'lama'});
    SharedPreferences.setMockInitialValues({
      'sesi.kedaluwarsa': DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String(),
    });
    final sesi = SesiLogin(_alamat, client: _Server().client);
    await sesi.muat();
    await tester.pumpWidget(BimbinganKuApp(client: _Server().client, sesi: sesi));
    expect(find.text(_pesanHabis), findsOneWidget);
  });

  testWidgets('SCRUM-40 keluar sendiri tidak menampilkan pesan sesi berakhir', (tester) async {
    await mulai(tester);
    await _masuk(tester, '1980');
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Keluar'));
    await tester.pumpAndSettle();
    expect(find.text('Masuk'), findsOneWidget);
    expect(find.text(_pesanHabis), findsNothing);
  });

  test('SCRUM-40 build rilis selalu memakai HTTPS, build lain memakai alamat apa adanya', () {
    final http = Uri.parse('http://server.uji:8080');
    expect(amankanAlamat(http, rilis: true), Uri.parse('https://server.uji:8080'));
    expect(amankanAlamat(_alamat, rilis: true), _alamat);
    expect(amankanAlamat(http, rilis: false), http);
  });

  test('SCRUM-40 galat TLS menjadi pesan koneksi di login, bimbingan, dan slot', () async {
    final client = MockClient((_) async => throw const HandshakeException('sertifikat ditolak'));
    final galatKoneksi = throwsA(
      isA<ApiException>().having(
        (e) => e.pesan,
        'pesan',
        'Tidak dapat terhubung ke server. Coba lagi.',
      ),
    );
    await expectLater(SesiLogin(_alamat, client: client).masuk('1', 'x'), galatKoneksi);
    await expectLater(ApiBimbingan(_alamat, client: client).daftarBimbingan('A'), galatKoneksi);
    await expectLater(SlotService(_alamat, client: client).daftarSlot(), galatKoneksi);
  });
}
