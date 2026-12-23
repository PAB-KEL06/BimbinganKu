import assert from 'node:assert/strict';
import { mkdtempSync, rmSync } from 'node:fs';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { afterEach, beforeEach, test } from 'node:test';
import { bukaPenyimpanan } from '../src/penyimpanan.js';
import { seed } from './bantuan.js';

let db;
beforeEach(() => (db = bukaPenyimpanan(':memory:', { seed })));
afterEach(() => db.close());

const kolom = (tabel) => db.prepare(`PRAGMA table_info(${tabel})`).all().map((b) => b.name);
const jumlah = (d, tabel) => d.prepare(`SELECT COUNT(*) AS n FROM ${tabel}`).get().n;

test('SCRUM-10 kolom tabel sesuai docs/kontrak.md Bagian 1, ditambah dihapus', () => {
  assert.deepEqual(kolom('slot'), ['id', 'dosen', 'tanggal', 'jamMulai', 'jamSelesai', 'lokasi', 'terisi', 'dihapus']);
  assert.deepEqual(kolom('bimbingan'), [
    'id', 'slotId', 'mahasiswa', 'nim', 'topik', 'tautanDokumen', 'status',
    'alasanTolak', 'alasanBatal', 'dibatalkanOleh', 'catatan', 'tindakLanjut', 'dibuat', 'diubah',
  ]);
});

test('SCRUM-10 seed mengisi kedua tabel, dan slot terisi punya pengajuan aktif', () => {
  assert.ok(jumlah(db, 'slot') > 0);
  assert.ok(jumlah(db, 'bimbingan') > 0);
  const tidakCocok = db
    .prepare(
      `SELECT id FROM slot WHERE terisi != EXISTS (
         SELECT 1 FROM bimbingan WHERE slotId = slot.id AND status IN ('diajukan', 'disetujui'))`,
    )
    .all();
  assert.equal(tidakCocok.length, 0);
});

test('SCRUM-10 membuka ulang basis data tidak menggandakan seed', () => {
  const folder = mkdtempSync(join(tmpdir(), 'bimbingan'));
  try {
    const jalur = join(folder, 'uji.db');
    const pertama = bukaPenyimpanan(jalur, { seed });
    const awal = jumlah(pertama, 'slot');
    pertama.close();
    const kedua = bukaPenyimpanan(jalur, { seed });
    try {
      assert.equal(jumlah(kedua, 'slot'), awal);
    } finally {
      kedua.close();
    }
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});

test('SCRUM-10 status tak dikenal dan slotId tanpa slot ditolak basis data', () => {
  assert.throws(() => db.exec("UPDATE bimbingan SET status = 'ngawur'"));
  assert.throws(() => db.exec('UPDATE bimbingan SET slotId = 999'));
});

test('SCRUM-40 dua dosen tidak boleh bernama sama: identitas dosen dicocokkan lewat nama', async () => {
  const db = bukaPenyimpanan(':memory:', { seed });
  const tambah = (username, nama, peran) =>
    db.prepare('INSERT INTO pengguna (username, nama, peran, hashPassword) VALUES (?, ?, ?, ?)').run(username, nama, peran, 'x');
  assert.throws(() => tambah('999', 'Dosen Contoh A', 'dosen'), /UNIQUE/);
  tambah('888', 'Mahasiswa Contoh', 'dosen'); // nama mahasiswa boleh sama dengan dosen lain
  db.close();
});

test('SCRUM-40 database lama dengan dosen kembar nama ditolak dengan pesan jelas', () => {
  const folder = mkdtempSync(join(tmpdir(), 'bimbingan'));
  try {
    const jalur = join(folder, 'lama.db');
    const lama = bukaPenyimpanan(jalur, { seed });
    lama.exec('DROP INDEX pengguna_nama_dosen'); // keadaan sebelum indeks ada
    lama.prepare("INSERT INTO pengguna (username, nama, peran, hashPassword) VALUES ('777', 'Dosen Contoh A', 'dosen', 'x')").run();
    lama.close();
    assert.throws(() => bukaPenyimpanan(jalur, { seed }), /dosen bernama sama.*Dosen Contoh A/s);
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});

test('SCRUM-14 database lama mendapat kolom pembatalan tanpa kehilangan data', () => {
  const folder = mkdtempSync(join(tmpdir(), 'bimbingan'));
  try {
    const jalur = join(folder, 'uji.db');
    const lama = bukaPenyimpanan(jalur, { seed });
    lama.exec('ALTER TABLE bimbingan DROP COLUMN alasanBatal; ALTER TABLE bimbingan DROP COLUMN dibatalkanOleh');
    lama.close();
    const baru = bukaPenyimpanan(jalur, { seed });
    try {
      const baris = baru.prepare('SELECT topik, alasanBatal, dibatalkanOleh FROM bimbingan').get();
      assert.ok(baris.topik);
      assert.equal(baris.alasanBatal, null);
      assert.equal(baris.dibatalkanOleh, null);
    } finally {
      baru.close();
    }
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});

test('SCRUM-xxx database lama tanpa status tidakHadir dibangun ulang tanpa kehilangan data', () => {
  const folder = mkdtempSync(join(tmpdir(), 'bimbingan'));
  try {
    const jalur = join(folder, 'uji.db');
    const lama = bukaPenyimpanan(jalur, { seed });
    const sebelum = lama.prepare('SELECT * FROM bimbingan').all();
    const sqlLama = lama.prepare("SELECT sql FROM sqlite_master WHERE name = 'bimbingan'").get().sql;
    // Bentuk tabel sebelum status baru: daftar CHECK tanpa tidakHadir.
    lama.exec('ALTER TABLE bimbingan RENAME TO bimbingan_x');
    lama.exec(sqlLama.replace(", 'tidakHadir'", ''));
    lama.exec('INSERT INTO bimbingan SELECT * FROM bimbingan_x; DROP TABLE bimbingan_x');
    assert.doesNotMatch(lama.prepare("SELECT sql FROM sqlite_master WHERE name = 'bimbingan'").get().sql, /tidakHadir/);
    lama.close();
    const baru = bukaPenyimpanan(jalur, { seed });
    try {
      assert.deepEqual(baru.prepare('SELECT * FROM bimbingan').all(), sebelum);
      baru.prepare("UPDATE bimbingan SET status = 'tidakHadir'").run();
      assert.equal(baru.prepare('SELECT status FROM bimbingan').get().status, 'tidakHadir');
    } finally {
      baru.close();
    }
  } finally {
    rmSync(folder, { recursive: true, force: true });
  }
});
