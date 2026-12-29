import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

http.Response _json(Object isi) =>
    http.Response(jsonEncode(isi), 200, headers: {'content-type': 'application/json'});

Future<void> _bukaProfil(
  WidgetTester tester, {
  required String username,
  required String nama,
  required String peran,
  required String peranLama,
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 2000);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  SharedPreferences.setMockInitialValues({Pengaturan.kunciPeran: peranLama});
  FlutterSecureStorage.setMockInitialValues({});
  final client = MockClient((r) async {
    if (r.url.path == '/api/login') {
      return _json({
        'data': {
          'token': 'token-uji',
          'kedaluwarsa': DateTime.now().add(const Duration(hours: 1)).toIso8601String(),
          'pengguna': {'username': username, 'nama': nama, 'peran': peran},
        },
      });
    }
    return _json({'data': <Object>[]});
  });
  final sesi = SesiLogin(Uri.parse('http://server.uji'), client: client);
  await sesi.masuk(username, 'sandi');
  final pengaturan = await Pengaturan.muat();
  await tester.pumpWidget(BimbinganKuApp(client: client, sesi: sesi, pengaturanAwal: pengaturan));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Profil'));
  await tester.pumpAndSettle();

  expect(find.text('Halo, $nama'), findsOneWidget);
  expect(find.text('Peran Aplikasi'), findsNothing);
  expect(find.byKey(const Key('input-nama-pengguna')), findsNothing);
  expect(find.byKey(const Key('tombol-simpan-profil')), findsNothing);
  expect(find.text('Notifikasi Perubahan Status'), findsOneWidget);
  expect(find.byKey(const Key('tombol-keluar')), findsOneWidget);
  // SCRUM-38: ganti kata sandi bukan bagian layar Profil (desain layar 06).
  expect(find.text('Ganti Kata Sandi'), findsNothing);
  expect(find.byKey(const Key('sandi-lama')), findsNothing);
}

void main() {
  testWidgets('SCRUM-38 login mahasiswa otomatis berperan mahasiswa walau HP menyimpan dosen', (
    tester,
  ) async {
    await _bukaProfil(
      tester,
      username: '0000000000',
      nama: 'Mahasiswa Contoh',
      peran: 'mahasiswa',
      peranLama: 'dosen',
    );
    expect(find.text('Profil Mahasiswa'), findsOneWidget);
    expect(find.text('NIM: 0000000000'), findsOneWidget);
    expect(find.text('Slot Saya'), findsNothing);
  });

  testWidgets('SCRUM-38 login dosen otomatis berperan dosen walau HP menyimpan mahasiswa', (
    tester,
  ) async {
    await _bukaProfil(
      tester,
      username: '198001012005011001',
      nama: 'Dosen Contoh A',
      peran: 'dosen',
      peranLama: 'mahasiswa',
    );
    expect(find.text('Profil Dosen'), findsOneWidget);
    expect(find.text('NIP: 198001012005011001'), findsOneWidget);
    expect(find.text('Slot Saya'), findsOneWidget);
  });
}
