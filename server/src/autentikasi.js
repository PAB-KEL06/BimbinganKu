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

const batasGagal = 5;
const jendelaGagal = 15 * 60 * 1000;

export function pasangRuteLogin(app, db) {
  // shortcut: hitungan gagal disimpan di memori proses (hilang saat restart, tidak dibagi antar proses); pindahkan ke tabel jika server dijalankan lebih dari satu proses.
  // shortcut: username tak dikenal dihitung per 65.536 ember hash ber-garam (429 tidak membocorkan akun, Map terbatas);
  // tambah batas per IP jika server dibuka ke internet, karena tiap percobaan tetap memakan satu PBKDF2.
  const gagalPerUsername = new Map();
  const garamEmber = randomBytes(16).toString('hex');
  const terkunci = (username) => {
    const catatan = gagalPerUsername.get(username);
    if (!catatan) return false;
    if (Date.now() - catatan.sejak > jendelaGagal) {
      gagalPerUsername.delete(username);
      return false;
    }
    return catatan.jumlah >= batasGagal;
  };
  const catatGagal = (username) => {
    const catatan = gagalPerUsername.get(username);
    if (!catatan || Date.now() - catatan.sejak > jendelaGagal) {
      gagalPerUsername.set(username, { jumlah: 1, sejak: Date.now() });
    } else {
      catatan.jumlah += 1;
    }
  };

  app.post('/api/login', (req, res) => {
    const isi = bacaObjek(req);
    const { username, password } = isi ?? {};
    if (typeof username !== 'string' || username.trim() === '' || typeof password !== 'string' || password === '') {
      return gagal(res, 400, 'Username dan password wajib diisi');
    }
    const pengguna = db.prepare('SELECT * FROM pengguna WHERE username = ?').get(username.trim());
    const nama = pengguna?.username ?? `?${hashToken(garamEmber + username.trim()).slice(0, 4)}`;
    if (terkunci(nama)) return gagal(res, 429, 'Terlalu banyak percobaan masuk, coba lagi nanti');
    const cocok = cocokHash(password, pengguna?.hashPassword ?? hashPengganti);
    if (!pengguna || !cocok) {
      catatGagal(nama);
      return gagal(res, 401, 'Username atau password salah');
    }
    gagalPerUsername.delete(nama);

    const sesi = buatSesi(db, pengguna.id);
    sukses(res, {
      token: sesi.token,
      kedaluwarsa: sesi.kedaluwarsa,
      pengguna: { username: pengguna.username, nama: pengguna.nama, peran: pengguna.peran },
    });
  });

  // Galatnya 400, bukan 401, agar aplikasi tidak menganggap sesinya habis.
  app.post('/api/password', (req, res) => {
    const { passwordLama, passwordBaru } = bacaObjek(req) ?? {};
    const nama = req.pengguna.username;
    if (terkunci(nama)) return gagal(res, 429, 'Terlalu banyak percobaan, coba lagi nanti');
    const tolak = (field, pesan) => gagal(res, 400, pesan, { [field]: pesan });
    const pengguna = db.prepare('SELECT id, hashPassword FROM pengguna WHERE username = ?').get(nama);
    if (typeof passwordLama !== 'string' || !cocokHash(passwordLama, pengguna.hashPassword)) {
      catatGagal(nama);
      return tolak('passwordLama', 'Kata sandi lama salah');
    }
    if (typeof passwordBaru !== 'string' || passwordBaru.length < 8 || passwordBaru.length > 128) {
      return tolak('passwordBaru', 'Kata sandi baru harus 8 sampai 128 karakter');
    }
    if (passwordBaru === passwordLama) return tolak('passwordBaru', 'Kata sandi baru harus berbeda');

    gagalPerUsername.delete(nama);
    db.prepare('UPDATE pengguna SET hashPassword = ? WHERE id = ?').run(buatHash(passwordBaru), pengguna.id);
    // Sesi lain dicabut: orang yang tahu sandi lama tidak boleh tetap masuk.
    db.prepare('DELETE FROM sesi WHERE penggunaId = ? AND token != ?').run(pengguna.id, req.hashToken);
    res.status(204).end();
  });

  // Mencabut sesi pemanggil saja; token sudah tervalidasi oleh wajibToken.
  app.post('/api/logout', (req, res) => {
    db.prepare('DELETE FROM sesi WHERE token = ?').run(req.hashToken);
    res.status(204).end();
  });
}

/** Identitas pelaku berasal dari token sesi (`req.pengguna`), bukan dari isi permintaan. */
export const sebagaiMahasiswa = (req, nim) => req.pengguna.peran === 'mahasiswa' && req.pengguna.username === nim;
export const sebagaiDosen = (req, nama) => req.pengguna.peran === 'dosen' && req.pengguna.nama === nama;

const bearer = /^Bearer\s+(\S+)\s*$/i;

/** Menolak dengan 401 setiap permintaan ke `/api/...` (kecuali `/api/login`) tanpa token sesi yang berlaku. */
export const wajibToken = (db) => (req, res, next) => {
  const segmen = segmenJalur(req.path);
  const terbuka = segmen[0] !== 'api' || (segmen.length === 2 && segmen[1] === 'login');
  if (terbuka) return next();

  const token = bearer.exec(req.get('authorization') ?? '')?.[1] ?? '';
  const pengguna =
    token !== '' &&
    db
      .prepare(
        'SELECT p.username, p.nama, p.peran FROM sesi s JOIN pengguna p ON p.id = s.penggunaId ' +
          'WHERE s.token = ? AND s.kedaluwarsa > ?',
      )
      .get(hashToken(token), sekarang());
  if (!pengguna) return gagal(res, 401, 'Token tidak valid atau kedaluwarsa');
  req.pengguna = pengguna;
  req.hashToken = hashToken(token);
  return next();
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
