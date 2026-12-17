import { bacaObjek, idDariJalur, kueri } from './permintaan.js';
import { transaksi } from './penyimpanan.js';
import { gagal, sukses } from './respons.js';
import {
  fieldPelaku,
  statusAsal,
  validasiBimbingan,
  validasiCentang,
  validasiPerubahan,
} from './validasi.js';

// Tanpa saringan `dihapus`: riwayat tetap membawa data slot yang sudah dihapus.
const pilih =
  'SELECT b.*, s.dosen, s.tanggal, s.jamMulai, s.jamSelesai, s.lokasi ' +
  'FROM bimbingan b JOIN slot s ON s.id = b.slotId';

export function pasangRuteBimbingan(app, db) {
  app.get('/api/bimbingan', (req, res) => {
    const baris = db
      .prepare(
        `${pilih} WHERE (?1 = '' OR b.mahasiswa = ?1) AND (?2 = '' OR s.dosen = ?2) ` +
          "AND (?3 = '' OR b.status = ?3) ORDER BY s.tanggal, s.jamMulai, b.id",
      )
      .all(kueri(req, 'mahasiswa'), kueri(req, 'dosen'), kueri(req, 'status'));
    sukses(res, baris.map((b) => bimbingan(db, b)));
  });

  app.post('/api/bimbingan', (req, res) => ajukan(db, req, res));
  app.patch('/api/bimbingan/:id', (req, res, next) => {
    const id = idDariJalur(req.params.id);
    if (id === undefined) return next('route');
    const isi = bacaObjek(req);
    if (isi === null) return gagal(res, 400, 'Isi harus berupa objek JSON');
    const centang = Object.hasOwn(isi, 'butir') && !Object.hasOwn(isi, 'status');
    return centang ? centangButir(db, res, isi, id) : ubahStatus(db, res, isi, id);
  });
}

/** Tidak ada jeda antara cek slot dan penulisan, jadi satu slot tidak bisa terisi dua kali. */
function ajukan(db, req, res) {
  const isi = bacaObjek(req);
  if (isi === null) return gagal(res, 400, 'Isi harus berupa objek JSON');
  const salah = validasiBimbingan(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Data pengajuan tidak valid', salah);

  const slotId = isi.slotId;
  const slot = db.prepare('SELECT terisi FROM slot WHERE id = ? AND dihapus = 0').get(slotId);
  if (!slot) return gagal(res, 404, 'Slot tidak ditemukan');
  if (slot.terisi === 1) return gagal(res, 409, 'Slot sudah terisi');

  const tautan = isi.tautanDokumen?.trim() ?? '';
  const waktu = new Date().toISOString();
  const id = transaksi(db, () => {
    const { lastInsertRowid } = db
      .prepare(
        'INSERT INTO bimbingan (slotId, mahasiswa, nim, topik, tautanDokumen, dibuat, diubah) ' +
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
      )
      .run(slotId, isi.mahasiswa.trim(), isi.nim.trim(), isi.topik.trim(), tautan === '' ? null : tautan, waktu, waktu);
    db.prepare('UPDATE slot SET terisi = 1 WHERE id = ?').run(slotId);
    return lastInsertRowid;
  });
  return sukses(res, bimbingan(db, db.prepare(`${pilih} WHERE b.id = ?`).get(id)), 201);
}

// Kedua PATCH berjalan tanpa jeda dari cek sampai tulis, jadi perubahan tidak saling menimpa.
// shortcut: identitas (dosen atau nim) diambil dari isi permintaan, bukan dari token; ikat ke sesi saat peran diperiksa di server.
function ubahStatus(db, res, isi, id) {
  const salah = validasiPerubahan(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Perubahan status tidak valid', salah);

  const lama = cariBimbingan(db, id);
  if (!lama) return gagal(res, 404, 'Pengajuan tidak ditemukan');
  const status = isi.status;
  if (!pelakuCocok(isi, lama, [fieldPelaku(status)])) return bukanPihakTerkait(res);
  if (lama.status !== statusAsal[status]) {
    return gagal(res, 400, `Pengajuan berstatus ${lama.status} tidak bisa menjadi ${status}`);
  }

  const tindakLanjut =
    status === 'selesai'
      ? JSON.stringify((isi.tindakLanjut ?? []).map((teks) => ({ teks: teks.trim(), selesai: false })))
      : lama.tindakLanjut;
  transaksi(db, () => {
    db.prepare(
      'UPDATE bimbingan SET status = ?, alasanTolak = ?, catatan = ?, tindakLanjut = ?, diubah = ? WHERE id = ?',
    ).run(
      status,
      status === 'ditolak' ? isi.alasanTolak.trim() : null,
      status === 'selesai' ? isi.catatan.trim() : null,
      tindakLanjut,
      new Date().toISOString(),
      lama.id,
    );
    // Selesai tetap terisi: waktu slot sudah terpakai.
    if (status === 'ditolak' || status === 'dibatalkan') {
      db.prepare('UPDATE slot SET terisi = 0 WHERE id = ?').run(lama.slotId);
    }
  });
  return sukses(res, bimbingan(db, cariBimbingan(db, id)));
}

function centangButir(db, res, isi, id) {
  const salah = validasiCentang(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Centang tidak valid', salah);

  const lama = cariBimbingan(db, id);
  if (!lama) return gagal(res, 404, 'Pengajuan tidak ditemukan');
  if (!pelakuCocok(isi, lama, ['nim', 'dosen'])) return bukanPihakTerkait(res);
  if (lama.status !== 'selesai') {
    return gagal(res, 400, 'Tindak lanjut hanya bisa dicentang setelah bimbingan selesai');
  }

  const daftar = JSON.parse(lama.tindakLanjut);
  if (isi.butir >= daftar.length) {
    return gagal(res, 400, 'Centang tidak valid', { butir: 'Tidak ada butir itu' });
  }
  daftar[isi.butir].selesai = isi.selesai;
  db.prepare('UPDATE bimbingan SET tindakLanjut = ?, diubah = ? WHERE id = ?').run(
    JSON.stringify(daftar),
    new Date().toISOString(),
    lama.id,
  );
  return sukses(res, bimbingan(db, cariBimbingan(db, id)));
}

const cariBimbingan = (db, id) => (id === null ? undefined : db.prepare(`${pilih} WHERE b.id = ?`).get(id));

/** Setiap field identitas yang dikirim harus sama dengan data pengajuan. */
const pelakuCocok = (isi, lama, field) =>
  field.every((f) => !Object.hasOwn(isi, f) || isi[f].trim() === lama[f]);

const bukanPihakTerkait = (res) =>
  gagal(res, 403, 'Hanya dosen pemilik slot atau mahasiswa pengaju yang berhak');

/**
 * Progres tindak lanjut bimbingan selesai terbaru (sebelum [b]) antara mahasiswa dan dosen sama.
 * Dihitung setiap dibaca, tidak disimpan. Null jika belum ada atau tanpa tindak lanjut.
 */
function kesiapan(db, b) {
  const sebelum = db
    .prepare(
      'SELECT p.id, p.tindakLanjut FROM bimbingan p JOIN slot ps ON ps.id = p.slotId ' +
        "WHERE p.status = 'selesai' AND p.nim = ? AND ps.dosen = ? " +
        'AND (ps.tanggal, ps.jamMulai, p.id) < (?, ?, ?) ' +
        'ORDER BY ps.tanggal DESC, ps.jamMulai DESC, p.id DESC LIMIT 1',
    )
    .get(b.nim, b.dosen, b.tanggal, b.jamMulai, b.id);
  if (!sebelum) return null;
  const butir = JSON.parse(sebelum.tindakLanjut);
  if (butir.length === 0) return null;
  return {
    selesai: butir.filter((x) => x.selesai === true).length,
    total: butir.length,
    dariBimbinganId: sebelum.id,
  };
}

const bimbingan = (db, b) => ({
  id: b.id,
  slotId: b.slotId,
  slot: { tanggal: b.tanggal, jamMulai: b.jamMulai, jamSelesai: b.jamSelesai, lokasi: b.lokasi },
  mahasiswa: b.mahasiswa,
  nim: b.nim,
  topik: b.topik,
  tautanDokumen: b.tautanDokumen,
  status: b.status,
  alasanTolak: b.alasanTolak,
  catatan: b.catatan,
  tindakLanjut: JSON.parse(b.tindakLanjut),
  dibuat: b.dibuat,
  diubah: b.diubah,
  kesiapan: kesiapan(db, b),
});
