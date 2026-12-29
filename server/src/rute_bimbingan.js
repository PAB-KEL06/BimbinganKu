import { bacaObjek, idDariJalur, kueri } from './permintaan.js';
import { transaksi } from './penyimpanan.js';
import { sebagaiDosen, sebagaiMahasiswa } from './autentikasi.js';
import { gagal, sukses } from './respons.js';
import { syaratSlotAktif } from './rute_slot.js';
import {
  fieldPelaku,
  statusAsal,
  sudahMulai,
  validasiBimbingan,
  validasiCentang,
  validasiPerubahan,
  validasiUbahPengajuan,
} from './validasi.js';

// Tanpa saringan `dihapus`: riwayat tetap membawa data slot yang sudah dihapus.
const pilih =
  'SELECT b.*, s.dosen, s.nip, s.tanggal, s.jamMulai, s.jamSelesai, s.lokasi ' +
  'FROM bimbingan b JOIN slot s ON s.id = b.slotId';

export function pasangRuteBimbingan(app, db, sekarang) {
  // Pemanggil hanya melihat bimbingannya sendiri: mahasiswa menurut nim, dosen menurut nip pemilik slot.
  app.get('/api/bimbingan', (req, res) => {
    const { peran, username } = req.pengguna;
    const baris = db
      .prepare(
        `${pilih} WHERE (?1 = '' OR b.mahasiswa = ?1) AND (?2 = '' OR s.dosen = ?2) ` +
          "AND (?3 = '' OR b.status = ?3) AND (?4 = '' OR b.nim = ?4) AND (?5 = '' OR s.nip = ?5) ORDER BY s.tanggal, s.jamMulai, b.id",
      )
      .all(
        peran === 'mahasiswa' ? '' : kueri(req, 'mahasiswa'),
        peran === 'dosen' ? '' : kueri(req, 'dosen'),
        kueri(req, 'status'),
        peran === 'mahasiswa' ? username : '',
        peran === 'dosen' ? username : '',
      );
    sukses(res, baris.map((b) => bimbingan(db, b)));
  });

  app.post('/api/bimbingan', (req, res) => ajukan(db, req, res, sekarang));
  app.patch('/api/bimbingan/:id', (req, res, next) => {
    const id = idDariJalur(req.params.id);
    if (id === undefined) return next('route');
    const isi = bacaObjek(req);
    if (isi === null) return gagal(res, 400, 'Isi harus berupa objek JSON');
    const centang = Object.hasOwn(isi, 'butir') && !Object.hasOwn(isi, 'status');
    const ubahIsi =
      !Object.hasOwn(isi, 'status') && (Object.hasOwn(isi, 'topik') || Object.hasOwn(isi, 'tautanDokumen'));
    if (ubahIsi) return ubahPengajuan(db, req, res, isi, id);
    return centang ? centangButir(db, req, res, isi, id) : ubahStatus(db, req, res, isi, id, sekarang);
  });
}

/** Tidak ada jeda antara cek slot dan penulisan, jadi satu slot tidak bisa terisi dua kali. */
function ajukan(db, req, res, sekarang) {
  const isi = bacaObjek(req);
  if (isi === null) return gagal(res, 400, 'Isi harus berupa objek JSON');
  const salah = validasiBimbingan(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Data pengajuan tidak valid', salah);
  if (!sebagaiMahasiswa(req, isi.nim.trim())) return bukanPihakTerkait(res);

  const slotId = isi.slotId;
  const slot = db.prepare(`SELECT terisi, tanggal, jamMulai FROM slot WHERE id = ? AND ${syaratSlotAktif}`).get(slotId);
  if (!slot) return gagal(res, 404, 'Slot tidak ditemukan');
  if (slot.terisi === 1) return gagal(res, 409, 'Slot sudah terisi');
  if (sudahMulai(slot, sekarang)) return gagal(res, 409, 'Slot sudah lewat');
  // Satu mahasiswa memegang satu pengajuan aktif (belum dimulai), agar slot dosen tidak dihabiskan satu orang.
  const aktif = db
    .prepare(
      "SELECT s.tanggal, s.jamMulai FROM bimbingan b JOIN slot s ON s.id = b.slotId WHERE b.nim = ? AND b.status IN ('diajukan', 'disetujui')",
    )
    .all(isi.nim.trim());
  if (aktif.some((lama) => !sudahMulai(lama, sekarang))) {
    return gagal(res, 409, 'Masih ada pengajuan bimbingan yang aktif. Selesaikan atau batalkan dulu sebelum mengajukan lagi');
  }

  const tautan = isi.tautanDokumen?.trim() ?? '';
  const waktu = new Date().toISOString();
  const id = transaksi(db, () => {
    const { lastInsertRowid } = db
      .prepare(
        'INSERT INTO bimbingan (slotId, mahasiswa, nim, topik, tautanDokumen, dibuat, diubah) ' +
          'VALUES (?, ?, ?, ?, ?, ?, ?)',
      )
      .run(slotId, req.pengguna.nama, isi.nim.trim(), isi.topik.trim(), tautan === '' ? null : tautan, waktu, waktu);
    db.prepare('UPDATE slot SET terisi = 1 WHERE id = ?').run(slotId);
    return lastInsertRowid;
  });
  return sukses(res, bimbingan(db, db.prepare(`${pilih} WHERE b.id = ?`).get(id)), 201);
}

// Kedua PATCH berjalan tanpa jeda dari cek sampai tulis, jadi perubahan tidak saling menimpa.
function ubahStatus(db, req, res, isi, id, sekarang) {
  const salah = validasiPerubahan(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Perubahan status tidak valid', salah);

  const lama = cariBimbingan(db, id);
  if (!lama) return gagal(res, 404, 'Pengajuan tidak ditemukan');
  const status = isi.status;
  const batal = status === 'dibatalkan';
  const batalDisetujui = batal && lama.status === 'disetujui';
  const olehMahasiswa = batal && sebagaiMahasiswa(req, lama.nim);
  // Dosen hanya boleh membatalkan yang sudah ia setujui; pengajuan yang belum diputuskan ia tolak.
  const dosenBerhak = sebagaiDosen(req, lama.nip) && !(batal && lama.status === 'diajukan');
  const sesiBerhak = olehMahasiswa || dosenBerhak;
  if (!sesiBerhak || !pelakuCocok(isi, lama, [fieldPelaku(status, isi)])) return bukanPihakTerkait(res);
  if (lama.status !== statusAsal[status] && !batalDisetujui) {
    return gagal(res, 400, `Pengajuan berstatus ${lama.status} tidak bisa menjadi ${status}`);
  }
  if (batalDisetujui && (typeof isi.alasanBatal !== 'string' || isi.alasanBatal.trim() === '')) {
    return gagal(res, 400, 'Perubahan status tidak valid', { alasanBatal: 'Wajib diisi' });
  }
  if ((status === 'disetujui' || batalDisetujui) && sudahMulai(lama, sekarang)) {
    return gagal(res, 409, 'Slot sudah lewat');
  }

  const tindakLanjut =
    status === 'selesai'
      ? JSON.stringify((isi.tindakLanjut ?? []).map((teks) => ({ teks: teks.trim(), selesai: false })))
      : lama.tindakLanjut;
  transaksi(db, () => {
    db.prepare(
      'UPDATE bimbingan SET status = ?, alasanTolak = ?, catatan = ?, tindakLanjut = ?, ' +
        'alasanBatal = ?, dibatalkanOleh = ?, diubah = ? WHERE id = ?',
    ).run(
      status,
      status === 'ditolak' ? isi.alasanTolak.trim() : null,
      status === 'selesai' ? isi.catatan.trim() : null,
      tindakLanjut,
      batalDisetujui ? isi.alasanBatal.trim() : null,
      batal ? (olehMahasiswa ? 'mahasiswa' : 'dosen') : null,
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

/** Pengaju mengubah topik atau tautan selama pengajuan belum diputuskan dosen. */
function ubahPengajuan(db, req, res, isi, id) {
  const salah = validasiUbahPengajuan(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Perubahan pengajuan tidak valid', salah);

  const lama = cariBimbingan(db, id);
  if (!lama) return gagal(res, 404, 'Pengajuan tidak ditemukan');
  if (!sebagaiMahasiswa(req, lama.nim) || !pelakuCocok(isi, lama, ['nim'])) return bukanPihakTerkait(res);
  if (lama.status !== 'diajukan') {
    return gagal(res, 400, `Pengajuan berstatus ${lama.status} tidak bisa diubah`);
  }

  const topik = Object.hasOwn(isi, 'topik') ? isi.topik.trim() : lama.topik;
  const tautan = Object.hasOwn(isi, 'tautanDokumen') ? isi.tautanDokumen?.trim() || null : lama.tautanDokumen;
  db.prepare('UPDATE bimbingan SET topik = ?, tautanDokumen = ?, diubah = ? WHERE id = ?').run(
    topik,
    tautan,
    new Date().toISOString(),
    lama.id,
  );
  return sukses(res, bimbingan(db, cariBimbingan(db, id)));
}

function centangButir(db, req, res, isi, id) {
  const salah = validasiCentang(isi);
  if (Object.keys(salah).length > 0) return gagal(res, 400, 'Centang tidak valid', salah);

  const lama = cariBimbingan(db, id);
  if (!lama) return gagal(res, 404, 'Pengajuan tidak ditemukan');
  const sesiBerhak = sebagaiMahasiswa(req, lama.nim) || sebagaiDosen(req, lama.nip);
  if (!sesiBerhak || !pelakuCocok(isi, lama, ['nim', 'dosen'])) return bukanPihakTerkait(res);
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
 * Nama ikut dicocokkan karena slot lama milik dosen berbeda bisa sama-sama tanpa NIP.
 * Dihitung setiap dibaca, tidak disimpan. Null jika belum ada atau tanpa tindak lanjut.
 */
function kesiapan(db, b) {
  const sebelum = db
    .prepare(
      'SELECT p.id, p.tindakLanjut FROM bimbingan p JOIN slot ps ON ps.id = p.slotId ' +
        "WHERE p.status = 'selesai' AND p.nim = ? AND ps.dosen = ? AND ps.nip IS ? " +
        'AND (ps.tanggal, ps.jamMulai, p.id) < (?, ?, ?) ' +
        'ORDER BY ps.tanggal DESC, ps.jamMulai DESC, p.id DESC LIMIT 1',
    )
    .get(b.nim, b.dosen, b.nip, b.tanggal, b.jamMulai, b.id);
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
  dosen: b.dosen,
  mahasiswa: b.mahasiswa,
  nim: b.nim,
  topik: b.topik,
  tautanDokumen: b.tautanDokumen,
  status: b.status,
  alasanTolak: b.alasanTolak,
  alasanBatal: b.alasanBatal,
  dibatalkanOleh: b.dibatalkanOleh,
  catatan: b.catatan,
  tindakLanjut: JSON.parse(b.tindakLanjut),
  dibuat: b.dibuat,
  diubah: b.diubah,
  kesiapan: kesiapan(db, b),
});
