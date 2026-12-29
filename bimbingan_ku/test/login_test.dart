import 'dart:async';
import 'dart:collection';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _alamat = Uri.parse('http://server.uji');

http.Response _json(int status, Object isi) =>
    http.Response(jsonEncode(isi), status, headers: {'content-type': 'application/json'});

Object _login({String peran = 'mahasiswa', String? kedaluwarsa}) => {
  'data': {
    'token': 'token-uji',
    'kedaluwarsa': kedaluwarsa ?? DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
    'pengguna': {'username': '0000000000', 'nama': 'Mahasiswa Contoh', 'peran': peran},
  },
};

/// Isi penyimpanan aman tiruan yang selalu gagal, seperti Keystore yang rusak.
class _KeystoreRusak extends MapBase<String, String> {
  Never _gagal() => throw PlatformException(code: 'keystore');

  @override
  String? operator [](Object? key) => _gagal();
  @override
  void operator []=(String key, String value) => _gagal();
  @override
  String? remove(Object? key) => _gagal();
  @override
  void clear() => _gagal();
  @override
  Iterable<String> get keys => _gagal();
}

/// Token akun lama masih terbaca, tetapi tulis dan hapus gagal.
class _KeystoreHanyaBaca extends _KeystoreRusak {
  @override
  String? operator [](Object? key) => 'token-lama';
}

void main() {
  test('SCRUM-40 keluar langsung berlaku walau server tidak menjawab', () async {
    final sesi = SesiLogin(
      _alamat,
      client: MockClient(
        (r) => r.url.path == '/api/logout'
            ? Completer<http.Response>().future
            : Future.value(_json(200, _login())),
      ),
    );
    await sesi.masuk('0000000000', 'sandi');
    unawaited(sesi.keluar());
    await pumpEventQueue();
    expect(sesi.sudahMasuk, isFalse);
    expect(await const FlutterSecureStorage().read(key: 'sesi.token'), isNull);
  });

  test('SCRUM-40 401 untuk token lama tidak mengeluarkan sesi baru', () async {
    var token = 'lama';
    var ditolak = 0;
    final klien = MockClient((_) async {
      token = 'baru';
      return _json(401, {'error': 'Token tidak valid atau kedaluwarsa'});
    });
    await expectLater(
      ApiBimbingan(
        _alamat,
        client: klien,
        token: () => token,
        tidakSah: () => ditolak++,
      ).daftarBimbingan('Mahasiswa Contoh'),
      throwsA(isA<ApiException>()),
    );
    token = 'lama';
    await expectLater(
      SlotService(
        _alamat,
        client: klien,
        token: () => token,
        tidakSah: () => ditolak++,
      ).daftarSlot(),
      throwsA(isA<ApiException>()),
    );
    expect(ditolak, 0);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });
  _ujiTokenDitolak();

  test('SCRUM-40 login benar menyimpan token dan pengguna, lalu pulih setelah restart', () async {
    final sesi = SesiLogin(
      _alamat,
      client: MockClient((r) async {
        expect(r.url.path, '/api/login');
        expect(jsonDecode(r.body), {'username': '0000000000', 'password': 'sandi'});
        return _json(200, _login());
      }),
    );
    await sesi.masuk(' 0000000000 ', 'sandi');
    expect(sesi.sudahMasuk, isTrue);
    expect(sesi.token, 'token-uji');
    expect(sesi.nama, 'Mahasiswa Contoh');
    expect(await const FlutterSecureStorage().read(key: 'sesi.token'), 'token-uji');
    expect((await SharedPreferences.getInstance()).getString('sesi.token'), isNull);

    final pulih = SesiLogin(_alamat, client: MockClient((_) async => _json(500, {})));
    await pulih.muat();
    expect(pulih.token, 'token-uji');
  });

  test('SCRUM-40 login salah melempar ApiException 401 dan tidak menyimpan token', () async {
    final sesi = SesiLogin(
      _alamat,
      client: MockClient((_) async => _json(401, {'error': 'NIM/NIP atau kata sandi salah'})),
    );
    await expectLater(
      sesi.masuk('0000000000', 'salah'),
      throwsA(isA<ApiException>().having((e) => e.statusCode, 'statusCode', 401)),
    );
    expect(sesi.sudahMasuk, isFalse);
    expect(await const FlutterSecureStorage().read(key: 'sesi.token'), isNull);
  });

  test('SCRUM-40 sesi kedaluwarsa tidak dipulihkan; keluar menghapus token', () async {
    FlutterSecureStorage.setMockInitialValues({'sesi.token': 'lama'});
    SharedPreferences.setMockInitialValues({
      'sesi.kedaluwarsa': DateTime.now().subtract(const Duration(minutes: 1)).toIso8601String(),
    });
    final sesi = SesiLogin(_alamat, client: MockClient((_) async => _json(200, _login())));
    await sesi.muat();
    expect(sesi.sudahMasuk, isFalse);
    expect(await const FlutterSecureStorage().read(key: 'sesi.token'), isNull);

    await sesi.masuk('0000000000', 'sandi');
    await sesi.keluar();
    expect(sesi.sudahMasuk, isFalse);
    expect(await const FlutterSecureStorage().read(key: 'sesi.token'), isNull);
  });

  test('SCRUM-40 token akun lama tidak pernah dipulihkan dengan identitas akun baru', () async {
    FlutterSecureStorage.setMockInitialValues(_KeystoreHanyaBaca());
    final client = MockClient((_) async => _json(200, _login()));
    await SesiLogin(_alamat, client: client).masuk('0000000000', 'sandi');
    final pulih = SesiLogin(_alamat, client: client);
    await pulih.muat();
    expect(pulih.sudahMasuk, isFalse);
  });

  test('SCRUM-40 penyimpanan aman yang rusak tidak menghalangi buka, masuk, dan keluar', () async {
    FlutterSecureStorage.setMockInitialValues(_KeystoreRusak());
    final sesi = SesiLogin(_alamat, client: MockClient((_) async => _json(200, _login())));
    await sesi.muat();
    expect(sesi.sudahMasuk, isFalse);
    await sesi.masuk('0000000000', 'sandi');
    expect(sesi.sudahMasuk, isTrue);
    await sesi.keluar();
    expect(sesi.sudahMasuk, isFalse);
  });

  test(
    'SCRUM-40 keluar mencabut token di server, dan tetap keluar bila server tak terjangkau',
    () async {
      final dicabut = <String?>[];
      final sesi = SesiLogin(
        _alamat,
        client: MockClient((r) async {
          if (r.url.path == '/api/logout') {
            dicabut.add(r.headers['Authorization']);
            return http.Response('', 204);
          }
          return _json(200, _login());
        }),
      );
      await sesi.masuk('0000000000', 'sandi');
      await sesi.keluar();
      expect(dicabut, ['Bearer token-uji']);
      expect(sesi.sudahMasuk, isFalse);

      final mati = SesiLogin(
        _alamat,
        client: MockClient((r) async {
          if (r.url.path == '/api/logout') throw http.ClientException('putus');
          return _json(200, _login());
        }),
      );
      await mati.masuk('0000000000', 'sandi');
      await mati.keluar();
      expect(mati.sudahMasuk, isFalse);
      expect(await const FlutterSecureStorage().read(key: 'sesi.token'), isNull);
    },
  );

  testWidgets('SCRUM-40 layar login: validasi, galat server, lalu masuk membawa Bearer ke API', (
    tester,
  ) async {
    final header = <String?>[];
    final client = MockClient((r) async {
      if (r.url.path == '/api/login') {
        return jsonDecode(r.body)['password'] == 'benar'
            ? _json(200, _login())
            : _json(401, {'error': 'NIM/NIP atau kata sandi salah'});
      }
      header.add(r.headers['Authorization']);
      return _json(200, {'data': <Object>[]});
    });
    final sesi = SesiLogin(_alamat, client: client);
    await tester.pumpWidget(BimbinganKuApp(client: client, sesi: sesi));

    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('NIM atau NIP wajib diisi'), findsOneWidget);
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);

    await tester.enterText(find.byType(TextFormField).first, '0000000000');
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('NIM/NIP atau kata sandi salah'), findsOneWidget);
    expect(header, isEmpty);

    await tester.enterText(find.byType(TextFormField).last, '');
    await tester.tap(find.text('Masuk'));
    await tester.pump();
    expect(find.text('Kata sandi wajib diisi'), findsOneWidget);
    expect(find.text('NIM/NIP atau kata sandi salah'), findsNothing);

    await tester.enterText(find.byType(TextFormField).last, 'benar');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.text('Beranda Mahasiswa'), findsOneWidget);
    expect(header, isNotEmpty);
    expect(header.toSet(), {'Bearer token-uji'});
  });

  testWidgets('SCRUM-40 kolom kata sandi punya tombol mata untuk tampil dan sembunyi', (
    tester,
  ) async {
    final client = MockClient((_) async => _json(500, {}));
    await tester.pumpWidget(
      BimbinganKuApp(
        client: client,
        sesi: SesiLogin(_alamat, client: client),
      ),
    );
    bool tersembunyi() => tester.widget<EditableText>(find.byType(EditableText).last).obscureText;

    expect(tersembunyi(), isTrue);
    await tester.tap(find.byTooltip('Tampilkan kata sandi'));
    await tester.pump();
    expect(tersembunyi(), isFalse);

    await tester.tap(find.byTooltip('Sembunyikan kata sandi'));
    await tester.pump();
    expect(tersembunyi(), isTrue);
  });

  testWidgets('SCRUM-40 layar login: galat server memakai ikon, bukan warna saja', (tester) async {
    final client = MockClient((_) async => _json(401, {'error': 'NIM/NIP atau kata sandi salah'}));
    await tester.pumpWidget(
      BimbinganKuApp(
        client: client,
        sesi: SesiLogin(_alamat, client: client),
      ),
    );

    await tester.enterText(find.byType(TextFormField).first, '0000000000');
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await tester.pumpAndSettle();
    expect(find.byIcon(Icons.error_outline), findsOneWidget);
    expect(find.text('NIM/NIP atau kata sandi salah'), findsOneWidget);
  });

  testWidgets('SCRUM-40 layar login: label di atas isian dan muat di layar sempit berteks besar', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(320, 568);
    tester.view.devicePixelRatio = 1;
    tester.platformDispatcher.textScaleFactorTestValue = 1.5;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final client = MockClient((_) async => _json(500, {}));
    await tester.pumpWidget(
      BimbinganKuApp(
        client: client,
        sesi: SesiLogin(_alamat, client: client),
      ),
    );
    for (final (label, isian) in [
      ('NIM / NIP', find.byType(TextFormField).first),
      ('Kata sandi', find.byType(TextFormField).last),
    ]) {
      await tester.enterText(isian, '1');
      await tester.pump();
      expect(
        tester.getBottomLeft(find.text(label)).dy,
        lessThanOrEqualTo(tester.getTopLeft(isian).dy),
      );
    }
    await tester.ensureVisible(find.text('Masuk'));
    expect(tester.takeException(), isNull);
  });

  testWidgets('SCRUM-40 kolom login memberi petunjuk autofill username dan password', (
    tester,
  ) async {
    final client = MockClient((_) async => _json(500, {}));
    await tester.pumpWidget(
      BimbinganKuApp(
        client: client,
        sesi: SesiLogin(_alamat, client: client),
      ),
    );
    final isian = tester.widgetList<EditableText>(find.byType(EditableText)).toList();
    expect(isian.first.autofillHints, [AutofillHints.username]);
    expect(isian.last.autofillHints, [AutofillHints.password]);
  });
}

void _ujiTokenDitolak() {
  testWidgets('SCRUM-40 token ditolak server (401) mengembalikan pengguna ke layar login', (
    tester,
  ) async {
    var tokenMasihBerlaku = true;
    final client = MockClient((r) async {
      if (r.url.path == '/api/login') return _json(200, _login());
      return tokenMasihBerlaku
          ? _json(200, {'data': <Object>[]})
          : _json(401, {'error': 'Token tidak valid atau kedaluwarsa'});
    });
    final sesi = SesiLogin(_alamat, client: client);
    await sesi.masuk('0000000000', 'sandi');
    await tester.pumpWidget(BimbinganKuApp(client: client, sesi: sesi));
    await tester.pumpAndSettle();
    expect(find.text('Beranda Mahasiswa'), findsOneWidget);

    tokenMasihBerlaku = false;
    await tester.drag(find.byType(Scrollable).first, const Offset(0, 400));
    await tester.pumpAndSettle();
    expect(sesi.sudahMasuk, isFalse);
    expect(find.text('Masuk'), findsWidgets);
  });
}
