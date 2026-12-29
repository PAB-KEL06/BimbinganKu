import { buatHash, cocokHash } from './autentikasi.js';
import { transaksi } from './penyimpanan.js';

/**
 * Menyamakan tabel `pengguna` dengan [daftar]: akun di luar daftar dihapus, sisanya dibuat atau diperbarui.
 * Slot dan bimbingan tidak dihapus. Sesi dicabut hanya untuk akun yang dihapus, berganti kata sandi, berganti peran,
 * atau dosen yang berganti nama: aplikasi yang masih masuk akan terus mengirim peran atau nama lamanya.
 */
export function selaraskanAkun(db, daftar) {
  transaksi(db, () => {
    const cabutSesi = db.prepare('DELETE FROM sesi WHERE penggunaId = ?');
    const lama = new Map(db.prepare('SELECT * FROM pengguna').all().map((p) => [p.username, p]));
    const baru = new Map(daftar.map((a) => [a.username, a]));
    const gantiNamaSlot = db.prepare('UPDATE slot SET dosen = ? WHERE nip = ?');
    for (const p of lama.values()) {
      const a = baru.get(p.username);
      if (!a) {
        cabutSesi.run(p.id);
        db.prepare('DELETE FROM pengguna WHERE id = ?').run(p.id);
        continue;
      }
      if (a.peran === p.peran && (p.peran !== 'dosen' || a.nama === p.nama)) continue;
      cabutSesi.run(p.id);
      // Nama lama dilepas dulu agar bisa dipakai dosen lain (misalnya bertukar) tanpa melanggar indeks unik.
      db.prepare('UPDATE pengguna SET nama = ? WHERE id = ?').run(`sementara:${p.id}`, p.id);
    }

    for (const { username, nama, peran, password } of daftar) {
      const p = lama.get(username);
      // Aplikasi dan riwayat menampilkan nama dosen dari slot; pemiliknya tetap dicocokkan lewat NIP.
      if (peran === 'dosen') gantiNamaSlot.run(nama, username);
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
      if (p.peran !== 'dosen') db.prepare('UPDATE bimbingan SET mahasiswa = ? WHERE nim = ?').run(nama, username);
    }
  });
}
