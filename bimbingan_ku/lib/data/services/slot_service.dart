import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:http/http.dart' as http;

class SlotService {
  SlotService(this.alamat, {http.Client? client, this.token, this.tidakSah})
    : _client = client ?? http.Client();

  final Uri alamat;
  final http.Client _client;

  /// Token Bearer sesi login; null untuk pengembangan tanpa login.
  final String? Function()? token;

  /// Dipanggil saat server menolak token (401), mis. sesi kedaluwarsa.
  final void Function()? tidakSah;

  Future<List<Slot>> daftarSlot({String? dosen, bool? terbuka}) async {
    final kueri = <String, String>{};
    if (dosen != null && dosen.isNotEmpty) kueri['dosen'] = dosen;
    if (terbuka != null) kueri['terbuka'] = terbuka.toString();

    final data = await _minta('GET', '/api/slot', kueri: kueri.isEmpty ? null : kueri) as List;
    return [for (final item in data) Slot.fromJson(item as Map<String, dynamic>)];
  }

  Future<Slot> bukaSlot({
    required String dosen,
    required String tanggal,
    required String jamMulai,
    required String jamSelesai,
    required String lokasi,
  }) async {
    final data = await _minta(
      'POST',
      '/api/slot',
      isi: {
        'dosen': dosen,
        'tanggal': tanggal,
        'jamMulai': jamMulai,
        'jamSelesai': jamSelesai,
        'lokasi': lokasi,
      },
    );
    return Slot.fromJson(data as Map<String, dynamic>);
  }

  Future<Slot> ubahSlot({
    required int id,
    required String dosen,
    required String tanggal,
    required String jamMulai,
    required String jamSelesai,
    required String lokasi,
  }) async {
    final data = await _minta(
      'PUT',
      '/api/slot/$id',
      isi: {
        'dosen': dosen,
        'tanggal': tanggal,
        'jamMulai': jamMulai,
        'jamSelesai': jamSelesai,
        'lokasi': lokasi,
      },
    );
    return Slot.fromJson(data as Map<String, dynamic>);
  }

  Future<void> hapusSlot(int id) async {
    await _minta('DELETE', '/api/slot/$id');
  }

  Future<Object?> _minta(
    String metode,
    String jalur, {
    Map<String, String>? kueri,
    Map<String, Object?>? isi,
  }) async {
    final permintaan = http.Request(metode, alamat.replace(path: jalur, queryParameters: kueri));
    final tokenKirim = token?.call();
    if (tokenKirim != null) permintaan.headers['Authorization'] = 'Bearer $tokenKirim';
    if (isi != null) {
      permintaan.headers['Content-Type'] = 'application/json; charset=utf-8';
      permintaan.body = jsonEncode(isi);
    }

    try {
      final respons = await _client
          .send(permintaan)
          .then(http.Response.fromStream)
          .timeout(const Duration(seconds: 10));
      if (respons.statusCode == 204 || respons.bodyBytes.isEmpty) return null;

      final json = jsonDecode(utf8.decode(respons.bodyBytes));
      if (json is! Map<String, dynamic>) throw const FormatException();
      // 401 untuk token lama tidak boleh mengeluarkan sesi yang baru masuk.
      if (respons.statusCode == 401 && tokenKirim != null && token?.call() == tokenKirim) {
        tidakSah?.call();
      }
      if (respons.statusCode >= 200 && respons.statusCode < 300) return json['data'];
      throw ApiException(
        json['error'] as String? ?? 'Permintaan slot gagal. Coba lagi.',
        statusCode: respons.statusCode,
        detail: json['detail'] as Map<String, dynamic>?,
      );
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
  }

  void tutup() => _client.close();
}
