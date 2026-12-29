import { bacaObjek, idDariJalur, kueri } from './permintaan.js';
import { gagal, sukses } from './respons.js';
import { sebagaiDosen } from './autentikasi.js';
import { sudahMulai, validasiSlot } from './validasi.js';

/** Syarat SQL (tabel `slot` tanpa alias) untuk slot yang bisa ditawarkan: belum dihapus dan pemiliknya masih dosen aktif. */
export const syaratSlotAktif =
  "dihapus = 0 AND EXISTS (SELECT 1 FROM pengguna p WHERE p.username = slot.nip AND p.peran = 'dosen')";

export function pasangRuteSlot(app, db, sekarang) {
  app.get('/api/slot', (req, res) => {
    const dosen = kueri(req, 'dosen');
    const baris = db
      .prepare(
        `SELECT * FROM slot WHERE ${syaratSlotAktif} AND (? = '' OR dosen = ?) ` +
          'AND (? = 0 OR terisi = 0) ORDER BY tanggal, jamMulai, id',
      )
      .all(dosen, dosen, kueri(req, 'terbuka') === 'true' ? 1 : 0);
    sukses(res, baris.map(slot));
  });

  app.post('/api/slot', (req, res) => simpan(db, req, res, sekarang));
  app.put('/api/slot/:id', (req, res, next) => {
    const id = idDariJalur(req.params.id);
    if (id === undefined) return next('route');
    const ada = cariId(db, id);
    if (ada === null) return tidakAda(res);
    return pemilikSlot(db, req, id) ? simpan(db, req, res, sekarang, ada) : bukanPemilik(res);
  });
  app.delete('/api/slot/:id', (req, res, next) => {
    const id = idDariJalur(req.params.id);
    if (id === undefined) return next('route');
    if (cariId(db, id) !== null && !pemilikSlot(db, req, id)) return bukanPemilik(res);
    return hapus(db, res, id);
  });
}

const tidakAda = (res) => gagal(res, 404, 'Slot tidak ditemukan');
const bukanPemilik = (res) => gagal(res, 403, 'Hanya dosen pemilik slot yang berhak');

/** Slot milik dosen yang sedang masuk (menurut token, bukan isi permintaan). */
const pemilikSlot = (db, req, id) => sebagaiDosen(req, db.prepare('SELECT nip FROM slot WHERE id = ?').get(id)?.nip);

/** Id slot yang ada dan belum dihapus, atau null. */
function cariId(db, id) {
  const ada = id !== null && db.prepare('SELECT 1 FROM slot WHERE id = ? AND dihapus = 0').get(id);
  return ada ? id : null;
}

const punyaPengajuan = (db, slotId, daftarStatus) =>
  db
    .prepare(`SELECT 1 FROM bimbingan WHERE slotId = ? AND status IN (${daftarStatus.map(() => '?')})`)
    .get(slotId, ...daftarStatus) !== undefined;

function hapus(db, res, id) {
  const slotId = cariId(db, id);
  if (slotId === null) return tidakAda(res);
  if (punyaPengajuan(db, slotId, ['diajukan', 'disetujui'])) {
    return gagal(res, 409, 'Slot masih punya pengajuan aktif');
  }
  db.prepare('UPDATE slot SET dihapus = 1 WHERE id = ?').run(slotId);
  return res.status(204).end();
}

/** Membuka (tanpa [id]) atau mengubah slot. Tidak ada jeda antara cek bentrok dan penulisan. */
function simpan(db, req, res, sekarang, id = null) {
  const isi = bacaObjek(req);
  if (isi === null) return gagal(res, 400, 'Isi harus berupa objek JSON');
  const salah = validasiSlot(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Data slot tidak valid', salah);
  const { peran, nama, username: nip } = req.pengguna;
  if (peran !== 'dosen' || nama !== isi.dosen.trim()) return bukanPemilik(res);
  // Status apa pun mengunci slot: riwayat membaca tanggal dan lokasinya dari slot.
  if (id !== null && db.prepare('SELECT 1 FROM bimbingan WHERE slotId = ?').get(id)) {
    return gagal(res, 409, 'Slot sudah pernah diajukan dan tidak bisa diubah. Hapus lalu buat slot baru');
  }

  // Slot yang sudah mulai tetap boleh diubah selama waktu mulainya sama, misalnya ganti lokasi.
  const lama = id !== null && db.prepare('SELECT tanggal, jamMulai FROM slot WHERE id = ?').get(id);
  const waktuTetap = lama && lama.tanggal === isi.tanggal && lama.jamMulai === isi.jamMulai;
  if (!waktuTetap && sudahMulai(isi, sekarang)) return gagal(res, 409, 'Slot sudah lewat');

  const nilai = [isi.dosen.trim(), isi.tanggal, isi.jamMulai, isi.jamSelesai, isi.lokasi.trim()];
  const bentrok = db
    .prepare(
      'SELECT 1 FROM slot WHERE nip = ? AND tanggal = ? AND jamMulai < ? AND jamSelesai > ? ' +
        'AND id IS NOT ? AND dihapus = 0',
    )
    .get(nip, nilai[1], nilai[3], nilai[2], id);
  if (bentrok) return gagal(res, 409, 'Waktu bentrok dengan slot lain milik dosen ini');

  const baris =
    id === null
      ? db
          .prepare(
            'INSERT INTO slot (dosen, tanggal, jamMulai, jamSelesai, lokasi, nip) VALUES (?, ?, ?, ?, ?, ?) RETURNING *',
          )
          .get(...nilai, nip)
      : db
          .prepare(
            'UPDATE slot SET dosen = ?, tanggal = ?, jamMulai = ?, jamSelesai = ?, lokasi = ? ' +
              'WHERE id = ? AND dihapus = 0 RETURNING *',
          )
          .get(...nilai, id);
  if (!baris) return tidakAda(res);
  return sukses(res, slot(baris), id === null ? 201 : 200);
}

function slot(baris) {
  const { dihapus, nip, ...sisa } = baris;
  return { ...sisa, terisi: baris.terisi === 1 };
}
