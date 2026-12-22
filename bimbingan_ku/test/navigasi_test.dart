import 'dart:convert';

import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/form/form_ajukan.dart';
import 'package:bimbingan_ku/ui/profil/profil_layar.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

void main() {
  MockClient buatClientKosong() => MockClient((request) async {
    return http.Response(jsonEncode({'data': []}), 200);
  });

  testWidgets(
    'SCRUM-41 peran mahasiswa menampilkan 4 tab navigasi termasuk Logbook dan dapat dipindah',
    (tester) async {
      await tester.pumpWidget(
        BimbinganKuApp(client: buatClientKosong(), peranAwal: PeranPengguna.mahasiswa),
      );
      await tester.pumpAndSettle();
  testWidgets('SCRUM-26 form Ajukan menampilkan tombol Kembali dan kembali ke Beranda', (
    tester,
  ) async {
    await tester.pumpWidget(BimbinganKuApp(client: buatClientKosong()));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pumpAndSettle();
    expect(find.byType(FormAjukan), findsOneWidget);
    await tester.tap(find.text('‹ Kembali'));
    await tester.pumpAndSettle();
    expect(find.byType(FormAjukan), findsNothing);
  });

  testWidgets('SCRUM-29 Beranda Dosen: tombol header membuka Profil, Slot Saya tanpa tombol', (
    tester,
  ) async {
    await tester.pumpWidget(
      BimbinganKuApp(client: buatClientKosong(), peranAwal: PeranPengguna.dosen),
    );
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifikasi'), findsNothing);
    await tester.tap(find.byTooltip('Pengaturan'));
    await tester.pumpAndSettle();
    expect(find.byType(LayarProfil), findsOneWidget);
    await tester.tap(find.text('Slot Saya'));
    await tester.pumpAndSettle();
    expect(find.byTooltip('Notifikasi'), findsNothing);
  });

  testWidgets('Peran mahasiswa menampilkan 3 tab navigasi dan dapat dipindah', (tester) async {
    await tester.pumpWidget(
      BimbinganKuApp(client: buatClientKosong(), peranAwal: PeranPengguna.mahasiswa),
    );
    await tester.pumpAndSettle();

      final navBar = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
      expect(navBar.items.map((e) => e.label), ['Beranda', 'Riwayat', 'Logbook', 'Profil']);
      expect(navBar.currentIndex, 0);

      // Pastikan seluruh store terdaftar di MultiProvider.
      final elemen = tester.element(find.byType(BottomNavigationBar));
      expect(elemen.read<SlotStore>(), isNotNull);
      expect(elemen.read<BimbinganStore>(), isNotNull);
      expect(elemen.read<Pengaturan>().peran, PeranPengguna.mahasiswa);

      await tester.tap(find.text('Riwayat'));
      await tester.pumpAndSettle();
      expect(find.text('Riwayat Bimbingan'), findsOneWidget);
      expect(find.text('Logbook Bimbingan'), findsNothing);
      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);

      await tester.tap(find.text('Logbook'));
      await tester.pumpAndSettle();
      expect(find.text('Logbook Bimbingan'), findsOneWidget);
      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 2);

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();
      expect(find.text('Profil Mahasiswa'), findsOneWidget);
      expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 3);
    },
  );

  testWidgets('SCRUM-41 bilah navigasi di form Ajukan membuka Logbook dan Profil', (tester) async {
    tester.view.physicalSize = const Size(320, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(BimbinganKuApp(client: buatClientKosong()));
    await tester.pumpAndSettle();
    for (final (tab, judul) in [('Logbook', 'Logbook Bimbingan'), ('Profil', 'Profil Mahasiswa')]) {
      await tester.tap(find.text('Beranda'));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.text('Ajukan Bimbingan'));
      await tester.tap(find.text('Ajukan Bimbingan'));
      await tester.pumpAndSettle();
      final bilah = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
      expect(bilah.items.map((e) => e.label), ['Beranda', 'Riwayat', 'Logbook', 'Profil']);
      // Tanpa ini Flutter memakai tipe shifting untuk 4 tab dan menyembunyikan label.
      expect(bilah.type, BottomNavigationBarType.fixed);
      await tester.tap(find.text(tab));
      await tester.pumpAndSettle();
      expect(find.text(judul), findsOneWidget);
    }
  });

  testWidgets('Peran dosen menampilkan 4 tab navigasi dan dapat dipindah', (tester) async {
    await tester.pumpWidget(
      BimbinganKuApp(client: buatClientKosong(), peranAwal: PeranPengguna.dosen),
    );
    await tester.pumpAndSettle();

    final navBar = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
    expect(navBar.items.length, 4);
    expect(navBar.items.map((e) => e.label), ['Beranda', 'Slot Saya', 'Riwayat', 'Profil']);
    expect(navBar.currentIndex, 0);
    expect(find.text('Beranda Dosen'), findsOneWidget);

    await tester.tap(
      find.descendant(of: find.byType(BottomNavigationBar), matching: find.text('Slot Saya')),
    );
    await tester.pumpAndSettle();
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Bimbingan Dosen'), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 2);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Dosen'), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 3);
  });
}
