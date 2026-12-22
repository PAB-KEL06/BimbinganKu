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
    expect(navBar.items.length, 3);
    expect(navBar.items.map((e) => e.label), ['Beranda', 'Riwayat', 'Profil']);
    expect(navBar.currentIndex, 0);

    // Pastikan seluruh store terdaftar di MultiProvider.
    final elemen = tester.element(find.byType(BottomNavigationBar));
    expect(elemen.read<SlotStore>(), isNotNull);
    expect(elemen.read<BimbinganStore>(), isNotNull);
    expect(elemen.read<Pengaturan>().peran, PeranPengguna.mahasiswa);

    await tester.tap(find.text('Riwayat'));
    await tester.pumpAndSettle();
    expect(find.text('Riwayat Bimbingan'), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 1);

    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    expect(find.text('Profil Mahasiswa'), findsOneWidget);
    expect(tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).currentIndex, 2);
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
