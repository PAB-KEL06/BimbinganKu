import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';
import { buatSesi } from '../src/autentikasi.js';
import { mulaiUji } from './bantuan.js';

// Seed: pengajuan 1 (NIM 0000000000) pada slot 1, Dosen Contoh A, 14 Des 2026 jam 09.00.
const sesudahMulai = () => new Date('2026-12-14T12:00:00+07:00');
const sebelumMulai = () => new Date('2026-12-14T08:00:00+07:00');

let uji;
afterEach(() => uji.tutup());

const mulai = async (sekarang, status = 'disetujui') => {
  uji = await mulaiUji({ sekarang });
  uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
};
const tandai = (dosen = 'Dosen Contoh A') => uji.kirim('PATCH', '/api/bimbingan/1', { status: 'tidakHadir', dosen });
const statusKini = () => uji.db.prepare('SELECT status FROM bimbingan').get().status;

test('SCRUM-xxx dosen pemilik menandai tidak hadir sesudah jam mulai', async () => {
  await mulai(sesudahMulai);
  const [status, isi] = await tandai();
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'tidakHadir');
  assert.equal(isi.data.catatan, null);
  assert.equal(statusKini(), 'tidakHadir');
});

test('SCRUM-xxx menandai tidak hadir sebelum jam mulai ditolak 409', async () => {
  await mulai(sebelumMulai);
  const [status, isi] = await tandai();
  assert.equal(status, 409);
  assert.match(JSON.stringify(isi), /belum dimulai/);
  assert.equal(statusKini(), 'disetujui');
});

for (const asal of ['diajukan', 'selesai', 'dibatalkan', 'ditolak']) {
  test(`SCRUM-xxx pengajuan berstatus ${asal} tidak bisa ditandai tidak hadir`, async () => {
    await mulai(sesudahMulai, asal);
    assert.equal((await tandai())[0], 400);
    assert.equal(statusKini(), asal);
  });
}

test('SCRUM-xxx dosen lain dan mahasiswa tidak bisa menandai tidak hadir: 403', async () => {
  await mulai(sesudahMulai);
  assert.equal((await tandai('Dosen Contoh B'))[0], 403);
  const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { status: 'tidakHadir', nim: '0000000000' });
  assert.equal(status, 400);
  assert.equal(statusKini(), 'disetujui');
});

test('SCRUM-xxx tidak hadir: slot tetap terisi, mahasiswa boleh mengajukan slot lain', async () => {
  await mulai(sesudahMulai);
  await tandai();
  const ajukan = (slotId) =>
    uji.kirim('POST', '/api/bimbingan', { slotId, mahasiswa: 'Mahasiswa Contoh', nim: '0000000000', topik: 'Bab 3' });
  assert.equal((await ajukan(1))[0], 409);
  assert.equal((await ajukan(2))[0], 201);
  const [, daftar] = await uji.kirim('GET', '/api/bimbingan?status=tidakHadir&dosen=Dosen Contoh A');
  assert.equal(daftar.total, 1);
});

test('SCRUM-xxx token mahasiswa tidak bisa menandai tidak hadir walau memalsukan field dosen: 403', async () => {
  await mulai(sesudahMulai);
  const header = { authorization: `Bearer ${buatSesi(uji.db, 1).token}` };
  const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { status: 'tidakHadir', dosen: 'Dosen Contoh A' }, header);
  assert.equal(status, 403);
  assert.equal(statusKini(), 'disetujui');
});
