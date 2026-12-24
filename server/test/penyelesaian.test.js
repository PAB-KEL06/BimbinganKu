import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

// Seed: pengajuan 1 (NIM 0000000000) berstatus diajukan pada slot 1 milik Dosen Contoh A.
const ubah = (isi) => uji.kirim('PATCH', '/api/bimbingan/1', isi);

const selesai = { status: 'selesai', dosen: 'Dosen Contoh A', catatan: 'Perbaiki rumusan' };
const batal = { status: 'dibatalkan', nim: '0000000000' };

const jadikan = (status) => uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
const statusKini = () => uji.db.prepare('SELECT status FROM bimbingan').get().status;

const ajukanSlot1 = () =>
  uji.kirim('POST', '/api/bimbingan', { slotId: 1, mahasiswa: 'Mahasiswa Dua', nim: '1111111111', topik: 'Bab 2' });

test('SCRUM-14 menyelesaikan menyimpan catatan dan slot tetap terisi', async () => {
  jadikan('disetujui');
  const [status, isi] = await ubah(selesai);
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'selesai');
  assert.equal(isi.data.catatan, 'Perbaiki rumusan');
  assert.equal(isi.data.dosen, 'Dosen Contoh A');
  assert.notEqual(isi.data.diubah, '2026-12-09T09:00:00Z');
  assert.equal((await ajukanSlot1())[0], 409);
});

for (const catatan of [null, '', '  ', 5]) {
  test(`SCRUM-14 menyelesaikan dengan catatan "${catatan}" ditolak 400`, async () => {
    jadikan('disetujui');
    const [status, isi] = await ubah({ ...selesai, catatan });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), ['catatan']);
    assert.equal(statusKini(), 'disetujui');
  });
}

test('SCRUM-14 dosen lain tidak bisa menyelesaikan: 403', async () => {
  jadikan('disetujui');
  assert.equal((await ubah({ ...selesai, dosen: 'Dosen Contoh B' }))[0], 403);
  assert.equal(statusKini(), 'disetujui');
});

test('SCRUM-14 pengaju membatalkan: riwayat tersimpan dan slot terbuka lagi', async () => {
  const [status, isi] = await ubah(batal);
  assert.equal(status, 200);
  assert.equal(isi.data.status, 'dibatalkan');
  const [, daftar] = await uji.kirim('GET', '/api/bimbingan?status=dibatalkan');
  assert.equal(daftar.total, 1);
  assert.equal((await ajukanSlot1())[0], 201);
});

test('SCRUM-14 mahasiswa lain atau dosen tidak bisa membatalkan', async () => {
  assert.equal((await ubah({ ...batal, nim: '1111111111' }))[0], 403);
  const [status] = await ubah({ status: 'dibatalkan', dosen: 'Dosen Contoh A' });
  assert.equal(status, 403);
  assert.equal(statusKini(), 'diajukan');
});

for (const [isi, asal] of [
  [selesai, ['diajukan', 'ditolak', 'dibatalkan', 'selesai']],
  [batal, ['ditolak', 'dibatalkan', 'selesai']],
]) {
  for (const status of asal) {
    test(`SCRUM-14 ${status} tidak bisa menjadi ${isi.status}: 400`, async () => {
      jadikan(status);
      assert.equal((await ubah(isi))[0], 400);
      assert.equal(statusKini(), status);
    });
  }
}

const batalDosen = { status: 'dibatalkan', dosen: 'Dosen Contoh A', alasanBatal: 'Rapat mendadak' };

for (const [oleh, isi] of [
  ['mahasiswa', { ...batal, alasanBatal: 'Sakit' }],
  ['dosen', batalDosen],
]) {
  test(`SCRUM-14 ${oleh} membatalkan bimbingan disetujui: alasan tersimpan dan slot terbuka`, async () => {
    jadikan('disetujui');
    const [status, hasil] = await ubah(isi);
    assert.equal(status, 200);
    assert.equal(hasil.data.status, 'dibatalkan');
    assert.equal(hasil.data.alasanBatal, isi.alasanBatal);
    assert.equal(hasil.data.dibatalkanOleh, oleh);
    assert.equal((await ajukanSlot1())[0], 201);
  });
}

for (const alasanBatal of [undefined, '', '  ', 5]) {
  test(`SCRUM-14 membatalkan bimbingan disetujui dengan alasan "${alasanBatal}" ditolak 400`, async () => {
    jadikan('disetujui');
    const [status, hasil] = await ubah({ ...batalDosen, alasanBatal });
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(hasil.detail), ['alasanBatal']);
    assert.equal(statusKini(), 'disetujui');
  });
}

test('SCRUM-14 bimbingan disetujui tidak bisa dibatalkan setelah jam mulai: 409', async (t) => {
  const lewat = await mulaiUji({ sekarang: () => new Date('2026-12-14T09:00:00+07:00') });
  t.after(() => lewat.tutup());
  lewat.db.prepare("UPDATE bimbingan SET status = 'disetujui'").run();
  const [status] = await lewat.kirim('PATCH', '/api/bimbingan/1', batalDosen);
  assert.equal(status, 409);
});

test('SCRUM-14 pihak lain tidak bisa membatalkan bimbingan disetujui: 403', async () => {
  jadikan('disetujui');
  assert.equal((await ubah({ ...batalDosen, dosen: 'Dosen Contoh B' }))[0], 403);
  assert.equal((await ubah({ ...batal, nim: '1111111111', alasanBatal: 'x' }))[0], 403);
  assert.equal(statusKini(), 'disetujui');
});
