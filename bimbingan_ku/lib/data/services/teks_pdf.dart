import 'dart:math';

const _pengganti = {
  '–': '-',
  '—': '-',
  '‘': "'",
  '’': "'",
  '“': '"',
  '”': '"',
  '…': '...',
  '•': '-',
};

/// Fon bawaan PDF hanya memuat Latin-1; karakter lain diganti agar tidak hilang diam-diam.
// shortcut: emoji dan aksara non-Latin jadi '?', sertakan fon Unicode bila pengguna membutuhkannya.
String teksPdf(String teks) => [
  for (final r in teks.runes)
    _pengganti[String.fromCharCode(r)] ?? (r > 0xFF ? '?' : String.fromCharCode(r)),
].join();

/// Membungkus [teks] menjadi baris yang lebarnya menurut [ukur] tidak melebihi [lebar], lalu
/// mengelompokkannya per [maksBaris] baris. Baris tabel PDF tidak bisa terbelah antarhalaman,
/// jadi isi sel yang panjang dipecah ke beberapa baris tabel.
List<String> potongTeks(
  String teks, {
  required double lebar,
  required double Function(String) ukur,
  int maksBaris = 22,
}) {
  final spasi = ukur(' ');
  final baris = <String>[];
  for (final paragraf in teks.split('\n')) {
    var kini = '';
    var lebarKini = 0.0;
    for (var kata in paragraf.split(' ')) {
      var lebarKata = ukur(kata);
      if (lebarKata > lebar && kini.isNotEmpty) {
        baris.add(kini);
        kini = '';
      }
      while (lebarKata > lebar) {
        var akhir = 1;
        var terpakai = ukur(kata[0]);
        while (akhir < kata.length && terpakai + ukur(kata[akhir]) <= lebar) {
          terpakai += ukur(kata[akhir++]);
        }
        baris.add(kata.substring(0, akhir));
        kata = kata.substring(akhir);
        lebarKata = ukur(kata);
      }
      if (kini.isEmpty) {
        kini = kata;
        lebarKini = lebarKata;
      } else if (lebarKini + spasi + lebarKata <= lebar) {
        kini = '$kini $kata';
        lebarKini += spasi + lebarKata;
      } else {
        baris.add(kini);
        kini = kata;
        lebarKini = lebarKata;
      }
    }
    baris.add(kini);
  }
  return [
    for (var i = 0; i < baris.length; i += maksBaris)
      baris.sublist(i, min(i + maksBaris, baris.length)).join('\n'),
  ];
}
