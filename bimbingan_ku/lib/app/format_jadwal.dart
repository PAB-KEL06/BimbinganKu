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

String formatJadwal(String tanggal, String mulai, String selesai, {bool tampilkanTahun = true}) {
  final hari = DateTime.parse(tanggal);
  final tahun = tampilkanTahun ? ' ${hari.year}' : '';
  return '${_hari[hari.weekday - 1]}, ${hari.day} ${_bulan[hari.month - 1]}$tahun'
      ' • $mulai–$selesai WIB';
}

bool jadwalBelumBerakhir(String tanggal, String selesai, DateTime sekarang) {
  final akhir = DateTime.parse('${tanggal}T${selesai.replaceAll('.', ':')}:00+07:00');
  return akhir.isAfter(sekarang);
}
