import { readFileSync } from 'node:fs';
import { DatabaseSync } from 'node:sqlite';

const skema = `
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
    CHECK (status IN ('diajukan', 'disetujui', 'ditolak', 'dibatalkan', 'selesai', 'tidakHadir')),
  alasanTolak TEXT,
  alasanBatal TEXT,
  dibatalkanOleh TEXT, -- 'mahasiswa' atau 'dosen'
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
-- Identitas dosen dicocokkan lewat nama (slot.dosen), jadi nama dosen harus unik.
CREATE UNIQUE INDEX IF NOT EXISTS pengguna_nama_dosen ON pengguna (nama) WHERE peran = 'dosen';
`;

/** Membuka basis data, membuat tabel, dan mengisi data awal jika tabel slot masih kosong. */
export function bukaPenyimpanan(jalur, { seed }) {
  const db = new DatabaseSync(jalur);
  db.exec('PRAGMA foreign_keys = ON');
  tolakDosenKembar(db);
  bangunUlangBimbingan(db);
  db.exec(skema);
  tambahKolomBatal(db);
  if (!db.prepare('SELECT 1 FROM slot LIMIT 1').get()) isiSeed(db, seed);
  return db;
}

/** CHECK status database lama tidak memuat tidakHadir dan SQLite tidak bisa mengubah CHECK, jadi tabel dibangun ulang. */
function bangunUlangBimbingan(db) {
  const tabel = db.prepare("SELECT sql FROM sqlite_master WHERE type = 'table' AND name = 'bimbingan'").get();
  if (!tabel || tabel.sql.includes('tidakHadir')) return;
  const kolomLama = new Set(db.prepare('PRAGMA table_info(bimbingan)').all().map((k) => k.name));
  transaksi(db, () => {
    db.exec('ALTER TABLE bimbingan RENAME TO bimbingan_lama');
    db.exec(skema);
    const kolom = db
      .prepare('PRAGMA table_info(bimbingan)')
      .all()
      .map((k) => k.name)
      .filter((nama) => kolomLama.has(nama))
      .join(', ');
    db.exec(`INSERT INTO bimbingan (${kolom}) SELECT ${kolom} FROM bimbingan_lama; DROP TABLE bimbingan_lama`);
  });
}

/** Database yang dibuat sebelum fitur pembatalan belum punya kolomnya; data lama tetap utuh. */
function tambahKolomBatal(db) {
  const ada = new Set(db.prepare('PRAGMA table_info(bimbingan)').all().map((k) => k.name));
  for (const kolom of ['alasanBatal', 'dibatalkanOleh']) {
    if (!ada.has(kolom)) db.exec(`ALTER TABLE bimbingan ADD COLUMN ${kolom} TEXT`);
  }
}

/** Database lama bisa punya dosen bernama sama; indeks unik gagal dengan galat SQL yang tidak jelas, jadi cek dulu. */
function tolakDosenKembar(db) {
  const ada = db.prepare("SELECT 1 FROM sqlite_master WHERE type = 'table' AND name = 'pengguna'").get();
  if (!ada) return;
  const kembar = db
    .prepare("SELECT nama FROM pengguna WHERE peran = 'dosen' GROUP BY nama HAVING COUNT(*) > 1")
    .all()
    .map((b) => b.nama);
  if (kembar.length > 0) {
    db.close();
    throw new Error(`Ada dosen bernama sama (${kembar.join(', ')}). Ubah salah satu namanya di tabel pengguna, lalu jalankan lagi.`);
  }
}

/** Menjalankan [kerja] dalam satu transaksi; galat membatalkan semua perubahannya. */
export function transaksi(db, kerja) {
  db.exec('BEGIN');
  try {
    const hasil = kerja();
    db.exec('COMMIT');
    return hasil;
  } catch (galat) {
    db.exec('ROLLBACK');
    throw galat;
  }
}

function isiSeed(db, seed) {
  const isi = JSON.parse(readFileSync(seed, 'utf8'));
  transaksi(db, () => {
    for (const [tabel, daftar] of Object.entries(isi)) {
      for (const baris of daftar) {
        const kolom = Object.keys(baris);
        db.prepare(
          `INSERT INTO ${tabel} (${kolom.join(', ')}) VALUES (${kolom.map(() => '?').join(', ')})`,
        ).run(...Object.values(baris).map((nilai) => (Array.isArray(nilai) ? JSON.stringify(nilai) : nilai)));
      }
    }
  });
}
