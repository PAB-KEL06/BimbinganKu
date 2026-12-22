import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

// Seed: pengajuan 1 berstatus diajukan pada slot 1 milik Dosen Contoh A.
const putuskan = (isi, id = '1') => uji.kirim('PATCH', `/api/bimbingan/${id}`, isi);

const setuju = { status: 'disetujui', dosen: 'Dosen Contoh A' };
const tolak = { status: 'ditolak', dosen: 'Dosen Contoh A', alasanTolak: 'Jadwal rapat' };

async function pengajuan() {
  const [, isi] = await uji.kirim('GET', '/api/bimbingan');
  return isi.data[0];
}

async function slotTerbuka() {
  const [, isi] = await uji.kirim('GET', '/api/slot?terbuka=true');
  return isi.data.map((s) => s.id);
}

test('SCRUM-13 dosen pemilik menyetujui: 200, slot tetap terisi', async () => {
  const [status, isi] = await putuskan({ ...setuju, alasanTolak: 'diabaikan' });
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'disetujui');
  assert.equal(isi.data.alasanTolak, null);
  assert.notEqual(isi.data.diubah, '2026-12-09T09:00:00Z');
  assert.equal(isi.data.dibuat, '2026-12-09T09:00:00Z');
  assert.deepEqual(await slotTerbuka(), [2, 3]);
});

test('SCRUM-13 dosen pemilik menolak: alasan tersimpan dan slot terbuka lagi', async () => {
  const [status, isi] = await putuskan(tolak);
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'ditolak');
  assert.equal(isi.data.alasanTolak, 'Jadwal rapat');
  assert.deepEqual(await slotTerbuka(), [1, 2, 3]);
  const [baru] = await uji.kirim('POST', '/api/bimbingan', {
    slotId: 1,
    mahasiswa: 'Mahasiswa Dua',
    nim: '1111111111',
    topik: 'Bab 2',
  });
  assert.equal(baru, 201);
});

for (const alasan of [null, '', '   ', 5]) {
  test(`SCRUM-13 menolak dengan alasanTolak "${alasan}" ditolak 400`, async () => {
    const [status, isi] = await putuskan({ ...tolak, alasanTolak: alasan });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), ['alasanTolak']);
    assert.equal((await pengajuan()).status, 'diajukan');
  });
}

for (const keputusan of [setuju, tolak]) {
  test(`SCRUM-13 bukan pemilik slot tidak bisa ${keputusan.status}: 403`, async () => {
    for (const dosen of ['Dosen Contoh B', 'dosen contoh a']) {
      assert.equal((await putuskan({ ...keputusan, dosen }))[0], 403, dosen);
    }
    assert.equal((await pengajuan()).status, 'diajukan');
    assert.deepEqual(await slotTerbuka(), [2, 3]);
  });
}

for (const awal of ['disetujui', 'ditolak', 'dibatalkan', 'selesai']) {
  test(`SCRUM-13 pengajuan ${awal} tidak bisa diputuskan lagi: 400`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(awal);
    assert.equal((await putuskan(setuju))[0], 400);
    assert.equal((await putuskan(tolak))[0], 400);
    assert.equal((await pengajuan()).status, awal);
  });
}

test('SCRUM-13 dua keputusan bersamaan: hanya satu yang berlaku', async () => {
  const hasil = await Promise.all([putuskan(setuju), putuskan(tolak)]);
  assert.deepEqual(hasil.map(([status]) => status).sort(), [200, 400]);
});

for (const [field, nilai] of [
  ['status', null],
  ['status', 'diajukan'],
  ['status', 'ngawur'],
  ['status', ['disetujui']],
  ['dosen', null],
  ['dosen', ' '],
]) {
  test(`SCRUM-13 PATCH ${field} = ${JSON.stringify(nilai)} ditolak 400`, async () => {
    const [status, isi] = await putuskan({ ...setuju, [field]: nilai });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), [field]);
  });
}

test('SCRUM-13 id tak ada merespons 404 dan isi bukan objek JSON 400', async () => {
  for (const id of ['99', 'abc', '99999999999999999999']) {
    assert.equal((await putuskan(setuju, id))[0], 404, id);
  }
  assert.equal((await putuskan('bukan json'))[0], 400);
});

test('SCRUM-13 menyetujui slot yang sudah lewat ditolak 409, menolak tetap bisa', async (t) => {
  const lewat = await mulaiUji({ sekarang: () => new Date('2026-12-14T09:00:00+07:00') });
  t.after(() => lewat.tutup());
  const [status, isi] = await lewat.kirim('PATCH', '/api/bimbingan/1', setuju);
  assert.equal(status, 409);
  assert.equal(isi.error, 'Slot sudah lewat');
  assert.equal((await lewat.kirim('PATCH', '/api/bimbingan/1', tolak))[0], 200);
});
