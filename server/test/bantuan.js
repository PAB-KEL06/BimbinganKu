import { once } from 'node:events';
import { buatApp } from '../src/app.js';
import { buatSesi } from '../src/autentikasi.js';
import { bukaPenyimpanan } from '../src/penyimpanan.js';

export const seed = 'data/seed.json';

/** Jam tetap sebelum slot seed (14-16 Des 2026) agar tes tidak bergantung pada tanggal hari ini. */
export const jamUji = () => new Date('2026-12-01T00:00:00+07:00');

/** Basis data memori dengan seed, plus server HTTP sungguhan di port bebas. */
export async function mulaiUji({ sekarang = jamUji, ...opsi } = {}) {
  const db = bukaPenyimpanan(':memory:', { seed });
  const server = buatApp(db, { sekarang, ...opsi }).listen(0, '127.0.0.1');
  await once(server, 'listening');
  const alamat = `http://127.0.0.1:${server.address().port}`;

  /** Id pengguna untuk [peran] bernama [nama]; dibuat jika belum ada. [username] default [nama]. */
  function penggunaId(peran, nama, username = nama) {
    const ada = peran === 'dosen' && db.prepare("SELECT id FROM pengguna WHERE nama = ? AND peran = 'dosen'").get(nama);
    if (ada) return ada.id;
    db.prepare('INSERT OR IGNORE INTO pengguna (username, nama, peran, hashPassword) VALUES (?, ?, ?, ?)').run(
      username,
      nama,
      peran,
      'tidak-dipakai',
    );
    return db.prepare('SELECT id FROM pengguna WHERE username = ?').get(username).id;
  }

  /**
   * Token pelaku yang disebut permintaan: `dosen` di isi atau kueri berarti dosen itu,
   * `nim` berarti mahasiswa itu, selain itu mahasiswa seed (id 1).
   */
  function tokenPelaku(jalur, isi) {
    const objek = typeof isi === 'string' ? tryJson(isi) : isi;
    const dosen = objek?.dosen ?? new URL(jalur, alamat).searchParams.get('dosen');
    const idSlot = /^\/api\/slot\/(\d+)$/.exec(jalur)?.[1];
    const pemilik = idSlot && db.prepare('SELECT dosen FROM slot WHERE id = ?').get(Number(idSlot))?.dosen;
    if ((typeof dosen !== 'string' || dosen.trim() === '') && pemilik) return buatSesi(db, penggunaId('dosen', pemilik)).token;
    if (typeof dosen === 'string' && dosen.trim() !== '') return buatSesi(db, penggunaId('dosen', dosen.trim())).token;
    if (typeof objek?.nim === 'string' && objek.nim.trim() !== '') {
      return buatSesi(db, penggunaId('mahasiswa', objek.mahasiswa?.trim() || objek.nim.trim(), objek.nim.trim())).token;
    }
    const nama = new URL(jalur, alamat).searchParams.get('mahasiswa');
    const mahasiswa = nama && db.prepare("SELECT id FROM pengguna WHERE nama = ? AND peran = 'mahasiswa'").get(nama);
    return buatSesi(db, mahasiswa ? mahasiswa.id : 1).token;
  }

  /**
   * Mengirim satu permintaan; mengembalikan [status, isi JSON].
   * Tanpa [header], permintaan membawa token pelaku yang disebut isi atau kueri (lihat tokenPelaku).
   */
  async function kirim(metode, jalur, isi, header) {
    const res = await fetch(alamat + jalur, {
      method: metode,
      body: typeof isi === 'string' || isi == null ? isi : JSON.stringify(isi),
      headers: header ?? { authorization: `Bearer ${tokenPelaku(jalur, isi)}` },
    });
    const teks = await res.text();
    return [res.status, teks === '' ? null : JSON.parse(teks)];
  }

  async function tutup() {
    server.closeAllConnections();
    await new Promise((selesai) => server.close(selesai));
    db.close();
  }

  return { db, kirim, tutup };
}

function tryJson(teks) {
  try {
    return JSON.parse(teks);
  } catch {
    return null;
  }
}
