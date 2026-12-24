import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const kirim = (...arg) => uji.kirim(...arg);

// Slot seed 2 masih kosong; slot 1 sudah diisi.
const pengajuan = (ganti = {}) => ({
  slotId: 2,
  mahasiswa: 'Mahasiswa Dua',
  nim: '1111111111',
  topik: 'Bab 2',
  tautanDokumen: 'https://docs.example.com/bab2',
  ...ganti,
});

async function daftar(kueri = '') {
  const [status, isi] = await kirim('GET', `/api/bimbingan${kueri}`);
  assert.equal(status, 200);
  assert.equal(isi.total, isi.data.length);
  return isi.data;
}

test('SCRUM-12 POST pada slot tersedia merespons 201 berstatus diajukan', async () => {
  const [status, isi] = await kirim('POST', '/api/bimbingan', pengajuan({ status: 'selesai', catatan: 'curang', id: 99 }));
  assert.equal(status, 201);
  const { dibuat, diubah, ...data } = isi.data;
  assert.equal(dibuat, diubah);
  assert.deepEqual(data, {
    ...pengajuan(),
    id: 2,
    dosen: 'Dosen Contoh A',
    slot: { tanggal: '2026-12-15', jamMulai: '13.00', jamSelesai: '14.00', lokasi: 'https://meet.example.com/bimbingan' },
    status: 'diajukan',
    alasanTolak: null,
    alasanBatal: null,
    dibatalkanOleh: null,
    catatan: null,
    tindakLanjut: [],
    kesiapan: null,
  });
  const [, slot] = await kirim('GET', '/api/slot?terbuka=true');
  assert.deepEqual(slot.data.map((s) => s.id), [3]);
});

test('SCRUM-12 POST pada slot terisi merespons 409 tanpa menyimpan', async () => {
  assert.equal((await kirim('POST', '/api/bimbingan', pengajuan({ slotId: 1 })))[0], 409);
  assert.equal((await daftar()).length, 1);
});

test('SCRUM-12 dua pengajuan bersamaan ke slot sama: satu 201, satu 409', async () => {
  const hasil = await Promise.all([
    kirim('POST', '/api/bimbingan', pengajuan()),
    kirim('POST', '/api/bimbingan', pengajuan({ nim: '2222222222' })),
  ]);
  assert.deepEqual(hasil.map(([status]) => status).sort(), [201, 409]);
  assert.equal(uji.db.prepare('SELECT COUNT(*) AS n FROM bimbingan').get().n, 2);
});

test('SCRUM-12 POST ke slot tak ada atau sudah dihapus merespons 404', async () => {
  await kirim('DELETE', '/api/slot/3');
  for (const slotId of [3, 99, 0, -1]) {
    assert.equal((await kirim('POST', '/api/bimbingan', pengajuan({ slotId })))[0], 404, `${slotId}`);
  }
});

for (const tautan of [null, '', '  ']) {
  test(`SCRUM-12 POST tautanDokumen "${tautan}" diterima sebagai kosong`, async () => {
    const [status, isi] = await kirim('POST', '/api/bimbingan', pengajuan({ tautanDokumen: tautan }));
    assert.equal(status, 201);
    assert.equal(isi.data.tautanDokumen, null);
  });
}

for (const [field, nilai] of [
  ['slotId', null],
  ['slotId', '2'],
  ['slotId', 2.5],
  ['mahasiswa', '  '],
  ['nim', 1111111111],
  ['topik', ''],
  ['tautanDokumen', 5],
  ['tautanDokumen', 'bab2.pdf'],
  ['tautanDokumen', 'javascript:alert(1)'],
  ['tautanDokumen', 'https://'],
  ['tautanDokumen', 'http:docs.example.com'],
]) {
  test(`SCRUM-12 POST ${field} = ${nilai} ditolak 400`, async () => {
    const [status, isi] = await kirim('POST', '/api/bimbingan', pengajuan({ [field]: nilai }));
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), [field]);
    assert.equal((await daftar()).length, 1);
  });
}

test('SCRUM-12 POST isi bukan objek JSON ditolak 400', async () => {
  for (const isi of ['', 'bukan json', '[1]']) {
    assert.equal((await kirim('POST', '/api/bimbingan', isi))[0], 400, isi);
  }
});

test('SCRUM-12 GET /api/bimbingan disaring menurut peran pemanggil dan status', async () => {
  await kirim('POST', '/api/bimbingan', pengajuan({ slotId: 3 }));
  uji.db.exec("UPDATE bimbingan SET status = 'disetujui' WHERE id = 1");

  const id = async (kueri) => (await daftar(kueri)).map((b) => b.id);

  // Pemanggil bawaan helper: dosen jika kueri menyebut dosen, selain itu mahasiswa seed.
  assert.deepEqual(await id(''), [1]);
  assert.deepEqual(await id('?dosen=Dosen%20Contoh%20A'), [1]);
  assert.deepEqual(await id('?dosen=Dosen%20Contoh%20B'), [2]);
  assert.deepEqual(await id('?status=disetujui'), [1]);
  assert.deepEqual(await id('?dosen=Dosen%20Contoh%20B&status=disetujui'), []);
  assert.deepEqual(await id('?dosen=Dosen%20Contoh%20A&status=disetujui'), [1]);
});

test('SCRUM-12 GET tetap memuat riwayat yang slotnya sudah dihapus', async () => {
  uji.db.exec("UPDATE bimbingan SET status = 'selesai'");
  assert.equal((await kirim('DELETE', '/api/slot/1'))[0], 204);
  assert.equal((await daftar())[0].slot.lokasi, 'Ruang Dosen 301');
});

test('SCRUM-12 POST ke slot yang sudah dimulai merespons 409 tanpa menyimpan (WIB)', async () => {
  // Slot 2 seed mulai 15 Des 2026 13.00 WIB; 1 menit sesudahnya sudah lewat.
  const lewat = await mulaiUji({ sekarang: () => new Date('2026-12-15T13:01:00+07:00') });
  try {
    const [status, isi] = await lewat.kirim('POST', '/api/bimbingan', pengajuan());
    assert.equal(status, 409);
    assert.equal(isi.error, 'Slot sudah lewat');
    assert.equal(lewat.db.prepare('SELECT COUNT(*) AS n FROM bimbingan').get().n, 1);
  } finally {
    await lewat.tutup();
  }
});
