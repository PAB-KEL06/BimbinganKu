/** Isi permintaan sebagai objek JSON, atau null jika bukan. */
export function bacaObjek(req) {
  try {
    const isi = JSON.parse(typeof req.body === 'string' ? req.body : '');
    return isi !== null && typeof isi === 'object' && !Array.isArray(isi) ? isi : null;
  } catch {
    return null;
  }
}

/** Parameter kueri sebagai teks; yang diulang memakai nilai terakhir, yang tidak ada jadi ''. */
export function kueri(req, nama) {
  const nilai = req.query[nama];
  return (Array.isArray(nilai) ? nilai.at(-1) : nilai) ?? '';
}

/** Id dari jalur: undefined jika bukan angka (rute tidak cocok), null jika terlalu besar untuk ada. */
export function idDariJalur(teks) {
  if (!/^\d+$/.test(teks)) return undefined;
  const angka = Number(teks);
  return Number.isSafeInteger(angka) ? angka : null;
}
