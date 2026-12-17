import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  group('TampilanError', () {
    testWidgets('menampilkan pesan dan memanggil callback saat Coba lagi ditekan', (tester) async {
      var dipanggil = 0;

      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: Scaffold(
            body: TampilanError(
              pesan: 'Gagal memuat data',
              onCobaLagi: () => dipanggil++,
            ),
          ),
        ),
      );

      expect(find.text('Gagal memuat data'), findsOneWidget);
      expect(find.text('Coba lagi'), findsOneWidget);

      await tester.tap(find.text('Coba lagi'));
      await tester.pump();

      expect(dipanggil, 1);
    });
  });

  group('TampilanKosong', () {
    testWidgets('menampilkan pesan kosong', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: const Scaffold(body: TampilanKosong(pesan: 'Belum ada data.')),
        ),
      );

      expect(find.text('Belum ada data.'), findsOneWidget);
    });
  });

  group('TampilanMemuat', () {
    testWidgets('menampilkan skeleton memuat', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: const Scaffold(
            body: TampilanMemuat(keyWidget: Key('memuat-test'), jumlah: 3),
          ),
        ),
      );

      expect(find.byKey(const Key('memuat-test')), findsOneWidget);
    });
  });

  group('ChipStatusBimbingan', () {
    for (final status in StatusBimbingan.values) {
      testWidgets('status ${status.name} menampilkan label dan warna tema', (tester) async {
        final (teks, latar) = warnaStatusBimbingan(status);

        await tester.pumpWidget(
          MaterialApp(
            theme: buatTema(Brightness.light),
            home: Scaffold(body: Center(child: ChipStatusBimbingan(status: status))),
          ),
        );

        final label = '${status.name[0].toUpperCase()}${status.name.substring(1)}';
        expect(find.text(label), findsOneWidget);

        final chip = find.byType(ChipStatusBimbingan);
        final box = tester.widget<DecoratedBox>(
          find.descendant(of: chip, matching: find.byType(DecoratedBox)),
        );
        expect((box.decoration as BoxDecoration).color, latar);

        final text = tester.widget<Text>(find.descendant(of: chip, matching: find.byType(Text)));
        expect(text.style?.color, teks);
      });
    }
  });

  group('BottomNavBimbingan', () {
    testWidgets('menampilkan 3 tab mahasiswa', (tester) async {
      var dipilih = -1;
      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: Scaffold(
            bottomNavigationBar: BottomNavBimbingan(
              items: const [
                NavItemBimbingan(label: 'Beranda', icon: Icons.home_outlined),
                NavItemBimbingan(label: 'Riwayat', icon: Icons.grid_view_rounded),
                NavItemBimbingan(label: 'Profil', icon: Icons.person_outline_rounded),
              ],
              currentIndex: 0,
              onTap: (i) => dipilih = i,
            ),
          ),
        ),
      );

      expect(find.text('Beranda'), findsOneWidget);
      expect(find.text('Riwayat'), findsOneWidget);
      expect(find.text('Profil'), findsOneWidget);
      final bar = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
      expect(bar.items.length, 3);

      await tester.tap(find.text('Riwayat'));
      expect(dipilih, 1);
    });

    testWidgets('menampilkan 4 tab dosen', (tester) async {
      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: Scaffold(
            bottomNavigationBar: BottomNavBimbingan(
              items: const [
                NavItemBimbingan(label: 'Beranda', icon: Icons.home_outlined),
                NavItemBimbingan(label: 'Slot Saya', icon: Icons.calendar_today_outlined),
                NavItemBimbingan(label: 'Riwayat', icon: Icons.grid_view_rounded),
                NavItemBimbingan(label: 'Profil', icon: Icons.person_outline_rounded),
              ],
              currentIndex: 1,
              onTap: (_) {},
            ),
          ),
        ),
      );

      final bar = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
      expect(bar.items.length, 4);
      expect(bar.currentIndex, 1);
      expect(find.text('Slot Saya'), findsOneWidget);
    });
  });

  group('KartuBimbingan', () {
    testWidgets('menampilkan topik, jadwal, lokasi, dan status', (tester) async {
      final bimbingan = Bimbingan(
        id: 1,
        slotId: 1,
        slot: const JadwalBimbingan(
          tanggal: '2099-12-14',
          jamMulai: '09.00',
          jamSelesai: '10.00',
          lokasi: 'Ruang 1',
        ),
        mahasiswa: 'Mahasiswa Contoh',
        nim: '0000000000',
        topik: 'Revisi Bab 3',
        tautanDokumen: null,
        status: StatusBimbingan.diajukan,
        alasanTolak: null,
        catatan: null,
        tindakLanjut: const [],
        dibuat: '2024-11-20T09:00:00Z',
        diubah: '2024-11-20T09:00:00Z',
        kesiapan: null,
      );

      await tester.pumpWidget(
        MaterialApp(
          theme: buatTema(Brightness.light),
          home: Scaffold(body: KartuBimbingan(bimbingan: bimbingan)),
        ),
      );

      expect(find.text('Revisi Bab 3'), findsOneWidget);
      expect(find.textContaining('Ruang 1'), findsOneWidget);
      expect(find.text('Diajukan'), findsOneWidget);
      expect(find.byType(ChipStatusBimbingan), findsOneWidget);
    });
  });
}
