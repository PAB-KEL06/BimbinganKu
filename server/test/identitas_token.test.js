import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { buatSesi } from '../src/autentikasi.js';
import { mulaiUji } from './bantuan.js';

// Pengguna seed: 1 mahasiswa 0000000000, 2 dosen A, 3 dosen B.
let uji;
let mahasiswa;
let dosenA;
let dosenB;
beforeEach(async () => {
  uji = await mulaiUji();
  const header = (id) => ({ authorization: `Bearer ${buatSesi(uji.db, id).token}` });
  [mahasiswa, dosenA, dosenB] = [header(1), header(2), header(3)];
});
afterEach(() => uji.tutup());

const slotBaru = { dosen: 'Dosen Contoh A', tanggal: '2099-01-05', jamMulai: '08.00', jamSelesai: '09.00', lokasi: 'R1' };

test('SCRUM-40 token mahasiswa tidak bisa menyetujui bimbingan dengan menyebut nama dosen', async () => {
  const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { status: 'disetujui', dosen: 'Dosen Contoh A' }, mahasiswa);
  assert.equal(status, 403);
  const [, isi] = await uji.kirim('GET', '/api/bimbingan', null, dosenA);
  assert.equal(isi.data[0].status, 'diajukan');
});

test('SCRUM-40 token dosen lain tidak bisa memutuskan bimbingan walau menulis nama pemilik slot', async () => {
  for (const isi of [{ status: 'disetujui' }, { status: 'ditolak', alasanTolak: 'x' }]) {
    const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { ...isi, dosen: 'Dosen Contoh A' }, dosenB);
    assert.equal(status, 403, isi.status);
  }
});

test('SCRUM-40 token dosen pemilik slot tetap bisa menyetujui', async () => {
  const [status, isi] = await uji.kirim('PATCH', '/api/bimbingan/1', { status: 'disetujui', dosen: 'Dosen Contoh A' }, dosenA);
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'disetujui');
});

test('SCRUM-40 dosen tidak bisa membatalkan atas nama mahasiswa dengan menulis nim', async () => {
  const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { status: 'dibatalkan', nim: '0000000000' }, dosenA);
  assert.equal(status, 403);
});

test('SCRUM-40 mahasiswa tidak bisa mengajukan atas nama nim lain', async () => {
  const [status] = await uji.kirim(
    'POST',
    '/api/bimbingan',
    { slotId: 2, mahasiswa: 'Korban', nim: '9999999999', topik: 'Palsu' },
    mahasiswa,
  );
  assert.equal(status, 403);
});

test('SCRUM-40 dosen tidak bisa mengajukan bimbingan (hanya mahasiswa)', async () => {
  const [status] = await uji.kirim(
    'POST',
    '/api/bimbingan',
    { slotId: 2, mahasiswa: 'Mahasiswa Contoh', nim: '0000000000', topik: 'Salah peran' },
    dosenA,
  );
  assert.equal(status, 403);
});

test('SCRUM-40 slot: mahasiswa tidak bisa membuka, mengubah, atau menghapus slot', async () => {
  assert.equal((await uji.kirim('POST', '/api/slot', slotBaru, mahasiswa))[0], 403);
  assert.equal((await uji.kirim('PUT', '/api/slot/2', { ...slotBaru, lokasi: 'X' }, mahasiswa))[0], 403);
  assert.equal((await uji.kirim('DELETE', '/api/slot/2', null, mahasiswa))[0], 403);
});

test('SCRUM-40 slot: dosen tidak bisa membuka, mengubah, atau menghapus slot dosen lain', async () => {
  assert.equal((await uji.kirim('POST', '/api/slot', slotBaru, dosenB))[0], 403);
  assert.equal((await uji.kirim('PUT', '/api/slot/2', { ...slotBaru, dosen: 'Dosen Contoh B' }, dosenB))[0], 403);
  assert.equal((await uji.kirim('PUT', '/api/slot/2', slotBaru, dosenB))[0], 403);
  assert.equal((await uji.kirim('DELETE', '/api/slot/2', null, dosenB))[0], 403);
});

test('SCRUM-40 slot: dosen pemilik tetap bisa membuka, mengubah, dan menghapus', async () => {
  const [status, isi] = await uji.kirim('POST', '/api/slot', slotBaru, dosenA);
  assert.equal(status, 201);
  assert.equal((await uji.kirim('PUT', `/api/slot/${isi.data.id}`, { ...slotBaru, lokasi: 'R2' }, dosenA))[0], 200);
  assert.equal((await uji.kirim('DELETE', `/api/slot/${isi.data.id}`, null, dosenA))[0], 204);
});

test('SCRUM-40 daftar bimbingan hanya memuat milik pemanggil', async () => {
  const [, milikDosenA] = await uji.kirim('GET', '/api/bimbingan', null, dosenA);
  assert.equal(milikDosenA.data.length, 1);
  const [, milikDosenB] = await uji.kirim('GET', '/api/bimbingan', null, dosenB);
  assert.deepEqual(milikDosenB.data, []);
  const [, milikMahasiswa] = await uji.kirim('GET', '/api/bimbingan?mahasiswa=Orang+Lain', null, mahasiswa);
  assert.equal(milikMahasiswa.data.length, 1);
});

test('SCRUM-40 login salah berulang dibatasi dengan 429, login benar pengguna lain tidak terdampak', async () => {
  const salah = { username: '0000000000', password: 'salah' };
  for (let i = 0; i < 5; i++) assert.equal((await uji.kirim('POST', '/api/login', salah, {}))[0], 401);
  assert.equal((await uji.kirim('POST', '/api/login', salah, {}))[0], 429);
  assert.equal((await uji.kirim('POST', '/api/login', { username: '0000000000', password: 'bimbingan123' }, {}))[0], 429);
  assert.equal((await uji.kirim('POST', '/api/login', { username: '198001012005011001', password: 'bimbingan123' }, {}))[0], 200);
});

test('SCRUM-40 username tak dikenal berbagi satu ember hitungan, jadi memori pembatas tidak tumbuh per nama', async () => {
  for (let i = 0; i < 5; i++) {
    const [status] = await uji.kirim('POST', '/api/login', { username: `acak-${i}`, password: 'x' }, {});
    assert.equal(status, 401);
  }
  assert.equal((await uji.kirim('POST', '/api/login', { username: 'acak-baru', password: 'x' }, {}))[0], 429);
  // Ember tak dikenal tidak menyentuh pengguna asli.
  assert.equal((await uji.kirim('POST', '/api/login', { username: '0000000000', password: 'bimbingan123' }, {}))[0], 200);
});
