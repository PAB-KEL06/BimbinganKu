import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('Token tema', () {
    test('Tema terang memakai warna dan tipografi dari tema.dart', () {
      final tema = buatTema(Brightness.light);

      expect(tema.useMaterial3, isTrue);
      expect(tema.colorScheme.primary, Warna.merahUtama);
      expect(tema.colorScheme.surface, Warna.putih);
      expect(tema.colorScheme.onSurface, Warna.abuTua);
      expect(tema.colorScheme.onSurfaceVariant, Warna.abuRedup);
      expect(tema.colorScheme.error, Warna.ditolakTeks);
      expect(tema.scaffoldBackgroundColor, Warna.putih);
      expect(tema.textTheme.titleLarge?.fontSize, 20);
      expect(tema.textTheme.titleLarge?.fontWeight, FontWeight.w800);
      expect(tema.textTheme.labelSmall?.fontSize, 11);
      expect(Ruang.halaman, const EdgeInsets.fromLTRB(18, 0, 18, 24));
      expect(garisAplikasi(tema), Warna.garis);
      expect(panelAplikasi(tema), Warna.latar);
    });

    test('Tema gelap tetap memakai tipografi yang sama dengan skema gelap', () {
      final tema = buatTema(Brightness.dark);

      expect(tema.colorScheme.brightness, Brightness.dark);
      expect(tema.colorScheme.surface, isNot(Warna.putih));
      expect(tema.scaffoldBackgroundColor, tema.colorScheme.surface);
      expect(tema.textTheme.titleLarge?.fontSize, 20);
      expect(garisAplikasi(tema), tema.colorScheme.outlineVariant);
      expect(panelAplikasi(tema), tema.colorScheme.surfaceContainerHigh);
    });

    test('warnaStatus memetakan kelima status ke token tema', () {
      expect(warnaStatus('diajukan'), (Warna.diajukanTeks, Warna.diajukanLatar));
      expect(warnaStatus('disetujui'), (Warna.disetujuiTeks, Warna.disetujuiLatar));
      expect(warnaStatus('ditolak'), (Warna.ditolakTeks, Warna.ditolakLatar));
      expect(warnaStatus('selesai'), (Warna.selesaiTeks, Warna.selesaiLatar));
      expect(warnaStatus('dibatalkan'), (Warna.dibatalkanTeks, Warna.dibatalkanLatar));

      for (final status in StatusBimbingan.values) {
        expect(warnaStatusBimbingan(status), warnaStatus(status.name));
      }
    });
  });

  group('ChipStatusBimbingan', () {
    for (final status in StatusBimbingan.values) {
      testWidgets('status ${status.name} memakai warna dari tema', (tester) async {
        final (teks, latar) = warnaStatusBimbingan(status);
        await tester.pumpWidget(
          MaterialApp(
            theme: buatTema(Brightness.light),
            home: Scaffold(
              body: Center(child: ChipStatusBimbingan(status: status)),
            ),
          ),
        );

        final chip = find.byType(ChipStatusBimbingan);
        final dekorasi = tester.widget<DecoratedBox>(
          find.descendant(of: chip, matching: find.byType(DecoratedBox)),
        );
        expect((dekorasi.decoration as BoxDecoration).color, latar);

        final label = tester.widget<Text>(find.descendant(of: chip, matching: find.byType(Text)));
        expect(label.style?.color, teks);
        expect(label.style?.fontWeight, FontWeight.w700);
      });
    }
  });

  testWidgets('Layar contoh mengikuti tipografi dan warna tema terpusat', (tester) async {
    final tema = buatTema(Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: tema,
        home: const Scaffold(
          body: RingkasanBeranda(
            nama: 'Uji',
            jadwalAktif: 1,
            tindakLanjut: 2,
            tampilkanKartu: false,
          ),
        ),
      ),
    );

    final sapaan = tester.widget<Text>(find.text('Halo, Uji! 👋'));
    expect(sapaan.style?.fontSize, tema.textTheme.titleLarge?.fontSize);
    expect(sapaan.style?.fontWeight, FontWeight.w800);
  });

  testWidgets('Aplikasi memakai lokalisasi Indonesia untuk dialog bawaan', (tester) async {
    late MaterialLocalizations teks;
    await tester.pumpWidget(
      AplikasiBimbinganKu(
        home: Builder(
          builder: (context) {
            teks = MaterialLocalizations.of(context);
            return const SizedBox();
          },
        ),
      ),
    );

    expect(teks.cancelButtonLabel, 'Batal');
    expect(teks.formatFullDate(DateTime(2026, 12, 28)), 'Senin, 28 Desember 2026');
  });
}
