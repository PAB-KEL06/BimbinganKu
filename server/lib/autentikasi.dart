import 'dart:convert';
import 'dart:math';

import 'package:bimbingan_ku_api/permintaan.dart';
import 'package:bimbingan_ku_api/respons.dart';
import 'package:crypto/crypto.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

const _iterasi = 100000;
const _masaSesi = Duration(hours: 24);
final _acak = Random.secure();

// Dicocokkan saat username tidak ada, agar waktu respons tidak membocorkan username yang terdaftar.
final _hashPengganti = buatHash('pengganti');

/// Hash password berformat `pbkdf2-sha256$iterasi$salt$hash` (salt dan hash dalam base64).
String buatHash(String password, {int iterasi = _iterasi}) {
  final salt = _byteAcak(16);
  final hash = pbkdf2(utf8.encode(password), salt, iterasi);
  return 'pbkdf2-sha256\$$iterasi\$${base64.encode(salt)}\$${base64.encode(hash)}';
}

bool cocokHash(String password, String tersimpan) {
  final bagian = tersimpan.split('\$');
  if (bagian.length != 4 || bagian[0] != 'pbkdf2-sha256') return false;
  final iterasi = int.tryParse(bagian[1]);
  if (iterasi == null || iterasi < 1) return false;
  try {
    final hasil = pbkdf2(utf8.encode(password), base64.decode(bagian[2]), iterasi);
    return _samaWaktuTetap(hasil, base64.decode(bagian[3]));
  } on FormatException {
    return false;
  }
}

/// PBKDF2-HMAC-SHA256 dengan panjang kunci 32 byte (satu blok, RFC 8018).
List<int> pbkdf2(List<int> password, List<int> salt, int iterasi) {
  final hmac = Hmac(sha256, password);
  var u = hmac.convert([...salt, 0, 0, 0, 1]).bytes;
  final hasil = List.of(u);
  for (var i = 1; i < iterasi; i++) {
    u = hmac.convert(u).bytes;
    for (var j = 0; j < hasil.length; j++) {
      hasil[j] ^= u[j];
    }
  }
  return hasil;
}

/// Membuat sesi baru untuk [penggunaId]. Database hanya menyimpan hash token.
({String token, String kedaluwarsa}) buatSesi(Database db, int penggunaId) {
  final token = base64Url.encode(_byteAcak(32)).replaceAll('=', '');
  final kedaluwarsa = _sekarang(tambah: _masaSesi);
  db.execute('DELETE FROM sesi WHERE kedaluwarsa <= ?', [_sekarang()]);
  db.execute('INSERT INTO sesi (token, penggunaId, kedaluwarsa) VALUES (?, ?, ?)', [
    _hashToken(token),
    penggunaId,
    kedaluwarsa,
  ]);
  return (token: token, kedaluwarsa: kedaluwarsa);
}

void pasangRuteLogin(Router app, Database db) {
  app.post('/api/login', (Request req) async {
    final isi = await bacaObjek(req);
    final username = isi?['username'];
    final password = isi?['password'];
    if (username is! String || username.trim().isEmpty || password is! String || password.isEmpty) {
      return gagal(400, 'Username dan password wajib diisi');
    }
    final baris = db.select('SELECT * FROM pengguna WHERE username = ?', [username.trim()]);
    final pengguna = baris.isEmpty ? null : baris.first;
    final cocok = cocokHash(password, pengguna?['hashPassword'] as String? ?? _hashPengganti);
    if (pengguna == null || !cocok) return gagal(401, 'Username atau password salah');

    final sesi = buatSesi(db, pengguna['id'] as int);
    return sukses({
      'token': sesi.token,
      'kedaluwarsa': sesi.kedaluwarsa,
      'pengguna': {
        'username': pengguna['username'],
        'nama': pengguna['nama'],
        'peran': pengguna['peran'],
      },
    });
  });
}

/// Menolak dengan 401 setiap permintaan ke `/api/...` (kecuali `/api/login`) tanpa token sesi yang berlaku.
Middleware wajibToken(Database db) =>
    (Handler dalam) => (Request req) {
      final segmen = req.url.pathSegments;
      final terbuka =
          segmen.isEmpty || segmen.first != 'api' || (segmen.length == 2 && segmen[1] == 'login');
      if (terbuka) return dalam(req);

      final cocok = _bearer.firstMatch(req.headers['authorization'] ?? '');
      final token = cocok?.group(1) ?? '';
      final berlaku =
          token.isNotEmpty &&
          db.select('SELECT 1 FROM sesi WHERE token = ? AND kedaluwarsa > ?', [
            _hashToken(token),
            _sekarang(),
          ]).isNotEmpty;
      return berlaku ? dalam(req) : gagal(401, 'Token tidak valid atau kedaluwarsa');
    };

final _bearer = RegExp(r'^Bearer\s+(\S+)\s*$', caseSensitive: false);

/// Waktu UTC ISO-8601; formatnya seragam agar perbandingan teks di SQLite tetap benar.
String _sekarang({Duration tambah = Duration.zero}) =>
    DateTime.now().toUtc().add(tambah).toIso8601String();

String _hashToken(String token) => sha256.convert(utf8.encode(token)).toString();

List<int> _byteAcak(int panjang) => [for (var i = 0; i < panjang; i++) _acak.nextInt(256)];

bool _samaWaktuTetap(List<int> a, List<int> b) {
  if (a.length != b.length) return false;
  var beda = 0;
  for (var i = 0; i < a.length; i++) {
    beda |= a[i] ^ b[i];
  }
  return beda == 0;
}
