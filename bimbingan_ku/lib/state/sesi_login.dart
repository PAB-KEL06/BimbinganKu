import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Sesi login: token Bearer dari `POST /api/login` (docs/kontrak.md Bagian 4), disimpan lokal.
// shortcut: token disimpan di shared_preferences, pindahkan ke flutter_secure_storage (P14).
class SesiLogin extends ChangeNotifier {
  SesiLogin(this._alamat, {http.Client? client, this._prefs}) : _client = client ?? http.Client();

  final Uri _alamat;
  final http.Client _client;
  SharedPreferences? _prefs;

  String? _token;
  String _username = '';
  String _nama = '';
  PeranPengguna _peran = PeranPengguna.mahasiswa;

  String? get token => _token;
  bool get sudahMasuk => _token != null;
  String get username => _username;
  String get nama => _nama;
  PeranPengguna get peran => _peran;

  /// Memulihkan sesi tersimpan; sesi yang sudah kedaluwarsa diabaikan.
  Future<void> muat() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final token = prefs.getString('sesi.token');
    final habis = DateTime.tryParse(prefs.getString('sesi.kedaluwarsa') ?? '');
    if (token == null || habis == null || !habis.isAfter(DateTime.now())) return;
    _token = token;
    _username = prefs.getString('sesi.username') ?? '';
    _nama = prefs.getString('sesi.nama') ?? '';
    _peran = prefs.getString('sesi.peran') == 'dosen'
        ? PeranPengguna.dosen
        : PeranPengguna.mahasiswa;
    notifyListeners();
  }

  /// Melempar [ApiException] bila kredensial salah (401), kosong (400), atau server tidak terjangkau.
  Future<void> masuk(String username, String password) async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final Map<String, dynamic> data;
    try {
      final respons = await _client
          .post(
            _alamat.replace(path: '/api/login'),
            headers: {'Content-Type': 'application/json; charset=utf-8'},
            body: jsonEncode({'username': username.trim(), 'password': password}),
          )
          .timeout(const Duration(seconds: 10));
      final json = jsonDecode(utf8.decode(respons.bodyBytes));
      if (json is! Map<String, dynamic>) throw const FormatException();
      if (respons.statusCode != 200) {
        throw ApiException(
          json['error'] as String? ?? 'Login gagal. Coba lagi.',
          statusCode: respons.statusCode,
          detail: json['detail'] as Map<String, dynamic>?,
        );
      }
      data = json['data'] as Map<String, dynamic>;
    } on FormatException {
      throw const ApiException('Respons server tidak dapat dibaca.');
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server. Coba lagi.');
    }

    final pengguna = data['pengguna'] as Map<String, dynamic>;
    await prefs.setString('sesi.token', data['token'] as String);
    await prefs.setString('sesi.kedaluwarsa', data['kedaluwarsa'] as String);
    await prefs.setString('sesi.username', pengguna['username'] as String);
    await prefs.setString('sesi.nama', pengguna['nama'] as String);
    await prefs.setString('sesi.peran', pengguna['peran'] as String);
    _token = data['token'] as String;
    _username = pengguna['username'] as String;
    _nama = pengguna['nama'] as String;
    _peran = pengguna['peran'] == 'dosen' ? PeranPengguna.dosen : PeranPengguna.mahasiswa;
    notifyListeners();
  }

  /// Melempar [ApiException] bila sandi lama salah (400), terkunci (429), atau server tidak terjangkau.
  Future<void> gantiSandi(String lama, String baru) async {
    try {
      final respons = await _client
          .post(
            _alamat.replace(path: '/api/password'),
            headers: {
              'Content-Type': 'application/json; charset=utf-8',
              'Authorization': 'Bearer $_token',
            },
            body: jsonEncode({'passwordLama': lama, 'passwordBaru': baru}),
          )
          .timeout(const Duration(seconds: 10));
      if (respons.statusCode == 204) return;
      if (respons.statusCode == 401) await keluar();
      final json = jsonDecode(utf8.decode(respons.bodyBytes));
      if (json is! Map<String, dynamic>) throw const FormatException();
      throw ApiException(
        json['error'] as String? ?? 'Kata sandi gagal diganti. Coba lagi.',
        statusCode: respons.statusCode,
      );
    } on FormatException {
      throw const ApiException('Respons server tidak dapat dibaca.');
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server. Coba lagi.');
    }
  }

  Future<void> keluar() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final token = _token;
    if (token != null) {
      // Pencabutan di server dicoba sekali; gagal (offline atau token sudah ditolak) tidak boleh menahan keluar.
      try {
        await _client
            .post(_alamat.replace(path: '/api/logout'), headers: {'Authorization': 'Bearer $token'})
            .timeout(const Duration(seconds: 5));
      } on Exception {
        // Token tetap kedaluwarsa sendiri dalam 24 jam.
      }
    }
    for (final kunci in ['token', 'kedaluwarsa', 'username', 'nama', 'peran']) {
      await prefs.remove('sesi.$kunci');
    }
    _token = null;
    notifyListeners();
  }
}
