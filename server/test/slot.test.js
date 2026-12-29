import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const kirim = (...arg) => uji.kirim(...arg);

async function idSlot(kueri = '') {
  const [, isi] = await kirim('GET', `/api/slot${kueri}`);
  return isi.data.map((slot) => slot.id);
}

const slotBaru = (ganti = {}) => ({
  dosen: 'Dosen Contoh A',
  tanggal: '2026-12-14',
  jamMulai: '10.00',
  jamSelesai: '11.00',
  lokasi: 'Ruang Dosen 301',
  ...ganti,
});

test('SCRUM-11 GET /api/slot mengembalikan daftar dengan total dan terisi bool', async () => {
  const [status, isi] = await kirim('GET', '/api/slot');
  assert.equal(status, 200);
  assert.equal(isi.total, 3);
  assert.deepEqual(isi.data[0], {
    id: 1,
    dosen: 'Dosen Contoh A',
    tanggal: '2026-12-14',
    jamMulai: '09.00',
    jamSelesai: '10.00',
    lokasi: 'Ruang Dosen 301',
    terisi: true,
  });
});

test('SCRUM-11 GET /api/slot disaring menurut dosen dan terbuka', async () => {
  assert.deepEqual(await idSlot('?dosen=Dosen%20Contoh%20A'), [1, 2]);
  assert.deepEqual(await idSlot('?terbuka=true'), [2, 3]);
  assert.deepEqual(await idSlot('?dosen=Dosen%20Contoh%20A&terbuka=true'), [2]);
  assert.deepEqual(await idSlot('?dosen=&terbuka='), [1, 2, 3]);
});

test('SCRUM-11 POST data valid merespons 201 dan slot tersimpan', async () => {
  const [status, isi] = await kirim('POST', '/api/slot', slotBaru({ terisi: true, id: 99 }));
  assert.equal(status, 201);
  assert.deepEqual(isi.data, { ...slotBaru(), id: 4, terisi: false });
  assert.ok((await idSlot()).includes(4));
});

// Slot seed 1: Dosen Contoh A, 2026-12-14, 09.00 sampai 10.00.
for (const [nama, mulai, selesai] of [
  ['sama persis', '09.00', '10.00'],
  ['menimpa awal', '08.30', '09.30'],
  ['menimpa akhir', '09.59', '10.30'],
  ['di dalam', '09.15', '09.45'],
  ['melingkupi', '08.00', '11.00'],
]) {
  test(`SCRUM-11 POST bentrok (${nama}) merespons 409 tanpa menyimpan`, async () => {
    const [status, isi] = await kirim('POST', '/api/slot', slotBaru({ jamMulai: mulai, jamSelesai: selesai }));
    assert.equal(status, 409);
    assert.ok(isi.error);
    assert.deepEqual(await idSlot(), [1, 2, 3]);
  });
}

for (const [nama, ganti] of [
  ['bersambung sesudah', {}],
  ['bersambung sebelum', { jamMulai: '08.00', jamSelesai: '09.00' }],
  ['dosen lain', { dosen: 'Dosen Contoh B', jamMulai: '09.00', jamSelesai: '10.00' }],
  ['tanggal lain', { tanggal: '2026-12-17', jamMulai: '09.00', jamSelesai: '10.00' }],
]) {
  test(`SCRUM-11 POST tidak bentrok (${nama}) merespons 201`, async () => {
    assert.equal((await kirim('POST', '/api/slot', slotBaru(ganti)))[0], 201);
  });
}

for (const [field, nilai] of [
  ['dosen', null],
  ['dosen', '   '],
  ['lokasi', 5],
  ['tanggal', '14-12-2026'],
  ['tanggal', '2026-02-30'],
  ['jamMulai', '9.00'],
  ['jamMulai', '24.00'],
  ['jamSelesai', '10:30'],
  ['jamSelesai', '10.00'],
  ['jamSelesai', '09.00'],
]) {
  test(`SCRUM-11 POST ${field} = ${nilai} ditolak 400`, async () => {
    const [status, isi] = await kirim('POST', '/api/slot', slotBaru({ [field]: nilai }));
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(isi.detail), [field]);
  });
}

test('SCRUM-11 POST isi bukan objek JSON ditolak 400', async () => {
  for (const isi of ['', 'bukan json', '[1]', 'null']) {
    assert.equal((await kirim('POST', '/api/slot', isi))[0], 400, isi);
  }
});

test('SCRUM-11 PUT mengubah slot; jam yang menimpa dirinya sendiri bukan bentrok', async () => {
  const ubah = slotBaru({ tanggal: '2026-12-15', jamMulai: '13.30', jamSelesai: '14.30', lokasi: 'Lab 1' });
  const [status, isi] = await kirim('PUT', '/api/slot/2', ubah);
  assert.equal(status, 200);
  assert.deepEqual(isi.data, { ...ubah, id: 2, terisi: false });
});

test('SCRUM-11 PUT slot yang punya pengajuan aktif merespons 409 dan data tidak berubah', async () => {
  const [status] = await kirim('PUT', '/api/slot/1', slotBaru({ jamMulai: '09.30', jamSelesai: '10.30' }));
  assert.equal(status, 409);
  const [, isi] = await kirim('GET', '/api/slot');
  assert.equal(isi.data[0].jamMulai, '09.00');
});

test('SCRUM-11 PUT slot yang punya bimbingan selesai merespons 409 agar riwayat tidak berubah', async () => {
  const [, dibuat] = await kirim('POST', '/api/slot', slotBaru({ tanggal: '2026-12-20' }));
  uji.db
    .prepare(
      "INSERT INTO bimbingan (slotId, mahasiswa, nim, topik, status, dibuat, diubah) VALUES (?, 'M', '1', 'T', 'selesai', 'x', 'x')",
    )
    .run(dibuat.data.id);
  const [status] = await kirim('PUT', `/api/slot/${dibuat.data.id}`, slotBaru({ tanggal: '2026-12-21' }));
  assert.equal(status, 409);
  const [, isi] = await kirim('GET', '/api/slot');
  assert.equal(isi.data.find((s) => s.id === dibuat.data.id).tanggal, '2026-12-20');
});

for (const status of ['ditolak', 'dibatalkan']) {
  test(`SCRUM-11 PUT slot berriwayat ${status} merespons 409, jadwal di riwayat tidak berubah`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
    uji.db.prepare('UPDATE slot SET terisi = 0 WHERE id = 1').run();
    assert.equal((await kirim('PUT', '/api/slot/1', slotBaru({ tanggal: '2026-12-21', lokasi: 'Lain' })))[0], 409);
    const [, isi] = await kirim('GET', '/api/bimbingan');
    assert.equal(isi.data[0].slot.tanggal, '2026-12-14');
    assert.equal(isi.data[0].slot.lokasi, 'Ruang Dosen 301');
  });
}

test('SCRUM-12 nama dosen tetap ada di riwayat setelah slotnya dihapus', async () => {
  uji.db.prepare("UPDATE bimbingan SET status = 'selesai'").run();
  assert.equal((await kirim('DELETE', '/api/slot/1'))[0], 204);
  const [, isi] = await kirim('GET', '/api/bimbingan');
  assert.equal(isi.data[0].dosen, 'Dosen Contoh A');
});

test('SCRUM-11 PUT slot terkunci oleh dosen lain merespons 403, bukan 409', async () => {
  const [status] = await kirim('PUT', '/api/slot/1', slotBaru({ dosen: 'Dosen Contoh B' }));
  assert.equal(status, 403);
});

test('SCRUM-11 PUT bentrok dengan slot lain dosen yang sama merespons 409', async () => {
  const [status] = await kirim('PUT', '/api/slot/2', slotBaru({ jamMulai: '09.00', jamSelesai: '10.00' }));
  assert.equal(status, 409);
  const [, isi] = await kirim('GET', '/api/slot');
  assert.equal(isi.data[1].tanggal, '2026-12-15');
});

test('SCRUM-11 PUT id tak dikenal 404 dan data tidak valid 400', async () => {
  for (const id of ['99', 'abc', '99999999999999999999']) {
    assert.equal((await kirim('PUT', `/api/slot/${id}`, slotBaru()))[0], 404, id);
  }
  assert.equal((await kirim('PUT', '/api/slot/2', slotBaru({ dosen: '' })))[0], 400);
});

test('SCRUM-11 DELETE slot tanpa pengajuan merespons 204 tanpa isi', async () => {
  assert.deepEqual(await kirim('DELETE', '/api/slot/2'), [204, null]);
  assert.deepEqual(await idSlot(), [1, 3]);
  assert.equal((await kirim('DELETE', '/api/slot/2'))[0], 404);
  assert.equal((await kirim('PUT', '/api/slot/2', slotBaru()))[0], 404);
});

test('SCRUM-11 waktu slot yang sudah dihapus bisa dibuka lagi', async () => {
  await kirim('DELETE', '/api/slot/2');
  const sama = slotBaru({ tanggal: '2026-12-15', jamMulai: '13.00', jamSelesai: '14.00' });
  assert.equal((await kirim('POST', '/api/slot', sama))[0], 201);
});

for (const status of ['diajukan', 'disetujui']) {
  test(`SCRUM-11 DELETE slot dengan pengajuan ${status} merespons 409`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
    assert.equal((await kirim('DELETE', '/api/slot/1'))[0], 409);
    assert.ok((await idSlot()).includes(1));
  });
}

for (const status of ['ditolak', 'dibatalkan', 'selesai']) {
  test(`SCRUM-11 DELETE slot berriwayat ${status} merespons 204, riwayat tetap ada`, async () => {
    uji.db.prepare('UPDATE bimbingan SET status = ?').run(status);
    assert.equal((await kirim('DELETE', '/api/slot/1'))[0], 204);
    assert.deepEqual(await idSlot(), [2, 3]);
    assert.equal(uji.db.prepare('SELECT 1 FROM bimbingan WHERE slotId = 1').all().length, 1);
  });
}

test('SCRUM-11 DELETE id tak dikenal merespons 404', async () => {
  assert.equal((await kirim('DELETE', '/api/slot/99'))[0], 404);
  for (const id of ['abc', '0x2', '+2', '%202']) {
    assert.equal((await kirim('DELETE', `/api/slot/${id}`))[0], 404, id);
  }
  assert.deepEqual(await idSlot(), [1, 2, 3]);
});

test('SCRUM-11 membuka slot yang jam mulainya sudah lewat ditolak 409', async () => {
  // Jam uji: 1 Des 2026 00.00 WIB.
  const [status, isi] = await kirim('POST', '/api/slot', slotBaru({ tanggal: '2026-11-30' }));
  assert.equal(status, 409);
  assert.equal(isi.error, 'Slot sudah lewat');
  assert.deepEqual(await idSlot(), [1, 2, 3]);
});

test('SCRUM-30 slot yang sudah mulai boleh ganti lokasi tetapi tidak boleh pindah ke waktu lampau', async (t) => {
  const siang = await mulaiUji({ sekarang: () => new Date('2026-12-15T13:30:00+07:00') });
  t.after(() => siang.tutup());
  const [, daftar] = await siang.kirim('GET', '/api/slot');
  const { id, terisi, ...lama } = daftar.data.find((slot) => slot.id === 2);
  const [boleh, isi] = await siang.kirim('PUT', '/api/slot/2', { ...lama, lokasi: 'Ruang Pengganti' });
  assert.equal(boleh, 200);
  assert.equal(isi.data.lokasi, 'Ruang Pengganti');
  const [tolak] = await siang.kirim('PUT', '/api/slot/2', { ...lama, tanggal: '2026-12-14' });
  assert.equal(tolak, 409);
});

test('SCRUM-11 lokasi lebih dari 200 huruf ditolak 400', async () => {
  assert.equal((await kirim('POST', '/api/slot', slotBaru({ lokasi: 'a'.repeat(200) })))[0], 201);
  const [status, isi] = await kirim('POST', '/api/slot', slotBaru({ jamMulai: '14.00', jamSelesai: '15.00', lokasi: 'a'.repeat(201) }));
  assert.equal(status, 400);
  assert.deepEqual(isi.detail, { lokasi: 'Maksimal 200 huruf' });
});

test('SCRUM-40 NIP dosen tidak ikut di respons slot', async () => {
  const [, isi] = await uji.kirim('GET', '/api/slot');
  assert.ok(isi.data.length > 0);
  assert.ok(isi.data.every((s) => !Object.hasOwn(s, 'nip')));
});
