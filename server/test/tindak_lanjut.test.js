import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

// Seed: pengajuan 1 (NIM 0000000000) pada slot 1 milik Dosen Contoh A.
const patch = (isi, id = '1') => uji.kirim('PATCH', `/api/bimbingan/${id}`, isi);

const centang = { nim: '0000000000', butir: 0, selesai: true };

const selesaiDenganButir = () =>
  uji.db.prepare('UPDATE bimbingan SET status = ?, tindakLanjut = ?').run(
    'selesai',
    JSON.stringify([
      { teks: 'Revisi bab 1', selesai: false },
      { teks: 'Kirim daftar pustaka', selesai: false },
    ]),
  );

async function daftarButir() {
  const [, isi] = await uji.kirim('GET', '/api/bimbingan');
  return isi.data[0].tindakLanjut;
}

const tercentang = async () => (await daftarButir()).map((b) => b.selesai);

test('SCRUM-15 dosen menyimpan daftar tindak lanjut saat menyelesaikan', async () => {
  uji.db.exec("UPDATE bimbingan SET status = 'disetujui'");
  const [status, isi] = await patch({
    status: 'selesai',
    dosen: 'Dosen Contoh A',
    catatan: 'Lanjut bab 2',
    tindakLanjut: ['  Revisi bab 1 ', 'Kirim daftar pustaka'],
  });
  assert.equal(status, 200);
  assert.deepEqual(isi.data.tindakLanjut, [
    { teks: 'Revisi bab 1', selesai: false },
    { teks: 'Kirim daftar pustaka', selesai: false },
  ]);
  assert.equal((await daftarButir()).length, 2);
});

for (const daftar of [null, []]) {
  test(`SCRUM-15 selesai dengan tindakLanjut ${JSON.stringify(daftar)} menghasilkan daftar kosong`, async () => {
    uji.db.exec("UPDATE bimbingan SET status = 'disetujui'");
    const [status, isi] = await patch({
      status: 'selesai',
      dosen: 'Dosen Contoh A',
      catatan: 'Cukup',
      tindakLanjut: daftar,
    });
    assert.equal(status, 200);
    assert.deepEqual(isi.data.tindakLanjut, []);
  });
}

for (const salah of ['Revisi', [1], [''], ['ok', '  '], [{ teks: 'x' }]]) {
  test(`SCRUM-15 selesai dengan tindakLanjut ${JSON.stringify(salah)} ditolak 400`, async () => {
    uji.db.exec("UPDATE bimbingan SET status = 'disetujui'");
    const [status, isi] = await patch({
      status: 'selesai',
      dosen: 'Dosen Contoh A',
      catatan: 'Cukup',
      tindakLanjut: salah,
    });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), ['tindakLanjut']);
    assert.equal(uji.db.prepare('SELECT status FROM bimbingan').get().status, 'disetujui');
  });
}

test('SCRUM-15 mahasiswa mencentang satu butir dan tersimpan, lalu bisa dicabut', async () => {
  selesaiDenganButir();
  const [status, isi] = await patch({ ...centang, butir: 1 });
  assert.equal(status, 200);
  assert.deepEqual(isi.data.tindakLanjut.map((b) => b.selesai), [false, true]);
  assert.deepEqual(await tercentang(), [false, true]);

  await patch(centang);
  assert.deepEqual(await tercentang(), [true, true]);
  await patch({ ...centang, butir: 1, selesai: false });
  assert.deepEqual(await tercentang(), [true, false]);
  assert.deepEqual((await daftarButir()).map((b) => b.teks), ['Revisi bab 1', 'Kirim daftar pustaka']);
});

test('SCRUM-15 dosen pemilik slot juga boleh mencentang', async () => {
  selesaiDenganButir();
  assert.equal((await patch({ dosen: 'Dosen Contoh A', butir: 0, selesai: true }))[0], 200);
});

for (const [nama, isi] of [
  ['nim lain', { ...centang, nim: '1111111111' }],
  ['dosen lain', { dosen: 'Dosen Contoh B', butir: 0, selesai: true }],
  ['nim benar tetapi dosen salah', { ...centang, dosen: 'Dosen Contoh B' }],
]) {
  test(`SCRUM-15 ${nama} ditolak 403 dan tidak mengubah apa pun`, async () => {
    selesaiDenganButir();
    assert.equal((await patch(isi))[0], 403);
    assert.deepEqual(await tercentang(), [false, false]);
  });
}

for (const status of ['diajukan', 'disetujui', 'ditolak', 'dibatalkan']) {
  test(`SCRUM-15 mencentang pada pengajuan ${status} ditolak 400`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
    assert.equal((await patch(centang))[0], 400);
  });
}

for (const [field, nilai] of [
  ['butir', -1],
  ['butir', 2],
  ['butir', 99],
  ['butir', '0'],
  ['butir', 0.5],
  ['butir', null],
  ['selesai', 'true'],
  ['selesai', 1],
  ['selesai', null],
]) {
  test(`SCRUM-15 centang dengan ${field} = ${JSON.stringify(nilai)} ditolak 400`, async () => {
    selesaiDenganButir();
    const [status, isi] = await patch({ ...centang, [field]: nilai });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), [field]);
    assert.deepEqual(await tercentang(), [false, false]);
  });
}

test('SCRUM-15 centang tanpa identitas atau dengan identitas kosong ditolak 400', async () => {
  selesaiDenganButir();
  assert.equal((await patch({ butir: 0, selesai: true }))[0], 400);
  assert.equal((await patch({ ...centang, nim: '  ' }))[0], 400);
  assert.equal((await patch({ ...centang, nim: 5 }))[0], 400);
});

test('SCRUM-15 id bimbingan tak ditemukan merespons 404', async () => {
  for (const id of ['99', '99999999999999999999']) {
    assert.equal((await patch(centang, id))[0], 404, id);
  }
});
