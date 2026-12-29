const sandiMinimal = 8;
const sandiDemo = 'bimbingan123';

/**
 * Membaca pengaturan server dari variabel lingkungan.
 * Di Railway, akun demo (sandinya publik) dan database sementara ditolak agar server tidak menyala dalam keadaan tidak aman.
 */
export function bacaKonfigurasi(env) {
  const online = Boolean(env.RAILWAY_ENVIRONMENT_NAME);
  const akun = env.BIMBINGAN_AKUN ? bacaAkun(env.BIMBINGAN_AKUN) : null;
  if (online && !akun) throw new Error('BIMBINGAN_AKUN wajib diisi: akun demo tidak boleh dipakai di server online.');
  if ((online || akun) && !env.BIMBINGAN_DB) {
    throw new Error('BIMBINGAN_DB wajib diisi bersama BIMBINGAN_AKUN, misalnya /data/bimbingan.db di volume.');
  }
  return {
    port: Number.parseInt(env.PORT ?? '', 10) || 8080,
    jalurDb: env.BIMBINGAN_DB || 'data/bimbingan.db',
    akun,
    // Header ini diisi proxy Railway; di tempat lain klien bisa memalsukannya.
    kepalaIp: online ? 'x-real-ip' : null,
  };
}

function bacaAkun(teks) {
  let daftar;
  try {
    daftar = JSON.parse(teks);
  } catch {
    // Galat asli dari JSON.parse memuat potongan isi, termasuk kata sandi.
    throw new Error('BIMBINGAN_AKUN bukan JSON yang sah.');
  }
  if (!Array.isArray(daftar) || daftar.length === 0) throw new Error('BIMBINGAN_AKUN harus berupa daftar akun.');

  const akun = daftar.map((a, i) => {
    const tolak = (alasan) => {
      throw new Error(`BIMBINGAN_AKUN akun ke-${i + 1}: ${alasan}.`);
    };
    for (const kolom of ['username', 'nama', 'peran', 'password']) {
      if (typeof a?.[kolom] !== 'string' || a[kolom].trim() === '') tolak(`${kolom} wajib diisi`);
    }
    if (!['mahasiswa', 'dosen'].includes(a.peran)) tolak('peran harus mahasiswa atau dosen');
    if (a.password.length < sandiMinimal) tolak(`password minimal ${sandiMinimal} karakter`);
    if (a.password === sandiDemo) tolak('password demo tidak boleh dipakai');
    return { username: a.username.trim(), nama: a.nama.trim(), peran: a.peran, password: a.password };
  });
  if (kembar(akun.map((a) => a.username))) throw new Error('BIMBINGAN_AKUN memuat username yang sama.');
  // Aplikasi memilih dan mengirim dosen lewat nama, jadi nama dosen harus unik.
  if (kembar(akun.filter((a) => a.peran === 'dosen').map((a) => a.nama))) {
    throw new Error('BIMBINGAN_AKUN memuat nama dosen yang sama.');
  }
  return akun;
}

const kembar = (daftar) => new Set(daftar).size !== daftar.length;
