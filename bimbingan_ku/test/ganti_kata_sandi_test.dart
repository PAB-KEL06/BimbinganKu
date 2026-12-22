import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(int status, Object isi) =>
    http.Response(jsonEncode(isi), status, headers: {'content-type': 'application/json'});

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('SCRUM-40 ganti kata sandi: validasi, galat server, lalu berhasil', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 2000);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    final dikirim = <Object?>[];
    final client = MockClient((r) async {
      if (r.url.path == '/api/login') {
        return _json(200, {
          'data': {
            'token': 't',
            'kedaluwarsa': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
            'pengguna': {'username': '0000000000', 'nama': 'Mahasiswa', 'peran': 'mahasiswa'},
          },
        });
      }
      if (r.url.path == '/api/password') {
        final isi = jsonDecode(r.body) as Map<String, dynamic>;
        dikirim.add(isi);
        return isi['passwordLama'] == 'lama-benar'
            ? http.Response('', 204)
            : _json(400, {'error': 'Kata sandi lama salah'});
      }
      return _json(200, {'data': <Object>[]});
    });
    final sesi = SesiLogin(Uri.parse('http://server.uji'), client: client);
    await sesi.masuk('0000000000', 'lama-benar');
    await tester.pumpWidget(BimbinganKuApp(client: client, sesi: sesi));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();

    final lama = find.byKey(const Key('sandi-lama'));
    final baru = find.byKey(const Key('sandi-baru'));
    final ulang = find.byKey(const Key('sandi-ulang'));
    final tombol = find.text('Ganti Kata Sandi').last;
    Future<void> kirim(String a, String b, String c) async {
      await tester.enterText(lama, a);
      await tester.enterText(baru, b);
      await tester.enterText(ulang, c);
      await tester.ensureVisible(tombol);
      await tester.tap(tombol);
      await tester.pumpAndSettle();
    }

    await kirim('lama-benar', '1234567', '1234567');
    expect(find.text('Minimal 8 karakter.'), findsOneWidget);
    await kirim('lama-benar', 'sandi-baru', 'sandi-beda');
    expect(find.text('Tidak sama dengan kata sandi baru.'), findsOneWidget);
    expect(dikirim, isEmpty);

    await kirim('keliru', 'sandi-baru', 'sandi-baru');
    expect(find.text('Kata sandi lama salah'), findsOneWidget);
    expect(sesi.sudahMasuk, isTrue);

    await kirim('lama-benar', 'sandi-baru', 'sandi-baru');
    expect(dikirim.last, {'passwordLama': 'lama-benar', 'passwordBaru': 'sandi-baru'});
    expect(find.text('Kata sandi diganti.'), findsOneWidget);
    expect(find.text('Kata sandi lama salah'), findsNothing);
  });
}
