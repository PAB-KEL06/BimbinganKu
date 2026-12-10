import 'dart:convert';
import 'dart:io';

import 'package:sqlite3/sqlite3.dart';

const _skema = '''
CREATE TABLE IF NOT EXISTS slot (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  dosen TEXT NOT NULL,
  tanggal TEXT NOT NULL,
  jamMulai TEXT NOT NULL,
  jamSelesai TEXT NOT NULL,
  lokasi TEXT NOT NULL,
  terisi INTEGER NOT NULL DEFAULT 0 CHECK (terisi IN (0, 1)),
  dihapus INTEGER NOT NULL DEFAULT 0 CHECK (dihapus IN (0, 1)) -- riwayat bimbingan tetap merujuk
);
CREATE TABLE IF NOT EXISTS bimbingan (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  slotId INTEGER NOT NULL REFERENCES slot (id),
  mahasiswa TEXT NOT NULL,
  nim TEXT NOT NULL,
  topik TEXT NOT NULL,
  tautanDokumen TEXT,
  status TEXT NOT NULL DEFAULT 'diajukan'
    CHECK (status IN ('diajukan', 'disetujui', 'ditolak', 'dibatalkan', 'selesai')),
  alasanTolak TEXT,
  catatan TEXT,
  tindakLanjut TEXT NOT NULL DEFAULT '[]', -- JSON: [{"teks": "", "selesai": false}]
  dibuat TEXT NOT NULL,
  diubah TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS pengguna (
  id INTEGER PRIMARY KEY AUTOINCREMENT,
  username TEXT NOT NULL UNIQUE, -- NIM mahasiswa atau NIP dosen
  nama TEXT NOT NULL,
  peran TEXT NOT NULL CHECK (peran IN ('mahasiswa', 'dosen')),
  hashPassword TEXT NOT NULL
);
CREATE TABLE IF NOT EXISTS sesi (
  token TEXT PRIMARY KEY, -- SHA-256 dari token, bukan token aslinya
  penggunaId INTEGER NOT NULL REFERENCES pengguna (id),
  kedaluwarsa TEXT NOT NULL
);
''';

/// Membuka basis data, membuat tabel, dan mengisi data awal jika tabel slot masih kosong.
Database bukaPenyimpanan(String jalur, {required String seed}) {
  final db = sqlite3.open(jalur);
  db.execute('PRAGMA foreign_keys = ON');
  db.execute(_skema);
  if (db.select('SELECT 1 FROM slot LIMIT 1').isEmpty) _isiSeed(db, seed);
  return db;
}

void _isiSeed(Database db, String seed) {
  final isi = jsonDecode(File(seed).readAsStringSync()) as Map<String, dynamic>;
  db.execute('BEGIN');
  for (final MapEntry(key: tabel, value: daftar) in isi.entries) {
    for (final baris in (daftar as List).cast<Map<String, dynamic>>()) {
      db.execute(
        'INSERT INTO $tabel (${baris.keys.join(', ')}) '
        'VALUES (${List.filled(baris.length, '?').join(', ')})',
        [for (final nilai in baris.values) nilai is List ? jsonEncode(nilai) : nilai],
      );
    }
  }
  db.execute('COMMIT');
}
