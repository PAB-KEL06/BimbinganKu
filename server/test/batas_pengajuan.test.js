import assert from 'node:assert/strict';
import { afterEach, beforeEach, describe, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

// Slot seed: 1 terisi (14 Des), 2 kosong (15 Des 13.00), 3 kosong (16 Des 10.00).
let waktu;
let uji;
beforeEach(async () => {
  waktu = new Date('2026-12-01T00:00:00+07:00');
  uji = await mulaiUji({ sekarang: () => waktu });
});
afterEach(() => uji.tutup());

const ajukan = (slotId, nim = '1111111111') =>
  uji.kirim('POST', '/api/bimbingan', { slotId, mahasiswa: `Mahasiswa ${nim}`, nim, topik: 'Bab 2' });
const jumlah = (nim) => uji.db.prepare('SELECT COUNT(*) AS n FROM bimbingan WHERE nim = ?').get(nim).n;

describe('SCRUM-xxx batas satu pengajuan aktif per mahasiswa', () => {
  test('pengajuan kedua selagi yang pertama aktif ditolak 409 tanpa menyimpan', async () => {
    assert.equal((await ajukan(2))[0], 201);
    const [status, isi] = await ajukan(3);
    assert.equal(status, 409);
    assert.match(isi.error, /pengajuan.*aktif/i);
    assert.equal(jumlah('1111111111'), 1);
    assert.equal(uji.db.prepare('SELECT terisi FROM slot WHERE id = 3').get().terisi, 0);
  });

  test('pengajuan yang sudah disetujui masih dihitung aktif', async () => {
    await ajukan(2);
    uji.db.prepare("UPDATE bimbingan SET status = 'disetujui' WHERE nim = '1111111111'").run();
    assert.equal((await ajukan(3))[0], 409);
  });

  for (const akhir of ['ditolak', 'dibatalkan', 'selesai']) {
    test(`pengajuan ${akhir} tidak lagi menghalangi pengajuan baru`, async () => {
      await ajukan(2);
      uji.db.prepare('UPDATE bimbingan SET status = ? WHERE nim = ?').run(akhir, '1111111111');
      assert.equal((await ajukan(3))[0], 201);
    });
  }

  test('pengajuan aktif yang jadwalnya sudah lewat tidak menghalangi', async () => {
    await ajukan(2);
    waktu = new Date('2026-12-15T14:30:00+07:00');
    assert.equal((await ajukan(3))[0], 201);
  });

  test('mahasiswa lain tidak terpengaruh', async () => {
    await ajukan(2);
    assert.equal((await ajukan(3, '2222222222'))[0], 201);
  });

  test('dua pengajuan bersamaan oleh mahasiswa yang sama: satu 201, satu 409', async () => {
    const hasil = await Promise.all([ajukan(2), ajukan(3)]);
    assert.deepEqual(hasil.map(([status]) => status).sort(), [201, 409]);
    assert.equal(jumlah('1111111111'), 1);
  });

  test('slot terisi tetap dijawab 409 slot terisi, bukan batas pengajuan', async () => {
    await ajukan(2);
    const [status, isi] = await ajukan(2, '2222222222');
    assert.equal(status, 409);
    assert.match(isi.error, /terisi/i);
  });
});
