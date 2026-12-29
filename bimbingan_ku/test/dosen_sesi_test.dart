import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';

final _alamat = Uri.parse('http://server.uji');

http.Response _json(Object isi) =>
    http.Response(jsonEncode(isi), 200, headers: {'content-type': 'application/json'});

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    FlutterSecureStorage.setMockInitialValues({});
  });

  testWidgets('SCRUM-40 dosen yang login memuat permintaan atas namanya, bukan nama bawaan', (
    tester,
  ) async {
    final dosenDiminta = <String>[];
    final client = MockClient((r) async {
      if (r.url.path == '/api/login') {
        return _json({
          'data': {
            'token': 'token-uji',
            'kedaluwarsa': DateTime.now().add(const Duration(hours: 24)).toIso8601String(),
            'pengguna': {
              'username': '198001012005011001',
              'nama': 'Dosen Contoh A',
              'peran': 'dosen',
            },
          },
        });
      }
      final dosen = r.url.queryParameters['dosen'];
      if (dosen != null) dosenDiminta.add(dosen);
      return _json({'data': <Object>[]});
    });
    final sesi = SesiLogin(_alamat, client: client);
    await sesi.masuk('198001012005011001', 'sandi');

    await tester.pumpWidget(BimbinganKuApp(client: client, sesi: sesi));
    await tester.pumpAndSettle();

    expect(dosenDiminta, isNotEmpty);
    expect(dosenDiminta.toSet(), {'Dosen Contoh A'});
  });
}
