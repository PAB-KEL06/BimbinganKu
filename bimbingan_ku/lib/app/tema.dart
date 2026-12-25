import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:material_ui/material_ui.dart';

/// Sumber kebenaran desain BimbinganKu: warna, tipografi, dan spacing.
/// Pemilik: anggota E. Layar memakai token ini lewat `Theme.of(context)` atau
/// helper di berkas ini, bukan warna/font literal.
class Warna {
  const Warna._();

  static const putih = Color(0xFFFFFFFF);
  static const merahUtama = Color(0xFFE4002B); // tombol utama, aksen
  static const merahTerang = Color(0xFFFF6B74); // teks dan ikon merah di mode gelap (4,5:1)
  static const merahTua = Color(0xFFA6192E); // tombol ditekan
  static const abuTua = Color(0xFF55565B); // teks isi
  // Di Figma abu redup bernilai #959597 (kontras 2,99:1 di putih). Dipakai #6B6C70 (5,24:1)
  // agar teks kecil lolos kontras 4,5:1.
  static const abuRedup = Color(0xFF6B6C70);
  static const latar = Color(0xFFF7F7F8);
  static const garis = Color(0xFFE7E7EA);

  // Status bimbingan. Latar adalah perkiraan dari Figma, sesuaikan jika perlu.
  static const diajukanTeks = Color(0xFF8A5C00);
  static const diajukanLatar = Color(0xFFFFF1CC);
  static const disetujuiTeks = Color(0xFF187A43);
  static const disetujuiLatar = Color(0xFFE8F5EC);
  static const ditolakTeks = Color(0xFFB42318);
  static const ditolakLatar = Color(0xFFFDE8E6);
  static const selesaiTeks = Color(0xFF55565B);
  static const selesaiLatar = Color(0xFFEEEEF0);
  // Dibatalkan sengaja dibedakan dari Ditolak dan Selesai.
  static const dibatalkanTeks = Color(0xFF3F5A7D);
  static const dibatalkanLatar = Color(0xFFEEF2F7);
}

/// Skala spacing standar. `xs`–`xxl` untuk jarak antar-elemen, sisanya untuk
/// pola berulang (margi layar, kartu, chip, dan tombol utama).
class Ruang {
  const Ruang._();

  static const double xs = 2;
  static const double s = 4;
  static const double m = 8;
  static const double l = 12;
  static const double xl = 16;
  static const double xxl = 24;

  static const double tepi = 18;
  static const double kartu = 14;
  static const double sudut = 14;
  static const double sudutChip = 20;
  static const double tinggiTombol = 52;

  static const EdgeInsets halaman = EdgeInsets.fromLTRB(tepi, 0, tepi, xxl);
  static const EdgeInsets isiKartu = EdgeInsets.all(kartu);
  static const EdgeInsets isiChip = EdgeInsets.symmetric(horizontal: kartu, vertical: s);
  static const EdgeInsets daftar = EdgeInsets.fromLTRB(xl, s, xl, xxl);
}

/// Skala tipografi yang digabungkan ke `textTheme` Material 3 di [buatTema].
/// fontFamily tidak ditentukan agar font sistem platform dipakai (tanpa aset font).
class Tipografi {
  const Tipografi._();

  static const TextTheme teks = TextTheme(
    headlineSmall: TextStyle(fontSize: 24, fontWeight: FontWeight.w800),
    titleLarge: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
    titleMedium: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
    titleSmall: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    bodyLarge: TextStyle(fontSize: 16),
    bodyMedium: TextStyle(fontSize: 14),
    bodySmall: TextStyle(fontSize: 12),
    labelLarge: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
    labelMedium: TextStyle(fontSize: 12, fontWeight: FontWeight.w800),
    labelSmall: TextStyle(fontSize: 11, fontWeight: FontWeight.w700),
  );
}

/// Pasangan warna (teks, latar) untuk chip status bimbingan.
(Color, Color) warnaStatus(String status) => switch (status) {
  'diajukan' => (Warna.diajukanTeks, Warna.diajukanLatar),
  'disetujui' => (Warna.disetujuiTeks, Warna.disetujuiLatar),
  'ditolak' => (Warna.ditolakTeks, Warna.ditolakLatar),
  'dibatalkan' => (Warna.dibatalkanTeks, Warna.dibatalkanLatar),
  'selesai' => (Warna.selesaiTeks, Warna.selesaiLatar),
  _ => (Warna.selesaiTeks, Warna.selesaiLatar),
};

/// Versi typed dari [warnaStatus] agar layar tidak mengirim string bebas.
(Color, Color) warnaStatusBimbingan(StatusBimbingan status) => warnaStatus(status.name);

Color latarAplikasi(ThemeData tema) => tema.scaffoldBackgroundColor;
Color permukaanAplikasi(ThemeData tema) => tema.colorScheme.surface;
Color panelAplikasi(ThemeData tema) =>
    tema.brightness == Brightness.light ? Warna.latar : tema.colorScheme.surfaceContainerHigh;
Color garisAplikasi(ThemeData tema) =>
    tema.brightness == Brightness.light ? Warna.garis : tema.colorScheme.outlineVariant;

/// Label navigasi bawah: tebal saat aktif, reguler saat tidak aktif.
TextStyle? labelNavigasi(ThemeData tema, {required bool aktif}) => aktif
    ? tema.textTheme.labelSmall
    : tema.textTheme.labelSmall?.copyWith(fontWeight: FontWeight.w400);

/// Chip filter: terpilih memakai merah merek, sesuai desain 04.
ChipThemeData _temaChip(ColorScheme skema, {required bool gelap}) {
  // Di Figma teks terpilih #E4002B; di atas latar merah muda dipakai merahTua agar lolos 4,5:1.
  final teksTerpilih = gelap ? skema.onPrimaryContainer : Warna.merahTua;
  return ChipThemeData(
    showCheckmark: false,
    selectedColor: gelap ? skema.primaryContainer : Warna.ditolakLatar,
    labelStyle: Tipografi.teks.labelLarge?.copyWith(
      color: WidgetStateColor.resolveWith(
        (s) => s.contains(WidgetState.selected) ? teksTerpilih : skema.onSurfaceVariant,
      ),
    ),
    side: WidgetStateBorderSide.resolveWith(
      (s) => BorderSide(
        color: s.contains(WidgetState.selected)
            ? (gelap ? teksTerpilih : skema.primary)
            : (gelap ? skema.outlineVariant : Warna.garis),
      ),
    ),
    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
  );
}

/// Tema terpusat yang dipasang di `MaterialApp` (light dan dark).
ThemeData buatTema(Brightness kecerahan) {
  final gelap = kecerahan == Brightness.dark;
  final skema = ColorScheme.fromSeed(seedColor: Warna.merahUtama, brightness: kecerahan).copyWith(
    primary: gelap ? Warna.merahTerang : Warna.merahUtama,
    onPrimary: gelap ? null : Warna.putih,
    error: gelap ? null : Warna.ditolakTeks,
    surface: gelap ? null : Warna.putih,
    // Latar dialog bawaan kemerahan membuat tombol merah hanya 3,95:1.
    surfaceContainerHigh: gelap ? null : Warna.putih,
    onSurface: gelap ? null : Warna.abuTua,
    onSurfaceVariant: gelap ? null : Warna.abuRedup,
  );
  return ThemeData(
    useMaterial3: true,
    colorScheme: skema,
    textTheme: Tipografi.teks,
    scaffoldBackgroundColor: skema.surface,
    chipTheme: _temaChip(skema, gelap: gelap),
    filledButtonTheme: FilledButtonThemeData(
      style: FilledButton.styleFrom(
        backgroundColor: Warna.merahUtama,
        foregroundColor: Warna.putih,
      ),
    ),
    inputDecorationTheme: const InputDecorationTheme(
      border: OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(Ruang.sudut))),
    ),
  );
}
