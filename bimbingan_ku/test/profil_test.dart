import 'dart:convert';

import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

class _PrefsRusak extends Fake implements SharedPreferences {
  @override
  Future<bool> setBool(String key, bool value) async => throw StateError('disk penuh');
}

MockClient _clientKosong() => MockClient((_) async => http.Response(jsonEncode({'data': []}), 200));

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  group('Pengaturan SharedPreferences', () {
    test('SCRUM-38 galat penyimpanan dicatat dan state tetap berubah', () async {
      final catatan = <String?>[];
      final asli = debugPrint;
      debugPrint = (pesan, {wrapWidth}) => catatan.add(pesan);
      addTearDown(() => debugPrint = asli);
      final pengaturan = Pengaturan(prefs: _PrefsRusak());

      pengaturan.aturNotifikasiStatus(false);
      await Future<void>.delayed(Duration.zero);

      expect(pengaturan.notifikasiStatus, isFalse);
      expect(catatan.single, contains('Pengaturan gagal disimpan'));
    });

    test('memuat dan menyimpan peran, nama, serta sakelar notifikasi', () async {
      SharedPreferences.setMockInitialValues({
        Pengaturan.kunciPeran: 'dosen',
        Pengaturan.kunciNama: 'Dr. Rina Amelia',
        Pengaturan.kunciNotifikasiStatus: false,
        Pengaturan.kunciPengingatH1: false,
      });

      final dimuat = await Pengaturan.muat();
      expect(dimuat.peran, PeranPengguna.dosen);
      expect(dimuat.nama, 'Dr. Rina Amelia');
      expect(dimuat.notifikasiStatus, isFalse);
      expect(dimuat.pengingatH1, isFalse);

      await dimuat.simpanProfil(peran: PeranPengguna.mahasiswa, nama: 'Aulia Rahman');
      dimuat.aturNotifikasiStatus(true);
      dimuat.aturPengingatH1(true);

      final dimuatUlang = await Pengaturan.muat();
      expect(dimuatUlang.peran, PeranPengguna.mahasiswa);
      expect(dimuatUlang.nama, 'Aulia Rahman');
      expect(dimuatUlang.notifikasiStatus, isTrue);
      expect(dimuatUlang.pengingatH1, isTrue);
    });
  });

  group('LayarProfil widget', () {
    testWidgets(
      'mengganti peran dari Mahasiswa ke Dosen dan menyimpan mengubah navigasi ke kerangka dosen (06b)',
      (tester) async {
        final pengaturan = await Pengaturan.muat(namaDefault: 'Mahasiswa Contoh');
        await tester.pumpWidget(
          BimbinganKuApp(client: _clientKosong(), pengaturanAwal: pengaturan),
        );
        await tester.pumpAndSettle();

        // Awalnya Mahasiswa (4 tab)
        expect(
          tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar)).items.length,
          4,
        );

        await tester.tap(find.text('Profil'));
        await tester.pumpAndSettle();

        expect(find.text('Profil Mahasiswa'), findsOneWidget);
        expect(find.text('Mode Mahasiswa'), findsOneWidget);

        // Pilih peran Dosen dan ubah nama pengguna
        await tester.tap(find.text('Dosen'));
        await tester.enterText(find.byKey(const Key('input-nama-pengguna')), 'Dr. Rina Amelia');
        await tester.drag(find.byType(ListView).first, const Offset(0, -300));
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tombol-simpan-profil')));
        await tester.pumpAndSettle();

        expect(pengaturan.peran, PeranPengguna.dosen);
        expect(pengaturan.nama, 'Dr. Rina Amelia');

        // Kerangka navigasi berubah ke dosen (4 tab)
        final navBar = tester.widget<BottomNavigationBar>(find.byType(BottomNavigationBar));
        expect(navBar.items.length, 4);
        expect(navBar.items.map((e) => e.label), ['Beranda', 'Slot Saya', 'Riwayat', 'Profil']);

        // Tetap di tab Profil pada kerangka dosen -> varian 06b tampil
        expect(navBar.currentIndex, 3);
        await tester.drag(find.byType(ListView).first, const Offset(0, 300));
        await tester.pumpAndSettle();
        expect(find.text('Profil Dosen'), findsOneWidget);
        expect(find.text('Mode Dosen Pembimbing'), findsOneWidget);
        expect(find.text('Peran aktif: Dosen Pembimbing'), findsOneWidget);

        // Terpersistensi ke SharedPreferences
        final prefsUlang = await Pengaturan.muat();
        expect(prefsUlang.peran, PeranPengguna.dosen);
        expect(prefsUlang.nama, 'Dr. Rina Amelia');
      },
    );

    testWidgets('mematikan sakelar notifikasi memperbarui Pengaturan dan menahan notifikasi', (
      tester,
    ) async {
      final pengaturan = await Pengaturan.muat();
      final layanan = NotifikasiCatat();
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 1, 8, 0),
      );

      await tester.pumpWidget(BimbinganKuApp(client: _clientKosong(), pengaturanAwal: pengaturan));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      await tester.ensureVisible(find.text('Notifikasi Perubahan Status'));
      await tester.tap(find.text('Notifikasi Perubahan Status'));
      await tester.pumpAndSettle();

      expect(pengaturan.notifikasiStatus, isFalse);

      // Pastikan PengawasNotifikasiBimbingan memakai nilai terbaru dari Pengaturan
      const contohAwal = Bimbingan(
        id: 1,
        slotId: 1,
        slot: JadwalBimbingan(
          tanggal: '2026-05-10',
          jamMulai: '09.00',
          jamSelesai: '09.30',
          lokasi: 'Ruang 1',
        ),
        mahasiswa: 'Aulia',
        nim: '123',
        topik: 'Topik',
        tautanDokumen: null,
        status: StatusBimbingan.diajukan,
        alasanTolak: null,
        catatan: null,
        tindakLanjut: [],
        dibuat: '2026-05-01T08:00:00Z',
        diubah: '2026-05-01T08:00:00Z',
        kesiapan: null,
      );
      const contohBerubah = Bimbingan(
        id: 1,
        slotId: 1,
        slot: JadwalBimbingan(
          tanggal: '2026-05-10',
          jamMulai: '09.00',
          jamSelesai: '09.30',
          lokasi: 'Ruang 1',
        ),
        mahasiswa: 'Aulia',
        nim: '123',
        topik: 'Topik',
        tautanDokumen: null,
        status: StatusBimbingan.disetujui,
        alasanTolak: null,
        catatan: null,
        tindakLanjut: [],
        dibuat: '2026-05-01T08:00:00Z',
        diubah: '2026-05-01T08:00:00Z',
        kesiapan: null,
      );

      await pengawas.perbarui([contohAwal]);
      await pengawas.perbarui([contohBerubah]);
      expect(layanan.jumlah, 0);
      expect(pengawas.statusTerakhir[1], StatusBimbingan.disetujui);
    });

    testWidgets('validasi nama pengguna kosong dan pintasan ikon lonceng di Beranda', (
      tester,
    ) async {
      await tester.pumpWidget(BimbinganKuApp(client: _clientKosong()));
      await tester.pumpAndSettle();

      // Buka dari ikon lonceng di Beranda -> Atur Notifikasi
      await tester.tap(find.byTooltip('Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Atur Notifikasi'), findsOneWidget);

      await tester.tap(find.text('Atur Notifikasi'));
      await tester.pumpAndSettle();
      expect(find.text('Profil Mahasiswa'), findsOneWidget);

      // Kosongkan nama lalu simpan -> muncul pesan validasi
      await tester.enterText(find.byKey(const Key('input-nama-pengguna')), '   ');
      await tester.drag(find.byType(ListView).first, const Offset(0, -300));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('tombol-simpan-profil')));
      await tester.pumpAndSettle();

      expect(find.text('Nama pengguna wajib diisi.'), findsOneWidget);
      final elemen = tester.element(find.byKey(const Key('input-nama-pengguna')));
      expect(elemen.read<Pengaturan>().nama, 'Mahasiswa Contoh');
    });
  });
}
