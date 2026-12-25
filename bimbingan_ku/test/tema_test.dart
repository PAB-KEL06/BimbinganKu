import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';

/// Rasio kontras WCAG antara dua warna.
double _kontras(Color a, Color b) {
  final (x, y) = (a.computeLuminance() + 0.05, b.computeLuminance() + 0.05);
  return x > y ? x / y : y / x;
}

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

    test('Teks galat terbaca di latar, kartu, dan dialog pada kedua mode', () {
      for (final kecerahan in Brightness.values) {
        final skema = buatTema(kecerahan).colorScheme;
        for (final latar in [skema.surface, skema.surfaceContainerHigh]) {
          expect(_kontras(skema.error, latar), greaterThanOrEqualTo(4.5), reason: '$kecerahan');
        }
      }
    });

    test('Teks merah dan isi tombol terbaca pada kedua mode', () {
      for (final kecerahan in Brightness.values) {
        final tema = buatTema(kecerahan);
        final skema = tema.colorScheme;
        for (final latar in [skema.surface, skema.surfaceContainerHigh]) {
          expect(_kontras(skema.primary, latar), greaterThanOrEqualTo(4.5), reason: '$kecerahan');
        }
        expect(_kontras(skema.onPrimary, skema.primary), greaterThanOrEqualTo(4.5));

        final tombol = tema.filledButtonTheme.style;
        expect(tombol?.backgroundColor?.resolve({}), Warna.merahUtama);
        expect(tombol?.foregroundColor?.resolve({}), Warna.putih);
      }
    });

    testWidgets('SCRUM-30 keterangan Kelola Slot terbaca pada kedua mode', (tester) async {
      final klien = MockClient((_) async => http.Response('{"data": []}', 200));
      addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
      for (final kecerahan in Brightness.values) {
        tester.platformDispatcher.platformBrightnessTestValue = kecerahan;
        await tester.pumpWidget(
          BimbinganKuApp(key: UniqueKey(), client: klien, peranAwal: PeranPengguna.dosen),
        );
        await tester.pumpAndSettle();
        await tester.tap(find.text('Slot Saya').last);
        await tester.pumpAndSettle();
        final teks = find.text('Tentukan waktu yang dapat dipilih mahasiswa.');
        final warna = tester
            .widget<RichText>(find.descendant(of: teks, matching: find.byType(RichText)))
            .text
            .style!
            .color!;
        final latar = Theme.of(tester.element(teks)).scaffoldBackgroundColor;
        expect(latar.computeLuminance() < 0.5, kecerahan == Brightness.dark);
        expect(_kontras(warna, latar), greaterThanOrEqualTo(4.5), reason: '$kecerahan');
      }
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
