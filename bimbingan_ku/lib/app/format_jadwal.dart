const _hari = ['Senin', 'Selasa', 'Rabu', 'Kamis', 'Jumat', 'Sabtu', 'Minggu'];
const _bulan = [
  'Januari',
  'Februari',
  'Maret',
  'April',
  'Mei',
  'Juni',
  'Juli',
  'Agustus',
  'September',
  'Oktober',
  'November',
  'Desember',
];

String formatTanggal(String tanggal) {
  final hari = DateTime.parse(tanggal);
  return '${_hari[hari.weekday - 1]}, ${hari.day} ${_bulan[hari.month - 1]} ${hari.year}';
}

String formatJadwal(
  String tanggal,
  String mulai,
  String? selesai, {
  bool tampilkanTahun = true,
  bool ringkas = false,
}) {
  final hari = DateTime.parse(tanggal);
  final namaHari = _hari[hari.weekday - 1];
  final namaBulan = _bulan[hari.month - 1];
  final jam = selesai == null ? mulai : '$mulai–$selesai';
  if (ringkas) {
    return '${namaHari.substring(0, 3)}, ${hari.day} ${namaBulan.substring(0, 3)}'
        ' • $jam';
  }
  final tahun = tampilkanTahun ? ' ${hari.year}' : '';
  return '$namaHari, ${hari.day} $namaBulan$tahun'
      ' • $jam WIB';
}

bool jadwalBelumBerakhir(String tanggal, String selesai, DateTime sekarang) {
  final akhir = DateTime.parse('${tanggal}T${selesai.replaceAll('.', ':')}:00+07:00');
  return akhir.isAfter(sekarang);
}

/// Jam slot adalah WIB (UTC+7), sama dengan aturan di server.
DateTime waktuMulai(String tanggal, String jam) =>
    DateTime.parse('${tanggal}T${jam.replaceAll('.', ':')}:00+07:00');
