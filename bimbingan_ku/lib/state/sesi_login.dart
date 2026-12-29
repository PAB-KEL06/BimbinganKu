import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';

/// Sesi login: token Bearer dari `POST /api/login` (docs/kontrak.md Bagian 4).
/// Token disimpan terenkripsi di flutter_secure_storage; data sesi lain di shared_preferences.
class SesiLogin extends ChangeNotifier {
  SesiLogin(this._alamat, {http.Client? client, this._prefs}) : _client = client ?? http.Client();

  final Uri _alamat;
  final http.Client _client;
  SharedPreferences? _prefs;
  static const _brankas = FlutterSecureStorage();
  static const _kunciToken = 'sesi.token';

  String? _token;
  String _username = '';
  String _nama = '';
  PeranPengguna _peran = PeranPengguna.mahasiswa;
  static const _pesanHabis = 'Sesi berakhir. Masuk lagi untuk melanjutkan.';
  String? _pesanKeluar;

  /// Isian catatan yang terputus karena sesi habis, per akun dan id bimbingan.
  // shortcut: hanya di memori, simpan ke perangkat bila harus bertahan saat aplikasi ditutup.
  final _draf = <(String, int), List<String>>{};

  String? get token => _token;
  bool get sudahMasuk => _token != null;
  String get username => _username;
  String get nama => _nama;
  PeranPengguna get peran => _peran;

  /// Alasan kembali ke layar login; null bila pengguna keluar sendiri.
  String? get pesanKeluar => _pesanKeluar;

  void simpanDraf(int idBimbingan, List<String> isi) => _draf[(_username, idBimbingan)] = isi;

  /// Mengambil sekaligus menghapus draf milik akun yang sedang masuk.
  List<String>? ambilDraf(int idBimbingan) => _draf.remove((_username, idBimbingan));

  /// Keystore yang rusak hanya membuat sesi tidak tersimpan, bukan menggagalkan buka, masuk, atau keluar.
  Future<T?> _aman<T>(Future<T> Function() aksi) async {
    try {
      return await aksi();
    } on PlatformException catch (e) {
      debugPrint('Penyimpanan aman gagal: ${e.code}');
      return null;
    }
  }

  Future<void> _hapusTersimpan(SharedPreferences prefs) async {
    await _aman(() => _brankas.delete(key: _kunciToken));
    for (final kunci in ['kedaluwarsa', 'username', 'nama', 'peran']) {
      await prefs.remove('sesi.$kunci');
    }
  }

  /// Memulihkan sesi tersimpan; sesi yang sudah kedaluwarsa diabaikan.
  Future<void> muat() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final token = await _aman(() => _brankas.read(key: _kunciToken));
    final habis = DateTime.tryParse(prefs.getString('sesi.kedaluwarsa') ?? '');
    if (token == null) return;
    if (habis == null || !habis.isAfter(DateTime.now())) {
      _pesanKeluar = _pesanHabis;
      await _hapusTersimpan(prefs);
      return;
    }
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
    } on IOException {
      // Galat TLS (HandshakeException) tidak dibungkus ClientException oleh package:http.
      throw const ApiException('Tidak dapat terhubung ke server. Coba lagi.');
    }

    final pengguna = data['pengguna'] as Map<String, dynamic>;
    await _hapusTersimpan(prefs);
    // Identitas hanya disimpan bila token tersimpan, agar tidak berpasangan dengan token akun lama.
    await _aman(() async {
      await _brankas.write(key: _kunciToken, value: data['token'] as String);
      await prefs.setString('sesi.kedaluwarsa', data['kedaluwarsa'] as String);
      await prefs.setString('sesi.username', pengguna['username'] as String);
      await prefs.setString('sesi.nama', pengguna['nama'] as String);
      await prefs.setString('sesi.peran', pengguna['peran'] as String);
    });
    _pesanKeluar = null;
    _token = data['token'] as String;
    _username = pengguna['username'] as String;
    _nama = pengguna['nama'] as String;
    _peran = pengguna['peran'] == 'dosen' ? PeranPengguna.dosen : PeranPengguna.mahasiswa;
    notifyListeners();
  }

  /// Server menolak token: keluar dengan penjelasan di layar login.
  Future<void> keluarKarenaHabis() {
    _pesanKeluar = _pesanHabis;
    return keluar();
  }

  Future<void> keluar() async {
    final prefs = _prefs ??= await SharedPreferences.getInstance();
    final token = _token;
    if (token == null) return;
    _token = null;
    await _hapusTersimpan(prefs);
    notifyListeners();
    // Pencabutan di server dicoba sekali; gagal (offline atau token sudah ditolak) tidak boleh menahan keluar.
    try {
      await _client
          .post(_alamat.replace(path: '/api/logout'), headers: {'Authorization': 'Bearer $token'})
          .timeout(const Duration(seconds: 5));
    } on Exception {
      // Token tetap kedaluwarsa sendiri dalam 24 jam.
    }
  }
}
