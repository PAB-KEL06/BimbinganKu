import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

test('SCRUM-xxx ganti kata sandi bukan bagian aplikasi: POST /api/password tidak ada (404)', async () => {
  const masuk = await uji.kirim('POST', '/api/login', { username: '0000000000', password: 'bimbingan123' }, {});
  const header = { authorization: `Bearer ${masuk[1].data.token}` };
  const [status] = await uji.kirim('POST', '/api/password', { passwordLama: 'bimbingan123', passwordBaru: 'sandi-baru-99' }, header);
  assert.equal(status, 404);
  // Sandi tidak berubah: login dengan sandi lama tetap berhasil.
  assert.equal((await uji.kirim('POST', '/api/login', { username: '0000000000', password: 'bimbingan123' }, {}))[0], 200);
});
