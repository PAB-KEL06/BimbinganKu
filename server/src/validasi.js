const polaTanggal = /^\d{4}-\d{2}-\d{2}$/;
const polaJam = /^([01]\d|2[0-3])\.[0-5]\d$/;

const batasPendek = 200;
const batasPanjang = 2000;

// shortcut: jam slot dianggap WIB (UTC+7) tetap, ubah bila kampus lain zona waktu.
export const sudahMulai = (slot, sekarang) =>
  new Date(`${slot.tanggal}T${slot.jamMulai.replace('.', ':')}:00+07:00`) <= sekarang();

/** Pesan kesalahan per field; kosong berarti slot valid. */
export function validasiSlot(slot) {
  const salah = { ...wajibDiisi(slot, ['dosen', 'lokasi']), ...terlaluPanjang(slot, ['lokasi'], batasPendek) };
  if (!tanggalSah(slot.tanggal)) salah.tanggal = 'Format YYYY-MM-DD';
  for (const field of ['jamMulai', 'jamSelesai']) {
    if (typeof slot[field] !== 'string' || !polaJam.test(slot[field])) salah[field] = 'Format HH.mm';
  }
  // HH.mm selalu dua digit, jadi urutan teks sama dengan urutan waktu.
  if (!('jamMulai' in salah) && !('jamSelesai' in salah) && slot.jamSelesai <= slot.jamMulai) {
    salah.jamSelesai = 'Harus setelah jam mulai';
  }
  return salah;
}

export function validasiBimbingan(isi) {
  const salah = {
    ...wajibDiisi(isi, ['mahasiswa', 'nim', 'topik']),
    ...terlaluPanjang(isi, ['topik'], batasPendek),
    ...terlaluPanjang(isi, ['tautanDokumen'], batasPanjang),
  };
  if (!Number.isSafeInteger(isi.slotId)) salah.slotId = 'Wajib berupa angka';
  if (isi.tautanDokumen != null && !tautanSah(isi.tautanDokumen)) {
    salah.tautanDokumen = 'Harus tautan http atau https';
  }
  return salah;
}

/** Status tujuan dan status asalnya (docs/kontrak.md Bagian 2); `dibatalkan` juga sah dari `disetujui`. */
export const statusAsal = {
  disetujui: 'diajukan',
  ditolak: 'diajukan',
  selesai: 'disetujui',
  dibatalkan: 'diajukan',
};

const statusSah = (status) => typeof status === 'string' && Object.hasOwn(statusAsal, status);

/** Field identitas pelaku: pembatalan oleh mahasiswa atau dosen, perubahan lain oleh dosen. */
export const fieldPelaku = (status, isi) =>
  status === 'dibatalkan' && !Object.hasOwn(isi, 'dosen') ? 'nim' : 'dosen';

export function validasiPerubahan(isi) {
  const status = isi.status;
  return {
    ...(!statusSah(status) && { status: 'Pilih disetujui, ditolak, selesai, atau dibatalkan' }),
    ...wajibDiisi(isi, [
      fieldPelaku(status, isi),
      ...(status === 'ditolak' ? ['alasanTolak'] : []),
      ...(status === 'selesai' ? ['catatan'] : []),
    ]),
    ...terlaluPanjang(isi, ['alasanTolak', 'alasanBatal', 'catatan'], batasPanjang),
    ...(status === 'selesai' &&
      !daftarTeksSah(isi.tindakLanjut) && { tindakLanjut: 'Daftar teks tidak boleh kosong' }),
    ...(status === 'selesai' &&
      Array.isArray(isi.tindakLanjut) &&
      isi.tindakLanjut.some((t) => typeof t === 'string' && t.trim().length > batasPendek) && {
        tindakLanjut: `Tiap butir maksimal ${batasPendek} huruf`,
      }),
  };
}

/** Mengubah topik dan/atau tautan pengajuan; `nim` pengaju wajib, tautan boleh null untuk menghapus. */
export function validasiUbahPengajuan(isi) {
  return {
    ...wajibDiisi(isi, ['nim', ...(Object.hasOwn(isi, 'topik') ? ['topik'] : [])]),
    ...terlaluPanjang(isi, ['topik'], batasPendek),
    ...terlaluPanjang(isi, ['tautanDokumen'], batasPanjang),
    ...(Object.hasOwn(isi, 'tautanDokumen') &&
      isi.tautanDokumen !== null &&
      !tautanSah(isi.tautanDokumen) && { tautanDokumen: 'Harus tautan http atau https' }),
  };
}

/** Mencentang satu butir; pelakunya `nim` (mahasiswa) dan/atau `dosen`, minimal satu. */
export function validasiCentang(isi) {
  const pelaku = ['nim', 'dosen'].filter((field) => Object.hasOwn(isi, field));
  return {
    ...((!Number.isSafeInteger(isi.butir) || isi.butir < 0) && { butir: 'Wajib berupa angka mulai 0' }),
    ...(typeof isi.selesai !== 'boolean' && { selesai: 'Wajib true atau false' }),
    ...(pelaku.length === 0 && { nim: 'Isi nim atau dosen' }),
    ...wajibDiisi(isi, pelaku),
  };
}

const daftarTeksSah = (nilai) =>
  nilai == null || (Array.isArray(nilai) && nilai.every((t) => typeof t === 'string' && t.trim() !== ''));

const wajibDiisi = (isi, daftarField) =>
  Object.fromEntries(
    daftarField
      .filter((field) => typeof isi[field] !== 'string' || isi[field].trim() === '')
      .map((field) => [field, 'Wajib diisi']),
  );

const terlaluPanjang = (isi, daftarField, batas) =>
  Object.fromEntries(
    daftarField
      .filter((field) => typeof isi[field] === 'string' && isi[field].trim().length > batas)
      .map((field) => [field, `Maksimal ${batas} huruf`]),
  );

/** Skema dibatasi agar aplikasi tidak membuka tautan `javascript:` atau `file:`. */
function tautanSah(nilai) {
  if (typeof nilai !== 'string') return false;
  const teks = nilai.trim();
  if (teks === '') return true;
  if (!/^https?:\/\//i.test(teks)) return false;
  try {
    return new URL(teks).hostname !== '';
  } catch {
    return false;
  }
}

function tanggalSah(nilai) {
  if (typeof nilai !== 'string' || !polaTanggal.test(nilai)) return false;
  const [tahun, bulan, hari] = nilai.split('-').map(Number);
  // Date menggeser 30 Februari ke Maret, jadi komponennya dicocokkan lagi.
  const tanggal = new Date(0);
  tanggal.setUTCFullYear(tahun, bulan - 1, hari);
  return (
    tanggal.getUTCFullYear() === tahun && tanggal.getUTCMonth() === bulan - 1 && tanggal.getUTCDate() === hari
  );
}
