import 'dart:convert';

import 'package:bimbingan_ku_api/autentikasi.dart';
import 'package:bimbingan_ku_api/penyimpanan.dart';
import 'package:sqlite3/sqlite3.dart';
import 'package:test/test.dart';

import 'bantuan.dart';

const sandiDemo = 'bimbingan123';

void main() {
  late Database db;
  setUp(() => db = bukaPenyimpanan(':memory:', seed: 'data/seed.json'));
  tearDown(() => db.close());

  Future<(int, dynamic)> masuk(Object? isi) => kirimKe(db, 'POST', '/api/login', isi, const {});

  Future<int> statusDengan(Map<String, String> header, [String jalur = '/api/slot']) async {
    final (status, _) = await kirimKe(db, 'GET', jalur, null, header);
    return status;
  }

  test('SCRUM-40 kredensial benar mengembalikan token dan data pengguna', () async {
    final (status, isi) = await masuk({'username': '0000000000', 'password': sandiDemo});
    expect(status, 200);
    final data = isi['data'] as Map<String, dynamic>;
    expect(data['token'], isA<String>());
    expect((data['token'] as String).length, greaterThanOrEqualTo(40));
    expect(DateTime.parse(data['kedaluwarsa'] as String).isAfter(DateTime.now()), isTrue);
    expect(data['pengguna'], {
      'username': '0000000000',
      'nama': 'Mahasiswa Contoh',
      'peran': 'mahasiswa',
    });
  });

  test('SCRUM-40 token hasil login diterima di /api/slot dan /api/bimbingan', () async {
    final (_, isi) = await masuk({'username': '198001012005011001', 'password': sandiDemo});
    final header = {'authorization': 'Bearer ${isi['data']['token']}'};
    expect(await statusDengan(header), 200);
    expect(await statusDengan(header, '/api/bimbingan'), 200);
    expect(await statusDengan({'authorization': 'bearer ${isi['data']['token']}'}), 200);
  });

  test('SCRUM-40 password salah atau username tak dikenal ditolak 401 dengan pesan sama', () async {
    final (s1, salah) = await masuk({'username': '0000000000', 'password': 'keliru'});
    final (s2, takAda) = await masuk({'username': 'tidak-ada', 'password': sandiDemo});
    expect([s1, s2], [401, 401]);
    expect(salah['error'], 'Username atau password salah');
    expect(takAda, salah);
  });

  test('SCRUM-40 isi login tidak lengkap ditolak 400', () async {
    for (final isi in <Object?>[
      'bukan json',
      [],
      {'username': '0000000000'},
      {'username': ' ', 'password': 'x'},
      {'username': 1, 'password': 2},
    ]) {
      final (status, _) = await masuk(isi);
      expect(status, 400, reason: jsonEncode(isi is String ? null : isi));
    }
  });

  test('SCRUM-40 /api/slot dan /api/bimbingan tanpa token valid ditolak 401', () async {
    for (final jalur in ['/api/slot', '/api/bimbingan', '/api/slot/1']) {
      expect(await statusDengan(const {}, jalur), 401, reason: jalur);
      expect(await statusDengan({'authorization': 'Bearer palsu'}, jalur), 401, reason: jalur);
    }
    final (status, isi) = await kirimKe(db, 'POST', '/api/bimbingan', {'slotId': 2}, const {});
    expect(status, 401);
    expect(isi['error'], 'Token tidak valid atau kedaluwarsa');
  });

  test('SCRUM-40 token kedaluwarsa ditolak 401', () async {
    final token = buatSesi(db, 1).token;
    db.execute('UPDATE sesi SET kedaluwarsa = ?', ['2000-01-01T00:00:00.000Z']);
    expect(await statusDengan({'authorization': 'Bearer $token'}), 401);
  });

  test('SCRUM-40 login menghapus sesi yang sudah kedaluwarsa', () async {
    buatSesi(db, 1);
    db.execute('UPDATE sesi SET kedaluwarsa = ?', ['2000-01-01T00:00:00.000Z']);
    await masuk({'username': '0000000000', 'password': sandiDemo});
    expect(
      db.select('SELECT kedaluwarsa FROM sesi').map((b) => b['kedaluwarsa']),
      isNot(contains('2000-01-01T00:00:00.000Z')),
    );
    expect(db.select('SELECT 1 FROM sesi'), hasLength(1));
  });

  test('SCRUM-40 rute di luar /api tetap terbuka', () async {
    expect(await statusDengan(const {}, '/'), 200);
  });

  test('SCRUM-40 password disimpan sebagai hash, bukan teks polos', () {
    final hash = db
        .select('SELECT hashPassword FROM pengguna')
        .map((b) => b['hashPassword'] as String);
    expect(hash, isNotEmpty);
    for (final h in hash) {
      expect(h, startsWith('pbkdf2-sha256\$'));
      expect(h, isNot(contains(sandiDemo)));
      expect(cocokHash(sandiDemo, h), isTrue);
    }
  });

  test('SCRUM-40 buatHash memakai salt acak dan cocokHash menolak sandi lain', () {
    final a = buatHash('rahasia');
    expect(a, isNot(buatHash('rahasia')));
    expect(cocokHash('rahasia', a), isTrue);
    expect(cocokHash('Rahasia', a), isFalse);
    expect(cocokHash('rahasia', 'rusak'), isFalse);
  });

  test('SCRUM-40 PBKDF2-HMAC-SHA256 sesuai vektor uji RFC 7914', () {
    final hasil = pbkdf2(utf8.encode('passwd'), utf8.encode('salt'), 1);
    expect(
      hasil.map((b) => b.toRadixString(16).padLeft(2, '0')).join(),
      '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc',
    );
  });
}
