import { once } from 'node:events';
import { buatApp } from '../src/app.js';
import { buatSesi } from '../src/autentikasi.js';
import { bukaPenyimpanan } from '../src/penyimpanan.js';

export const seed = 'data/seed.json';

/** Basis data memori dengan seed, plus server HTTP sungguhan di port bebas. */
export async function mulaiUji() {
  const db = bukaPenyimpanan(':memory:', { seed });
  const server = buatApp(db).listen(0, '127.0.0.1');
  await once(server, 'listening');
  const alamat = `http://127.0.0.1:${server.address().port}`;

  /**
   * Mengirim satu permintaan; mengembalikan [status, isi JSON].
   * Tanpa [header], permintaan membawa token sesi pengguna seed id 1.
   */
  async function kirim(metode, jalur, isi, header) {
    const res = await fetch(alamat + jalur, {
      method: metode,
      body: typeof isi === 'string' || isi == null ? isi : JSON.stringify(isi),
      headers: header ?? { authorization: `Bearer ${buatSesi(db, 1).token}` },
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
