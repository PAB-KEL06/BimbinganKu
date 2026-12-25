import { buatHash, cocokHash } from './autentikasi.js';
import { transaksi } from './penyimpanan.js';

/**
 * Menyamakan tabel `pengguna` dengan [daftar]: akun di luar daftar dihapus, sisanya dibuat atau diperbarui.
 * Slot dan bimbingan tidak dihapus. Sesi dicabut hanya untuk akun yang dihapus atau berganti kata sandi.
 */
export function selaraskanAkun(db, daftar) {
  transaksi(db, () => {
    const cabutSesi = db.prepare('DELETE FROM sesi WHERE penggunaId = ?');
    const lama = new Map(db.prepare('SELECT * FROM pengguna').all().map((p) => [p.username, p]));
    const dipakai = new Set(daftar.map((a) => a.username));
    for (const p of lama.values()) {
      if (dipakai.has(p.username)) continue;
      cabutSesi.run(p.id);
      db.prepare('DELETE FROM pengguna WHERE id = ?').run(p.id);
    }

    for (const { username, nama, peran, password } of daftar) {
      const p = lama.get(username);
      if (!p) {
        db.prepare('INSERT INTO pengguna (username, nama, peran, hashPassword) VALUES (?, ?, ?, ?)').run(
          username,
          nama,
          peran,
          buatHash(password),
        );
        continue;
      }
      if (!cocokHash(password, p.hashPassword)) {
        cabutSesi.run(p.id);
        db.prepare('UPDATE pengguna SET hashPassword = ? WHERE id = ?').run(buatHash(password), p.id);
      }
      db.prepare('UPDATE pengguna SET nama = ?, peran = ? WHERE id = ?').run(nama, peran, p.id);
      // Slot merujuk dosen lewat nama; tanpa ini slot lama tidak lagi dimiliki siapa pun.
      if (p.peran === 'dosen') db.prepare('UPDATE slot SET dosen = ? WHERE dosen = ?').run(nama, p.nama);
      else db.prepare('UPDATE bimbingan SET mahasiswa = ? WHERE nim = ?').run(nama, username);
    }
  });
}
