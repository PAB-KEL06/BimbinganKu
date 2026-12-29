import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { selaraskanAkun } from '../src/akun.js';
import { mulaiUji } from './bantuan.js';

const mhs = { username: '4522210001', nama: 'Mahasiswa Uji', peran: 'mahasiswa', password: 'sandi-uji-1' };
const dosen = { username: '198001012005011001', nama: 'Dosen Baru', peran: 'dosen', password: 'sandi-uji-2' };

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const masuk = (username, password) => uji.kirim('POST', '/api/login', { username, password }, {});
const statusToken = async (token) => (await uji.kirim('GET', '/api/slot', null, { authorization: `Bearer ${token}` }))[0];

test('SCRUM-40 hanya akun di daftar yang bisa masuk; akun demo dan sesinya hilang', async () => {
  const [, demo] = await masuk('0000000000', 'bimbingan123');
  selaraskanAkun(uji.db, [mhs, dosen]);

  assert.equal((await masuk(mhs.username, mhs.password))[0], 200);
  assert.equal((await masuk(dosen.username, dosen.password))[0], 200);
  assert.equal((await masuk('0000000000', 'bimbingan123'))[0], 401);
  assert.equal((await masuk('198101012006011002', 'bimbingan123'))[0], 401);
  assert.equal((await masuk(dosen.username, 'bimbingan123'))[0], 401);
  assert.equal(await statusToken(demo.data.token), 401);
});

test('SCRUM-40 menyalakan ulang dengan daftar sama mempertahankan sesi dan data', async () => {
  selaraskanAkun(uji.db, [mhs, dosen]);
  const [, isi] = await masuk(mhs.username, mhs.password);
  const slot = uji.db.prepare('SELECT COUNT(*) AS n FROM slot').get().n;
  selaraskanAkun(uji.db, [mhs, dosen]);
  assert.equal(await statusToken(isi.data.token), 200);
  assert.equal(uji.db.prepare('SELECT COUNT(*) AS n FROM slot').get().n, slot);
  assert.equal(uji.db.prepare('SELECT COUNT(*) AS n FROM pengguna').get().n, 2);
});

test('SCRUM-40 mengganti kata sandi mencabut sesi lama akun itu saja', async () => {
  selaraskanAkun(uji.db, [mhs, dosen]);
  const [, a] = await masuk(mhs.username, mhs.password);
  const [, b] = await masuk(dosen.username, dosen.password);
  selaraskanAkun(uji.db, [{ ...mhs, password: 'sandi-uji-9' }, dosen]);
  assert.equal(await statusToken(a.data.token), 401);
  assert.equal(await statusToken(b.data.token), 200);
  assert.equal((await masuk(mhs.username, mhs.password))[0], 401);
  assert.equal((await masuk(mhs.username, 'sandi-uji-9'))[0], 200);
});

test('SCRUM-40 mengganti nama tidak memutus slot dosen dan pengajuan mahasiswa', () => {
  const nim = uji.db.prepare('SELECT nim FROM bimbingan').get().nim;
  const jumlah = uji.db.prepare("SELECT COUNT(*) AS n FROM slot WHERE dosen = 'Dosen Contoh A'").get().n;
  assert.ok(jumlah > 0);
  selaraskanAkun(uji.db, [{ ...mhs, username: nim }, dosen]);
  assert.equal(uji.db.prepare('SELECT COUNT(*) AS n FROM slot WHERE dosen = ?').get(dosen.nama).n, jumlah);
  assert.equal(uji.db.prepare('SELECT mahasiswa FROM bimbingan').get().mahasiswa, mhs.nama);
});

const dosenB = { username: '198101012006011002', nama: 'Dosen Lain', peran: 'dosen', password: 'sandi-uji-3' };
const pemilikSlot = () =>
  Object.fromEntries(uji.db.prepare('SELECT id, dosen FROM slot').all().map((s) => [s.id, s.dosen]));

test('SCRUM-40 mengganti nama dosen mencabut sesinya saja, karena aplikasi mengirim nama lama', async () => {
  selaraskanAkun(uji.db, [mhs, dosen, dosenB]);
  const [, a] = await masuk(dosen.username, dosen.password);
  const [, b] = await masuk(dosenB.username, dosenB.password);
  const [, m] = await masuk(mhs.username, mhs.password);
  selaraskanAkun(uji.db, [{ ...mhs, nama: 'Mahasiswa Baru' }, { ...dosen, nama: 'Dosen Baru, M.Kom.' }, dosenB]);
  assert.equal(await statusToken(a.data.token), 401);
  assert.equal(await statusToken(b.data.token), 200);
  assert.equal(await statusToken(m.data.token), 200);
});

test('SCRUM-40 mengganti peran akun mencabut sesinya', async () => {
  selaraskanAkun(uji.db, [mhs, dosen]);
  const [, isi] = await masuk(mhs.username, mhs.password);
  selaraskanAkun(uji.db, [{ ...mhs, peran: 'dosen' }, dosen]);
  assert.equal(await statusToken(isi.data.token), 401);
});

test('SCRUM-40 menukar nama dua dosen berhasil dan slot tetap ikut akunnya', () => {
  selaraskanAkun(uji.db, [dosen, dosenB]);
  assert.deepEqual(pemilikSlot(), { 1: dosen.nama, 2: dosen.nama, 3: dosenB.nama });
  selaraskanAkun(uji.db, [{ ...dosen, nama: dosenB.nama }, { ...dosenB, nama: dosen.nama }]);
  assert.deepEqual(pemilikSlot(), { 1: dosenB.nama, 2: dosenB.nama, 3: dosen.nama });
});

test('SCRUM-40 nama lama dosen boleh langsung dipakai akun dosen baru', () => {
  selaraskanAkun(uji.db, [dosen]);
  const baru = { ...dosenB, username: '199001012015011003', nama: dosen.nama };
  selaraskanAkun(uji.db, [baru, { ...dosen, nama: 'Dosen Baru, M.Kom.' }]);
  assert.equal(pemilikSlot()[1], 'Dosen Baru, M.Kom.');
});
