import assert from 'node:assert/strict';
import { afterEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
afterEach(() => uji.tutup());

const masuk = (username, password, ip) =>
  uji.kirim('POST', '/api/login', { username, password }, ip ? { 'x-real-ip': ip } : {});

async function gagalkan(jumlah, ip) {
  // Username berbeda-beda agar yang teruji batas per IP, bukan batas per username.
  for (let i = 0; i < jumlah; i++) assert.equal((await masuk(`tebakan-${i}`, 'salah', ip ?? `10.0.0.${i}`))[0], 401);
}

test('SCRUM-40 satu IP dikunci 429 setelah batas gagal, IP lain tetap bisa masuk', async () => {
  uji = await mulaiUji({ kepalaIp: 'x-real-ip', batasGagalIp: 4 });
  await gagalkan(4, '203.0.113.1');
  assert.equal((await masuk('0000000000', 'bimbingan123', '203.0.113.1'))[0], 429);
  assert.equal((await masuk('0000000000', 'bimbingan123', '203.0.113.2'))[0], 200);
});

test('SCRUM-40 login berhasil tidak mengosongkan hitungan gagal IP', async () => {
  uji = await mulaiUji({ kepalaIp: 'x-real-ip', batasGagalIp: 4 });
  await gagalkan(3, '203.0.113.1');
  assert.equal((await masuk('0000000000', 'bimbingan123', '203.0.113.1'))[0], 200);
  assert.equal((await masuk('tebakan-lain', 'salah', '203.0.113.1'))[0], 401);
  assert.equal((await masuk('0000000000', 'bimbingan123', '203.0.113.1'))[0], 429);
});

test('SCRUM-40 tanpa kepalaIp, header X-Real-IP palsu tidak bisa menghindari batas', async () => {
  uji = await mulaiUji({ batasGagalIp: 4 });
  await gagalkan(4);
  assert.equal((await masuk('0000000000', 'bimbingan123', '10.9.9.9'))[0], 429);
});
