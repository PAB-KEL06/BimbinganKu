import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { buatSesi } from '../src/autentikasi.js';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

// Seed: pengajuan 1 (NIM 0000000000) berstatus diajukan pada slot 1 milik Dosen Contoh A.
const ubah = (isi, id = 1) => uji.kirim('PATCH', `/api/bimbingan/${id}`, { nim: '0000000000', ...isi });
const baris = () => uji.db.prepare('SELECT * FROM bimbingan WHERE id = 1').get();

test('SCRUM-xxx pengaju mengubah topik; status, slot, dan tautan tidak berubah', async () => {
  const sebelum = baris();
  const [status, isi] = await ubah({ topik: '  Revisi Bab 4  ' });
  assert.equal(status, 200);
  assert.equal(isi.data.topik, 'Revisi Bab 4');
  assert.equal(isi.data.status, 'diajukan');
  assert.equal(isi.data.tautanDokumen, sebelum.tautanDokumen);
  assert.equal(baris().slotId, sebelum.slotId);
  assert.notEqual(baris().diubah, sebelum.diubah);
});

test('SCRUM-xxx pengaju mengubah atau menghapus tautan dokumen', async () => {
  const [, isi] = await ubah({ tautanDokumen: ' https://drive.example.com/baru ' });
  assert.equal(isi.data.tautanDokumen, 'https://drive.example.com/baru');
  for (const kosong of [null, '', '  ']) {
    const [status, hasil] = await ubah({ tautanDokumen: kosong });
    assert.equal(status, 200);
    assert.equal(hasil.data.tautanDokumen, null);
  }
});

for (const [nama, isi, field] of [
  ['topik kosong', { topik: '  ' }, 'topik'],
  ['topik bukan teks', { topik: 5 }, 'topik'],
  ['tautan javascript:', { tautanDokumen: 'javascript:alert(1)' }, 'tautanDokumen'],
]) {
  test(`SCRUM-xxx ${nama} ditolak 400 dan data tidak berubah`, async () => {
    const sebelum = baris();
    const [status, hasil] = await ubah(isi);
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(hasil.detail), [field]);
    assert.deepEqual(baris(), sebelum);
  });
}

for (const asal of ['disetujui', 'ditolak', 'dibatalkan', 'selesai']) {
  test(`SCRUM-xxx pengajuan berstatus ${asal} tidak bisa diubah: 400`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(asal);
    const sebelum = baris();
    assert.equal((await ubah({ topik: 'Baru' }))[0], 400);
    assert.deepEqual(baris(), sebelum);
  });
}

test('SCRUM-xxx mahasiswa lain dan dosen tidak bisa mengubah pengajuan: 403', async () => {
  const sebelum = baris();
  assert.equal((await ubah({ topik: 'Baru', nim: '1111111111' }))[0], 403);
  const dosen = { authorization: `Bearer ${buatSesi(uji.db, 2).token}` };
  assert.equal((await uji.kirim('PATCH', '/api/bimbingan/1', { nim: '0000000000', topik: 'Baru' }, dosen))[0], 403);
  const mahasiswaLain = { authorization: `Bearer ${buatSesi(uji.db, 1).token}` };
  assert.equal((await uji.kirim('PATCH', '/api/bimbingan/1', { nim: '1111111111', topik: 'Baru' }, mahasiswaLain))[0], 403);
  assert.deepEqual(baris(), sebelum);
});

test('SCRUM-xxx tanpa nim ditolak 400 dan pengajuan tidak ditemukan 404', async () => {
  assert.equal((await uji.kirim('PATCH', '/api/bimbingan/1', { topik: 'Baru' }))[0], 400);
  assert.equal((await ubah({ topik: 'Baru' }, 999))[0], 404);
});
