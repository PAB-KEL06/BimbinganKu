import { createHash, pbkdf2Sync, randomBytes, timingSafeEqual } from 'node:crypto';
import { bacaObjek } from './permintaan.js';
import { gagal, sukses } from './respons.js';

const iterasiBawaan = 100000;
const masaSesi = 24 * 60 * 60 * 1000;

// Dicocokkan saat username tidak ada, agar waktu respons tidak membocorkan username yang terdaftar.
const hashPengganti = buatHash('pengganti');

/** PBKDF2-HMAC-SHA256 dengan panjang kunci 32 byte. */
export function turunkanKunci(password, salt, iterasi) {
  return pbkdf2Sync(password, salt, iterasi, 32, 'sha256');
}

/** Hash password berformat `pbkdf2-sha256$iterasi$salt$hash` (salt dan hash dalam base64). */
export function buatHash(password, iterasi = iterasiBawaan) {
  const salt = randomBytes(16);
  const hash = turunkanKunci(password, salt, iterasi);
  return `pbkdf2-sha256$${iterasi}$${salt.toString('base64')}$${hash.toString('base64')}`;
}

export function cocokHash(password, tersimpan) {
  const bagian = tersimpan.split('$');
  if (bagian.length !== 4 || bagian[0] !== 'pbkdf2-sha256') return false;
  if (!/^\d+$/.test(bagian[1]) || Number(bagian[1]) < 1) return false;
  if (!bagian.slice(2).every(base64Sah)) return false;
  const hasil = turunkanKunci(password, Buffer.from(bagian[2], 'base64'), Number(bagian[1]));
  const harapan = Buffer.from(bagian[3], 'base64');
  return hasil.length === harapan.length && timingSafeEqual(hasil, harapan);
}

const base64Sah = (teks) => teks.length % 4 === 0 && /^[A-Za-z0-9+/]*={0,2}$/.test(teks);

/** Membuat sesi baru untuk [penggunaId]. Database hanya menyimpan hash token. */
export function buatSesi(db, penggunaId) {
  const token = randomBytes(32).toString('base64url');
  const kedaluwarsa = sekarang(masaSesi);
  db.prepare('DELETE FROM sesi WHERE kedaluwarsa <= ?').run(sekarang());
  db.prepare('INSERT INTO sesi (token, penggunaId, kedaluwarsa) VALUES (?, ?, ?)').run(
    hashToken(token),
    penggunaId,
    kedaluwarsa,
  );
  return { token, kedaluwarsa };
}

export function pasangRuteLogin(app, db) {
  app.post('/api/login', (req, res) => {
    const isi = bacaObjek(req);
    const { username, password } = isi ?? {};
    if (typeof username !== 'string' || username.trim() === '' || typeof password !== 'string' || password === '') {
      return gagal(res, 400, 'Username dan password wajib diisi');
    }
    const pengguna = db.prepare('SELECT * FROM pengguna WHERE username = ?').get(username.trim());
    const cocok = cocokHash(password, pengguna?.hashPassword ?? hashPengganti);
    if (!pengguna || !cocok) return gagal(res, 401, 'Username atau password salah');

    const sesi = buatSesi(db, pengguna.id);
    sukses(res, {
      token: sesi.token,
      kedaluwarsa: sesi.kedaluwarsa,
      pengguna: { username: pengguna.username, nama: pengguna.nama, peran: pengguna.peran },
    });
  });
}

const bearer = /^Bearer\s+(\S+)\s*$/i;

/** Menolak dengan 401 setiap permintaan ke `/api/...` (kecuali `/api/login`) tanpa token sesi yang berlaku. */
export const wajibToken = (db) => (req, res, next) => {
  const segmen = segmenJalur(req.path);
  const terbuka = segmen[0] !== 'api' || (segmen.length === 2 && segmen[1] === 'login');
  if (terbuka) return next();

  const token = bearer.exec(req.get('authorization') ?? '')?.[1] ?? '';
  const berlaku =
    token !== '' &&
    db.prepare('SELECT 1 FROM sesi WHERE token = ? AND kedaluwarsa > ?').get(hashToken(token), sekarang());
  return berlaku ? next() : gagal(res, 401, 'Token tidak valid atau kedaluwarsa');
};

function segmenJalur(jalur) {
  const segmen = jalur.split('/').slice(1).map((s) => {
    try {
      return decodeURIComponent(s);
    } catch {
      return s;
    }
  });
  return segmen.length === 1 && segmen[0] === '' ? [] : segmen;
}

/** Waktu UTC ISO-8601; formatnya seragam agar perbandingan teks di SQLite tetap benar. */
const sekarang = (tambahMs = 0) => new Date(Date.now() + tambahMs).toISOString();

const hashToken = (token) => createHash('sha256').update(token).digest('hex');
