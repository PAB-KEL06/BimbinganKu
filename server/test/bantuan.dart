import 'dart:convert';

import 'package:bimbingan_ku_api/autentikasi.dart';
import 'package:shelf/shelf.dart';
import 'package:sqlite3/sqlite3.dart';

import '../bin/server.dart';

/// Menjalankan satu permintaan pada router; mengembalikan status dan isi JSON.
/// Tanpa [header], permintaan membawa token sesi pengguna seed id 1.
Future<(int, dynamic)> kirimKe(
  Database db,
  String metode,
  String jalur, [
  Object? isi,
  Map<String, String>? header,
]) async {
  final res = await buatRouter(db).call(
    Request(
      metode,
      Uri.parse('http://localhost$jalur'),
      body: isi is String || isi == null ? isi : jsonEncode(isi),
      headers: header ?? {'authorization': 'Bearer ${buatSesi(db, 1).token}'},
    ),
  );
  final teks = await res.readAsString();
  return (res.statusCode, teks.isEmpty ? null : jsonDecode(teks) as dynamic);
}
