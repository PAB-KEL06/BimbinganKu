// SCRUM-17: kasus batas lintas endpoint. Kasus per tiket ada di berkas tes masing-masing:
//   bentrok slot di batas waktu persis ........ slot.test.js
//   penolakan tanpa alasan ..................... keputusan.test.js
//   pembatalan oleh bukan pemilik .............. penyelesaian.test.js
//   penyelesaian tanpa catatan ................. penyelesaian.test.js
// Berkas ini menambah: matriks perpindahan status, bentrok bersamaan, batas jam dan tanggal,
// bentuk galat docs/kontrak.md Bagian 3, dan satu alur lengkap.
import assert from 'node:assert/strict';
import { afterEach, beforeEach, describe, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const kirim = (...arg) => uji.kirim(...arg);

const slotBaru = (ganti = {}) => ({
  dosen: 'Dosen Contoh C',
  tanggal: '2027-01-04',
  jamMulai: '09.00',
  jamSelesai: '10.00',
  lokasi: 'Lab 3',
  ...ganti,
});

const pengajuan = (slotId, nim) => ({ slotId, mahasiswa: `Mahasiswa ${nim}`, nim, topik: 'Bab 1' });

describe('SCRUM-17 perpindahan status', () => {
  // Seed: pengajuan 1 (NIM 0000000000) pada slot 1 milik Dosen Contoh A.
  const sah = { disetujui: 'diajukan', ditolak: 'diajukan', selesai: 'disetujui', dibatalkan: 'diajukan' };
  const badan = {
    disetujui: { dosen: 'Dosen Contoh A' },
    ditolak: { dosen: 'Dosen Contoh A', alasanTolak: 'Penuh' },
    selesai: { dosen: 'Dosen Contoh A', catatan: 'Baik' },
    dibatalkan: { nim: '0000000000', alasanBatal: 'Sakit' },
  };
  for (const [tujuan, asalSah] of Object.entries(sah)) {
    for (const asal of ['diajukan', 'disetujui', 'ditolak', 'dibatalkan', 'selesai']) {
      const kode = asal === asalSah || (tujuan === 'dibatalkan' && asal === 'disetujui') ? 200 : 400;
      test(`${asal} menjadi ${tujuan} merespons ${kode}`, async () => {
        uji.db.prepare('UPDATE bimbingan SET status = ?').run(asal);
        const [status] = await kirim('PATCH', '/api/bimbingan/1', { status: tujuan, ...badan[tujuan] });
        assert.equal(status, kode);
        assert.equal(uji.db.prepare('SELECT status FROM bimbingan').get().status, kode === 200 ? tujuan : asal);
      });
    }
  }
});

describe('SCRUM-17 slot', () => {
  test('dua pembukaan slot yang bentrok bersamaan: satu 201, satu 409', async () => {
    const hasil = await Promise.all([
      kirim('POST', '/api/slot', slotBaru()),
      kirim('POST', '/api/slot', slotBaru({ jamMulai: '09.30', jamSelesai: '10.30' })),
    ]);
    assert.deepEqual(hasil.map(([status]) => status).sort(), [201, 409]);
    const [, isi] = await kirim('GET', '/api/slot?dosen=Dosen%20Contoh%20C');
    assert.equal(isi.total, 1);
  });

  for (const [nama, ganti, kode] of [
    ['awal hari satu menit', { jamMulai: '00.00', jamSelesai: '00.01' }, 201],
    ['akhir hari satu menit', { jamMulai: '23.58', jamSelesai: '23.59' }, 201],
    ['durasi nol di akhir hari', { jamMulai: '23.59', jamSelesai: '23.59' }, 400],
    ['durasi nol di awal hari', { jamMulai: '00.00', jamSelesai: '00.00' }, 400],
    ['jam 24.00', { jamSelesai: '24.00' }, 400],
    ['menit 60', { jamMulai: '09.60' }, 400],
    ['29 Februari tahun kabisat', { tanggal: '2028-02-29' }, 201],
    ['29 Februari bukan tahun kabisat', { tanggal: '2027-02-29' }, 400],
    ['bulan 13', { tanggal: '2027-13-01' }, 400],
    ['hari 00', { tanggal: '2027-01-00' }, 400],
  ]) {
    test(`POST slot ${nama} merespons ${kode}`, async () => {
      assert.equal((await kirim('POST', '/api/slot', slotBaru(ganti)))[0], kode);
    });
  }
});

describe('SCRUM-17 bentuk galat sesuai kontrak Bagian 3', () => {
  const lama = { status: 'selesai', dosen: 'Dosen Contoh A', catatan: 'Baik' };
  const kasus = [
    ['GET', '/api/tidak-ada', null, 404],
    ['GET', '/api/slot/1', null, 404],
    ['POST', '/api/slot', 'bukan json', 400],
    ['POST', '/api/slot', { dosen: 'Dosen Contoh A', tanggal: '2026-12-14' }, 400],
    ['POST', '/api/slot', { ...slotBaru(), dosen: 'Dosen Contoh A', tanggal: '2026-12-14' }, 409],
    ['PUT', '/api/slot/99', slotBaru(), 404],
    ['DELETE', '/api/slot/99', null, 404],
    ['DELETE', '/api/slot/1', null, 409],
    ['POST', '/api/bimbingan', {}, 400],
    ['POST', '/api/bimbingan', pengajuan(99, '1'), 404],
    ['POST', '/api/bimbingan', pengajuan(1, '1'), 409],
    ['PATCH', '/api/bimbingan/99', lama, 404],
    ['PATCH', '/api/bimbingan/1', lama, 400],
    ['PATCH', '/api/bimbingan/1', { ...lama, dosen: 'Dosen Contoh B' }, 403],
    ['PATCH', '/api/bimbingan/1', { nim: '0000000000', butir: 0, selesai: true }, 400],
  ];
  for (const [metode, jalur, isi, kode] of kasus) {
    test(`${metode} ${jalur} merespons ${kode} berbentuk {error, detail}`, async () => {
      const [status, badan] = await kirim(metode, jalur, isi);
      assert.equal(status, kode);
      assert.deepEqual(Object.keys(badan).sort(), ['detail', 'error']);
      assert.equal(typeof badan.error, 'string');
      assert.notEqual(badan.error, '');
      assert.equal(typeof badan.detail, 'object');
    });
  }
});

test('SCRUM-17 alur lengkap: buka slot, ajukan, setujui, selesai, centang, kesiapan', async () => {
  assert.equal((await kirim('POST', '/api/slot', slotBaru()))[0], 201);
  assert.equal((await kirim('POST', '/api/slot', slotBaru({ jamMulai: '09.59' })))[0], 409);
  assert.equal((await kirim('POST', '/api/slot', slotBaru({ tanggal: '2027-01-11' })))[0], 201);

  assert.equal((await kirim('POST', '/api/bimbingan', pengajuan(4, 'N1')))[0], 201);
  assert.equal((await kirim('POST', '/api/bimbingan', pengajuan(4, 'N2')))[0], 409);
  assert.equal((await kirim('DELETE', '/api/slot/4'))[0], 409);

  const setuju = { status: 'disetujui', dosen: 'Dosen Contoh C' };
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', { ...setuju, dosen: 'Dosen A' }))[0], 403);
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', { status: 'dibatalkan', nim: 'N2' }))[0], 403);
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', setuju))[0], 200);
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', setuju))[0], 400);

  const selesai = { status: 'selesai', dosen: 'Dosen Contoh C' };
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', selesai))[0], 400);
  const [status, isi] = await kirim('PATCH', '/api/bimbingan/2', {
    ...selesai,
    catatan: 'Lanjut bab 2',
    tindakLanjut: ['Revisi', 'Kirim pustaka'],
  });
  assert.equal(status, 200);
  assert.equal(isi.data.tindakLanjut.length, 2);
  assert.equal((await kirim('PATCH', '/api/bimbingan/2', { nim: 'N1', butir: 0, selesai: true }))[0], 200);

  const [st, baru] = await kirim('POST', '/api/bimbingan', pengajuan(5, 'N1'));
  assert.equal(st, 201);
  assert.deepEqual(baru.data.kesiapan, { selesai: 1, total: 2, dariBimbinganId: 2 });

  assert.equal((await kirim('DELETE', '/api/slot/4'))[0], 204);
  const [, daftar] = await kirim('GET', '/api/bimbingan?mahasiswa=Mahasiswa%20N1');
  assert.equal(daftar.total, 2);
});

test('SCRUM-17 ditolak lalu slot dipakai mahasiswa lain, riwayat penolakan tetap ada', async () => {
  const tolak = { status: 'ditolak', dosen: 'Dosen Contoh A', alasanTolak: 'Bentrok rapat' };
  assert.equal((await kirim('PATCH', '/api/bimbingan/1', tolak))[0], 200);
  assert.equal((await kirim('POST', '/api/bimbingan', pengajuan(1, 'N2')))[0], 201);
  assert.equal((await kirim('POST', '/api/bimbingan', pengajuan(1, 'N3')))[0], 409);
  const [, ditolak] = await kirim('GET', '/api/bimbingan?status=ditolak');
  assert.equal(ditolak.data[0].alasanTolak, 'Bentrok rapat');
});

describe('SCRUM-17 batas panjang teks', () => {
  const dosen = 'Dosen Contoh A';
  const nim = '0000000000';
  const panjang = 'a'.repeat(2001);

  test('topik lebih dari 200 huruf ditolak saat mengajukan dan mengubah', async () => {
    const topik = 'a'.repeat(201);
    const [ajukan, isi] = await kirim('POST', '/api/bimbingan', { ...pengajuan(2, '1111111111'), topik });
    assert.equal(ajukan, 400);
    assert.deepEqual(isi.detail, { topik: 'Maksimal 200 huruf' });
    assert.equal((await kirim('PATCH', '/api/bimbingan/1', { nim, topik }))[0], 400);
    assert.equal((await kirim('PATCH', '/api/bimbingan/1', { nim, topik: 'a'.repeat(200) }))[0], 200);
  });

  test('tautan lebih dari 2000 huruf ditolak saat mengajukan dan mengubah', async () => {
    const tautan = (n) => 'https://a.id/'.padEnd(n, 'a');
    const [ajukan, isi] = await kirim('POST', '/api/bimbingan', { ...pengajuan(2, '1111111111'), tautanDokumen: tautan(2001) });
    assert.equal(ajukan, 400);
    assert.deepEqual(isi.detail, { tautanDokumen: 'Maksimal 2000 huruf' });
    assert.equal((await kirim('PATCH', '/api/bimbingan/1', { nim, tautanDokumen: tautan(2001) }))[0], 400);
    assert.equal((await kirim('PATCH', '/api/bimbingan/1', { nim, tautanDokumen: tautan(2000) }))[0], 200);
  });

  test('butir tindak lanjut lebih dari 200 huruf ditolak', async () => {
    const selesai = (butir) =>
      kirim('PATCH', '/api/bimbingan/1', { status: 'selesai', dosen, catatan: 'Oke', tindakLanjut: ['Revisi', butir] });
    assert.equal((await kirim('PATCH', '/api/bimbingan/1', { status: 'disetujui', dosen }))[0], 200);
    const [status, isi] = await selesai('a'.repeat(201));
    assert.equal(status, 400);
    assert.deepEqual(isi.detail, { tindakLanjut: 'Tiap butir maksimal 200 huruf' });
    assert.equal((await selesai('a'.repeat(200)))[0], 200);
  });

  test('catatan dan alasan lebih dari 2000 huruf ditolak', async () => {
    const ubah = async (isi) => (await kirim('PATCH', '/api/bimbingan/1', isi))[0];
    assert.equal(await ubah({ status: 'ditolak', dosen, alasanTolak: panjang }), 400);
    assert.equal(await ubah({ status: 'disetujui', dosen }), 200);
    assert.equal(await ubah({ status: 'dibatalkan', nim, alasanBatal: panjang }), 400);
    assert.equal(await ubah({ status: 'selesai', dosen, catatan: panjang }), 400);
    assert.equal(await ubah({ status: 'selesai', dosen, catatan: 'a'.repeat(2000) }), 200);
  });
});
