import assert from 'node:assert/strict';
import { afterEach, beforeEach, test } from 'node:test';
import { mulaiUji } from './bantuan.js';

let uji;
// Jam tetap setelah slot 1 mulai: bimbingan 1 tidak lagi menjadi pengajuan aktif yang menghalangi POST baru.
beforeEach(async () => (uji = await mulaiUji({ sekarang: () => new Date('2026-12-14T12:00:00+07:00') })));
afterEach(() => uji.tutup());

// Seed: slot 1 (Dosen Contoh A, 2026-12-14 09.00) berisi bimbingan 1 (NIM 0000000000, diajukan);
// slot 2 (A, 2026-12-15 13.00) dan slot 3 (Dosen Contoh B, 2026-12-16 10.00) kosong.
const butir = (selesai, total) => Array.from({ length: total }, (_, i) => ({ teks: `Butir ${i}`, selesai: i < selesai }));

const atur = (id, status, daftar = []) =>
  uji.db.prepare('UPDATE bimbingan SET status = ?, tindakLanjut = ? WHERE id = ?').run(status, JSON.stringify(daftar), id);

/** Slot baru milik dosen, dengan bimbingan berstatus selesai; mengembalikan id bimbingannya. */
function riwayat({ dosen, tanggal, jam = '09.00', nim = '0000000000', status = 'selesai', daftar = butir(0, 1) }) {
  const { lastInsertRowid: slotId } = uji.db
    .prepare("INSERT INTO slot (dosen, nip, tanggal, jamMulai, jamSelesai, lokasi, terisi) VALUES (?1, (SELECT username FROM pengguna WHERE nama = ?1), ?2, ?3, '23.00', 'Lab', 1)")
    .run(dosen, tanggal, jam);
  const { lastInsertRowid } = uji.db
    .prepare(
      "INSERT INTO bimbingan (slotId, mahasiswa, nim, topik, status, tindakLanjut, dibuat, diubah) VALUES (?, 'Mahasiswa Contoh', ?, 'Topik', ?, ?, 'x', 'x')",
    )
    .run(slotId, nim, status, JSON.stringify(daftar));
  return Number(lastInsertRowid);
}

async function kesiapanPengajuanBaru({ slotId = 2, nim = '0000000000' } = {}) {
  const [status, isi] = await uji.kirim('POST', '/api/bimbingan', {
    slotId,
    mahasiswa: 'Mahasiswa Contoh',
    nim,
    topik: 'Bab 3',
  });
  assert.equal(status, 201);
  return isi.data.kesiapan;
}

async function kesiapan(id) {
  const [, isi] = await uji.kirim('GET', '/api/bimbingan');
  return isi.data.find((b) => b.id === id).kesiapan;
}

test('SCRUM-16 bimbingan selesai dengan 3 butir, 2 selesai: kesiapan 2 dari 3', async () => {
  atur(1, 'selesai', butir(2, 3));
  const hasil = { selesai: 2, total: 3, dariBimbinganId: 1 };
  assert.deepEqual(await kesiapanPengajuanBaru(), hasil);
  assert.deepEqual(await kesiapan(2), hasil);
});

test('SCRUM-16 belum pernah selesai: kesiapan null dan pengajuan tetap diterima', async () => {
  assert.equal(await kesiapanPengajuanBaru(), null);
  assert.equal(await kesiapan(1), null);
});

test('SCRUM-16 bimbingan sebelumnya tanpa tindak lanjut: kesiapan null', async () => {
  atur(1, 'selesai', []);
  assert.equal(await kesiapanPengajuanBaru(), null);
});

test('SCRUM-16 hanya bimbingan selesai yang dihitung', async () => {
  for (const status of ['diajukan', 'disetujui', 'ditolak', 'dibatalkan']) {
    atur(1, status, butir(1, 2));
    assert.equal(await kesiapanPengajuanBaru(), null, status);
    uji.db.exec('DELETE FROM bimbingan WHERE id > 1');
    uji.db.exec('UPDATE slot SET terisi = 0 WHERE id = 2');
  }
});

test('SCRUM-16 dosen atau mahasiswa lain tidak dihitung', async () => {
  atur(1, 'selesai', butir(1, 2));
  assert.equal(await kesiapanPengajuanBaru({ slotId: 3 }), null);
  assert.equal(await kesiapanPengajuanBaru({ nim: '1111111111' }), null);
});

test('SCRUM-16 yang terbaru menang, dan tidak jatuh ke yang lebih lama', async () => {
  atur(1, 'selesai', butir(1, 2));
  const baru = riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-15', daftar: butir(3, 4) });
  assert.deepEqual(await kesiapanPengajuanBaru(), { selesai: 3, total: 4, dariBimbinganId: baru });

  riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-15', jam: '11.00', daftar: [] });
  uji.db.prepare('DELETE FROM bimbingan WHERE nim = ? AND status = ?').run('0000000000', 'diajukan');
  uji.db.exec('UPDATE slot SET terisi = 0 WHERE id = 2');
  assert.equal(await kesiapanPengajuanBaru(), null);
});

test('SCRUM-16 bimbingan selesai di slot yang lebih akhir tidak dihitung', async () => {
  riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-20' });
  assert.equal(await kesiapanPengajuanBaru(), null);
});

test('SCRUM-16 riwayat menghitung terhadap bimbingan sebelumnya masing-masing', async () => {
  atur(1, 'selesai', butir(1, 2));
  const kedua = riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-15', daftar: butir(0, 3) });
  const ketiga = riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-16' });
  assert.equal(await kesiapan(1), null);
  assert.deepEqual(await kesiapan(kedua), { selesai: 1, total: 2, dariBimbinganId: 1 });
  assert.deepEqual(await kesiapan(ketiga), { selesai: 0, total: 3, dariBimbinganId: kedua });
});

test('SCRUM-16 dihitung ulang setiap dibaca: centang langsung terlihat', async () => {
  atur(1, 'selesai', butir(0, 2));
  const baru = riwayat({ dosen: 'Dosen Contoh A', tanggal: '2026-12-21', status: 'diajukan' });
  assert.equal((await kesiapan(baru)).selesai, 0);
  const [status] = await uji.kirim('PATCH', '/api/bimbingan/1', { nim: '0000000000', butir: 1, selesai: true });
  assert.equal(status, 200);
  assert.deepEqual(await kesiapan(baru), { selesai: 1, total: 2, dariBimbinganId: 1 });
});
