import assert from 'node:assert/strict';
import { test } from 'node:test';
import { bacaKonfigurasi } from '../src/konfigurasi.js';

const akun = [
  { username: '4522210001', nama: 'Mahasiswa Uji', peran: 'mahasiswa', password: 'sandi-uji-1' },
  { username: '19800101', nama: 'Dosen Uji', peran: 'dosen', password: 'sandi-uji-2' },
];
const dengan = (daftar) => ({ BIMBINGAN_DB: '/data/b.db', BIMBINGAN_AKUN: JSON.stringify(daftar) });

test('SCRUM-40 tanpa variabel, server memakai database dan akun demo lokal', () => {
  assert.deepEqual(bacaKonfigurasi({}), {
    port: 8080,
    jalurDb: 'data/bimbingan.db',
    akun: null,
    kepalaIp: null,
  });
});

test('SCRUM-40 PORT, BIMBINGAN_DB, dan BIMBINGAN_AKUN dibaca dari lingkungan', () => {
  const hasil = bacaKonfigurasi({ ...dengan(akun), PORT: '9000', RAILWAY_ENVIRONMENT_NAME: 'production' });
  assert.deepEqual(hasil, { port: 9000, jalurDb: '/data/b.db', akun, kepalaIp: 'x-real-ip' });
});

test('SCRUM-40 server online menolak menyala dengan akun demo atau database sementara', () => {
  const online = { RAILWAY_ENVIRONMENT_NAME: 'production' };
  assert.throws(() => bacaKonfigurasi(online), /BIMBINGAN_AKUN/);
  assert.throws(() => bacaKonfigurasi({ ...online, BIMBINGAN_DB: '/data/b.db' }), /BIMBINGAN_AKUN/);
  assert.throws(() => bacaKonfigurasi({ ...online, BIMBINGAN_AKUN: JSON.stringify(akun) }), /BIMBINGAN_DB/);
});

test('SCRUM-40 BIMBINGAN_AKUN tanpa BIMBINGAN_DB ditolak agar akun demo lokal tidak terhapus', () => {
  assert.throws(() => bacaKonfigurasi({ BIMBINGAN_AKUN: JSON.stringify(akun) }), /BIMBINGAN_DB/);
});

test('SCRUM-40 daftar akun yang tidak sah ditolak', () => {
  const [mhs, dosen] = akun;
  const kasus = {
    'bukan daftar': { a: 1 },
    'daftar kosong': [],
    'bukan objek': [null],
    'username kosong': [{ ...mhs, username: ' ' }],
    'nama bukan teks': [{ ...mhs, nama: 1 }],
    'peran tidak dikenal': [{ ...mhs, peran: 'admin' }],
    'sandi pendek': [{ ...mhs, password: '1234567' }],
    'sandi demo': [{ ...mhs, password: 'bimbingan123' }],
    'username ganda': [mhs, { ...mhs, username: ` ${mhs.username} ` }],
    'nama dosen ganda': [dosen, { ...dosen, username: 'lain' }],
  };
  for (const [nama, daftar] of Object.entries(kasus)) {
    assert.throws(() => bacaKonfigurasi(dengan(daftar)), /BIMBINGAN_AKUN/, nama);
  }
});

test('SCRUM-40 pesan galat tidak membocorkan kata sandi', () => {
  const rusak = '[{"username":"a","password":"rahasia-sekali"';
  for (const isi of [rusak, JSON.stringify([{ ...akun[0], peran: 'x', password: 'rahasia-sekali' }])]) {
    assert.throws(
      () => bacaKonfigurasi({ BIMBINGAN_DB: 'x', BIMBINGAN_AKUN: isi }),
      (galat) => /BIMBINGAN_AKUN/.test(galat.message) && !/rahasia/.test(galat.stack + String(galat.cause)),
    );
  }
});
