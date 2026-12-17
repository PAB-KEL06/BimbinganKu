import 'dart:io';

import 'package:bimbingan_ku_api/autentikasi.dart';
import 'package:bimbingan_ku_api/penyimpanan.dart';
import 'package:bimbingan_ku_api/respons.dart';
import 'package:bimbingan_ku_api/rute_bimbingan.dart';
import 'package:bimbingan_ku_api/rute_slot.dart';
import 'package:shelf/shelf.dart';
import 'package:shelf/shelf_io.dart' as io;
import 'package:shelf_router/shelf_router.dart';
import 'package:sqlite3/sqlite3.dart';

Handler buatRouter(Database db) {
  final app = Router(notFoundHandler: (_) => gagal(404, 'Rute tidak ditemukan'));

  app.get('/', (Request req) => sukses({'pesan': 'BimbinganKu API berjalan', 'versi': '0.1'}));

  pasangRuteLogin(app, db);
  pasangRuteSlot(app, db);
  pasangRuteBimbingan(app, db);

  return const Pipeline().addMiddleware(wajibToken(db)).addHandler(app.call);
}

Future<void> main() async {
  // Jalur relatif: jalankan dari folder server/.
  final db = bukaPenyimpanan('data/bimbingan.db', seed: 'data/seed.json');
  final handler = const Pipeline().addMiddleware(logRequests()).addHandler(buatRouter(db));
  final port = int.tryParse(Platform.environment['PORT'] ?? '') ?? 8080;
  final server = await io.serve(handler, InternetAddress.anyIPv4, port);
  stdout.writeln('BimbinganKu API berjalan di http://${server.address.host}:${server.port}');
}
