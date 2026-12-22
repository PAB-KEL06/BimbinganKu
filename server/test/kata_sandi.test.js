import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const lama = 'bimbingan123';
const baru = 'sandi-baru-99';
const masuk = (password) => uji.kirim('POST', '/api/login', { username: '0000000000', password }, {});
const token = async () => ({ authorization: `Bearer ${(await masuk(lama))[1].data.token}` });
const ganti = (header, isi = { passwordLama: lama, passwordBaru: baru }) =>
  uji.kirim('POST', '/api/password', isi, header);
const statusSlot = async (header) => (await uji.kirim('GET', '/api/slot', null, header))[0];

test('SCRUM-40 ganti kata sandi: sandi baru berlaku, sandi lama dan sesi lain dicabut', async () => {
  const [ini, lain] = [await token(), await token()];
  assert.equal((await ganti(ini))[0], 204);
  assert.equal((await masuk(lama))[0], 401);
  assert.equal((await masuk(baru))[0], 200);
  assert.equal(await statusSlot(ini), 200);
  assert.equal(await statusSlot(lain), 401);
});

for (const [nama, isi, field] of [
  ['sandi lama salah', { passwordLama: 'keliru', passwordBaru: baru }, 'passwordLama'],
  ['sandi lama kosong', { passwordBaru: baru }, 'passwordLama'],
  ['sandi baru 7 karakter', { passwordLama: lama, passwordBaru: '1234567' }, 'passwordBaru'],
  ['sandi baru 129 karakter', { passwordLama: lama, passwordBaru: 'a'.repeat(129) }, 'passwordBaru'],
  ['sandi baru sama dengan lama', { passwordLama: lama, passwordBaru: lama }, 'passwordBaru'],
  ['sandi baru bukan teks', { passwordLama: lama, passwordBaru: 12345678 }, 'passwordBaru'],
]) {
  test(`SCRUM-40 ganti kata sandi ditolak 400: ${nama}`, async () => {
    const [status, hasil] = await ganti(await token(), isi);
    assert.equal(status, 400);
    assert.deepEqual(Object.keys(hasil.detail), [field]);
    assert.equal((await masuk(lama))[0], 200);
  });
}

test('SCRUM-40 ganti kata sandi tanpa token ditolak 401', async () => {
  assert.equal((await ganti({}))[0], 401);
});

test('SCRUM-40 menebak sandi lama 5 kali dikunci 429', async () => {
  const header = await token();
  for (let i = 0; i < 5; i++) assert.equal((await ganti(header, { passwordLama: 'x', passwordBaru: baru }))[0], 400);
  assert.equal((await ganti(header))[0], 429);
});
