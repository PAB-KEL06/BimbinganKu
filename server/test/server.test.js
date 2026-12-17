import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
beforeEach(async () => (uji = await mulaiUji()));
afterEach(() => uji.tutup());

test('SCRUM-10 GET / merespons 200 dengan bentuk {"data": ...}', async () => {
  const [status, isi] = await uji.kirim('GET', '/', null, {});
  assert.equal(status, 200);
  assert.deepEqual(Object.keys(isi), ['data']);
});

test('SCRUM-10 rute tak dikenal merespons 404 dengan bentuk {"error", "detail"}', async () => {
  const [status, isi] = await uji.kirim('GET', '/tidak-ada', null, {});
  assert.equal(status, 404);
  assert.deepEqual(isi, { error: 'Rute tidak ditemukan', detail: {} });
});

test('SCRUM-10 jalur /API dan /api/ tidak melewati pemeriksaan token', async () => {
  for (const jalur of ['/API/slot', '/api/slot/', '/Api/bimbingan']) {
    const [status] = await uji.kirim('GET', jalur, null, {});
    assert.notEqual(status, 200, jalur);
  }
});
