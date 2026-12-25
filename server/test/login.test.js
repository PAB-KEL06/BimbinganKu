import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { buatHash, buatSesi, cocokHash, turunkanKunci } from '../src/autentikasi.js';
import { mulaiUji } from './bantuan.js';

const sandiDemo = 'bimbingan123';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

const masuk = (isi) => uji.kirim('POST', '/api/login', isi, {});

async function statusDengan(header, jalur = '/api/slot') {
  const [status] = await uji.kirim('GET', jalur, null, header);
  return status;
}

test('SCRUM-40 kredensial benar mengembalikan token dan data pengguna', async () => {
  const [status, isi] = await masuk({ username: '0000000000', password: sandiDemo });
  assert.equal(status, 200);
  assert.equal(typeof isi.data.token, 'string');
  assert.ok(isi.data.token.length >= 40);
  assert.ok(new Date(isi.data.kedaluwarsa) > new Date());
  assert.deepEqual(isi.data.pengguna, { username: '0000000000', nama: 'Mahasiswa Contoh', peran: 'mahasiswa' });
});

test('SCRUM-40 token hasil login diterima di /api/slot dan /api/bimbingan', async () => {
  const [, isi] = await masuk({ username: '198001012005011001', password: sandiDemo });
  const header = { authorization: `Bearer ${isi.data.token}` };
  assert.equal(await statusDengan(header), 200);
  assert.equal(await statusDengan(header, '/api/bimbingan'), 200);
  assert.equal(await statusDengan({ authorization: `bearer ${isi.data.token}` }), 200);
});

test('SCRUM-40 password salah atau username tak dikenal ditolak 401 dengan pesan sama', async () => {
  const [s1, salah] = await masuk({ username: '0000000000', password: 'keliru' });
  const [s2, takAda] = await masuk({ username: 'tidak-ada', password: sandiDemo });
  assert.deepEqual([s1, s2], [401, 401]);
  assert.equal(salah.error, 'NIM/NIP atau kata sandi salah');
  assert.deepEqual(takAda, salah);
});

test('SCRUM-40 isi login tidak lengkap ditolak 400', async () => {
  for (const isi of ['bukan json', [], { username: '0000000000' }, { username: ' ', password: 'x' }, { username: 1, password: 2 }]) {
    const [status] = await masuk(isi);
    assert.equal(status, 400, JSON.stringify(isi));
  }
});

test('SCRUM-40 /api/slot dan /api/bimbingan tanpa token valid ditolak 401', async () => {
  for (const jalur of ['/api/slot', '/api/bimbingan', '/api/slot/1']) {
    assert.equal(await statusDengan({}, jalur), 401, jalur);
    assert.equal(await statusDengan({ authorization: 'Bearer palsu' }, jalur), 401, jalur);
  }
  const [status, isi] = await uji.kirim('POST', '/api/bimbingan', { slotId: 2 }, {});
  assert.equal(status, 401);
  assert.equal(isi.error, 'Token tidak valid atau kedaluwarsa');
});

test('SCRUM-40 token kedaluwarsa ditolak 401', async () => {
  const { token } = buatSesi(uji.db, 1);
  uji.db.prepare('UPDATE sesi SET kedaluwarsa = ?').run('2000-01-01T00:00:00.000Z');
  assert.equal(await statusDengan({ authorization: `Bearer ${token}` }), 401);
});

test('SCRUM-40 login menghapus sesi yang sudah kedaluwarsa', async () => {
  buatSesi(uji.db, 1);
  uji.db.prepare('UPDATE sesi SET kedaluwarsa = ?').run('2000-01-01T00:00:00.000Z');
  await masuk({ username: '0000000000', password: sandiDemo });
  const sisa = uji.db.prepare('SELECT kedaluwarsa FROM sesi').all();
  assert.equal(sisa.length, 1);
  assert.notEqual(sisa[0].kedaluwarsa, '2000-01-01T00:00:00.000Z');
});

test('SCRUM-40 rute di luar /api tetap terbuka', async () => {
  assert.equal(await statusDengan({}, '/'), 200);
});

test('SCRUM-40 password disimpan sebagai hash, bukan teks polos', () => {
  const hash = uji.db.prepare('SELECT hashPassword FROM pengguna').all().map((b) => b.hashPassword);
  assert.ok(hash.length > 0);
  for (const h of hash) {
    assert.ok(h.startsWith('pbkdf2-sha256$'));
    assert.ok(!h.includes(sandiDemo));
    assert.ok(cocokHash(sandiDemo, h));
  }
});

test('SCRUM-40 buatHash memakai salt acak dan cocokHash menolak sandi lain', () => {
  const a = buatHash('rahasia');
  assert.notEqual(a, buatHash('rahasia'));
  assert.ok(cocokHash('rahasia', a));
  assert.ok(!cocokHash('Rahasia', a));
  assert.ok(!cocokHash('rahasia', 'rusak'));
  assert.ok(!cocokHash('rahasia', 'pbkdf2-sha256$0$AAAA$AAAA'));
  assert.ok(!cocokHash('rahasia', 'pbkdf2-sha256$1$bukan base64$AAAA'));
});

test('SCRUM-40 PBKDF2-HMAC-SHA256 sesuai vektor uji RFC 7914', () => {
  const hasil = turunkanKunci(Buffer.from('passwd'), Buffer.from('salt'), 1);
  assert.equal(hasil.toString('hex'), '55ac046e56e3089fec1691c22544b605f94185216dde0465e68b9d57c20dacbc');
});

test('SCRUM-40 POST /api/logout mencabut token di server: 204 lalu token ditolak 401', async () => {
  const [, isi] = await masuk({ username: '0000000000', password: sandiDemo });
  const header = { authorization: `Bearer ${isi.data.token}` };
  assert.equal(await statusDengan(header), 200);
  assert.equal((await uji.kirim('POST', '/api/logout', null, header))[0], 204);
  assert.equal(await statusDengan(header), 401);
  assert.equal(uji.db.prepare('SELECT COUNT(*) AS n FROM sesi').get().n, 0);
});

test('SCRUM-40 logout hanya mencabut sesi pemanggil dan butuh token', async () => {
  const [, a] = await masuk({ username: '0000000000', password: sandiDemo });
  const [, b] = await masuk({ username: '198001012005011001', password: sandiDemo });
  assert.equal((await uji.kirim('POST', '/api/logout', null, {}))[0], 401);
  await uji.kirim('POST', '/api/logout', null, { authorization: `Bearer ${a.data.token}` });
  assert.equal(await statusDengan({ authorization: `Bearer ${b.data.token}` }), 200);
});
