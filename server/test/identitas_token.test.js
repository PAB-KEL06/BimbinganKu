import assert from 'node:assert/strict';
import { once } from 'node:events';
import { afterEach, beforeEach, test } from 'node:test';
import { buatApp } from '../src/app.js';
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

test('SCRUM-40 username tak dikenal dibatasi per username, jadi 429 tidak membocorkan username yang terdaftar', async () => {
  const gagalLogin = async (username) => (await uji.kirim('POST', '/api/login', { username, password: 'x' }, {}))[0];
  for (let i = 0; i < 5; i++) assert.equal(await gagalLogin(`acak-${i}`), 401);
  assert.equal(await gagalLogin('acak-baru'), 401);
  for (const username of ['tidak-ada', '0000000000']) {
    const status = [];
    for (let i = 0; i < 6; i++) status.push(await gagalLogin(username));
    assert.deepEqual(status, [401, 401, 401, 401, 401, 429], username);
  }
});

test('SCRUM-40 nama mahasiswa pada pengajuan diambil dari token, bukan dari isi permintaan', async () => {
  uji.db.prepare("UPDATE bimbingan SET status = 'dibatalkan' WHERE id = 1").run(); // pengajuan seed tidak boleh menghalangi
  const [status, isi] = await uji.kirim(
    'POST',
    '/api/bimbingan',
    { slotId: 2, mahasiswa: 'Nama Orang Lain', nim: '0000000000', topik: 'Menyamar' },
    mahasiswa,
  );
  assert.equal(status, 201);
  assert.equal(isi.data.mahasiswa, 'Mahasiswa Contoh');
});

test('SCRUM-40 ember username tak dikenal tidak bisa ditebak dari hash tanpa kunci', async () => {
  const gagalLogin = async (username) => (await uji.kirim('POST', '/api/login', { username, password: 'x' }, {}))[0];
  // Empat digit awal SHA-256 kedua username ini sama (c775).
  for (let i = 0; i < 5; i++) await gagalLogin('x36603');
  assert.equal(await gagalLogin('1234567890'), 401);
});

test('SCRUM-40 log permintaan tidak memuat nama mahasiswa dari kueri', async (t) => {
  const catat = t.mock.method(console, 'log', () => {});
  const server = buatApp(uji.db, { log: true }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  await fetch(`http://127.0.0.1:${server.address().port}/api/bimbingan?mahasiswa=Nama%20Rahasia`);
  server.close();
  const baris = catat.mock.calls.map((c) => c.arguments[0]).join('\n');
  assert.match(baris, /GET \/api\/bimbingan \[401\]/);
  assert.doesNotMatch(baris, /Rahasia/);
});
