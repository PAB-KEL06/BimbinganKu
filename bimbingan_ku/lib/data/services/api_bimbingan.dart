import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:http/http.dart' as http;

class ApiException implements Exception {
  const ApiException(this.pesan, {this.statusCode, this.detail});

  final String pesan;
  final int? statusCode;
  final Map<String, dynamic>? detail;
}

class ApiBimbingan {
  ApiBimbingan(this.alamat, {http.Client? client, this.token, this.tidakSah})
    : _client = client ?? http.Client();

  final Uri alamat;
  final http.Client _client;

  /// Token Bearer sesi login; null untuk pengembangan tanpa login.
  final String? Function()? token;

  /// Dipanggil saat server menolak token (401), mis. sesi kedaluwarsa.
  final void Function()? tidakSah;

  Future<List<Bimbingan>> daftarBimbingan(String mahasiswa) =>
      _daftarBimbingan({'mahasiswa': mahasiswa});

  Future<List<Bimbingan>> daftarPermintaanDosen(String dosen) => _daftarBimbingan({'dosen': dosen});

  Future<List<Bimbingan>> _daftarBimbingan(Map<String, String> kueri) async {
    final data = await _minta('GET', '/api/bimbingan', kueri: kueri) as List;
    return [for (final item in data) Bimbingan.fromJson(item as Map<String, dynamic>)];
  }

  Future<List<Slot>> daftarSlot() async {
    final data = await _minta('GET', '/api/slot') as List;
    return [for (final item in data) Slot.fromJson(item as Map<String, dynamic>)];
  }

  Future<Bimbingan> ajukan({
    required int slotId,
    required String mahasiswa,
    required String nim,
    required String topik,
    String? tautanDokumen,
  }) async {
    final data = await _minta(
      'POST',
      '/api/bimbingan',
      isi: {
        'slotId': slotId,
        'mahasiswa': mahasiswa,
        'nim': nim,
        'topik': topik,
        'tautanDokumen': tautanDokumen,
      },
    );
    return Bimbingan.fromJson(data as Map<String, dynamic>);
  }

  Future<Bimbingan> centangTindakLanjut({
    required int id,
    required String nim,
    required int butir,
    required bool selesai,
  }) async {
    final data = await _minta(
      'PATCH',
      '/api/bimbingan/$id',
      isi: {'nim': nim, 'butir': butir, 'selesai': selesai},
    );
    return Bimbingan.fromJson(data as Map<String, dynamic>);
  }

  Future<Bimbingan> ubahStatus({
    required int id,
    required StatusBimbingan status,
    String? dosen,
    String? nim,
    String? alasanTolak,
    String? alasanBatal,
    String? catatan,
    List<String> tindakLanjut = const [],
  }) async {
    final isi = <String, Object?>{'status': status.toJson()};
    if (dosen != null) isi['dosen'] = dosen;
    if (nim != null) isi['nim'] = nim;
    if (alasanTolak != null) isi['alasanTolak'] = alasanTolak;
    if (alasanBatal != null) isi['alasanBatal'] = alasanBatal;
    if (catatan != null) isi['catatan'] = catatan;
    if (tindakLanjut.isNotEmpty) isi['tindakLanjut'] = tindakLanjut;
    final data = await _minta('PATCH', '/api/bimbingan/$id', isi: isi);
    return Bimbingan.fromJson(data as Map<String, dynamic>);
  }

  Future<Bimbingan> ubahPengajuan({
    required int id,
    required String nim,
    required String topik,
    String? tautanDokumen,
  }) async {
    final isi = {'nim': nim, 'topik': topik, 'tautanDokumen': tautanDokumen};
    final data = await _minta('PATCH', '/api/bimbingan/$id', isi: isi);
    return Bimbingan.fromJson(data as Map<String, dynamic>);
  }

  Future<Bimbingan> batalkan({required int id, required String nim}) =>
      ubahStatus(id: id, status: StatusBimbingan.dibatalkan, nim: nim);

  Future<Bimbingan> simpanCatatan({
    required int id,
    required String dosen,
    required String catatan,
    List<String> tindakLanjut = const [],
  }) => ubahStatus(
    id: id,
    status: StatusBimbingan.selesai,
    dosen: dosen,
    catatan: catatan,
    tindakLanjut: tindakLanjut,
  );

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
      final json = jsonDecode(utf8.decode(respons.bodyBytes));
      if (json is! Map<String, dynamic>) throw const FormatException();
      // 401 untuk token lama tidak boleh mengeluarkan sesi yang baru masuk.
      if (respons.statusCode == 401 && tokenKirim != null && token?.call() == tokenKirim) {
        tidakSah?.call();
      }
      if (respons.statusCode >= 200 && respons.statusCode < 300) return json['data'];
      throw ApiException(
        json['error'] as String? ?? 'Permintaan gagal. Coba lagi.',
        statusCode: respons.statusCode,
        detail: json['detail'] as Map<String, dynamic>?,
      );
    } on FormatException {
      throw const ApiException('Respons server tidak dapat dibaca.');
    } on TimeoutException {
      throw const ApiException('Server terlalu lama merespons. Coba lagi.');
    } on http.ClientException {
      throw const ApiException('Tidak dapat terhubung ke server. Coba lagi.');
    }
  }

  void tutup() => _client.close();
}
