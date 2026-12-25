import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/beranda/beranda_mahasiswa.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/beranda_dosen.dart';
import 'package:bimbingan_ku/ui/dosen/kelola_slot_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/riwayat_bimbingan_dosen.dart';
import 'package:bimbingan_ku/ui/profil/profil_layar.dart';
import 'package:bimbingan_ku/ui/riwayat/logbook.dart';
import 'package:bimbingan_ku/ui/riwayat/riwayat_bimbingan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kerangka navigasi dasar aplikasi dengan bottom navigation sesuai peran aktif.
class KerangkaNavigasi extends StatefulWidget {
  const KerangkaNavigasi({super.key});

  @override
  State<KerangkaNavigasi> createState() => _KerangkaNavigasiState();
}

class _KerangkaNavigasiState extends State<KerangkaNavigasi> {
  int _indeks = 0;
  bool _pengajuanTerkirim = false;
  bool _slotDibuka = false;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final peran = context.watch<Pengaturan>().peran;
    final tab = peran == PeranPengguna.mahasiswa ? _tabMahasiswa() : _tabDosen();
    final indeksAktif = _indeks >= tab.length ? 0 : _indeks;
    final diSlot = peran == PeranPengguna.dosen && indeksAktif == _indeksSlot;
    _slotDibuka = peran == PeranPengguna.dosen && (_slotDibuka || diSlot);

    return PopScope(
      canPop: indeksAktif == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && indeksAktif != 0) _pilihTab(0);
      },
      child: Scaffold(
        backgroundColor: latarBeranda(tema),
        body: Stack(
          fit: StackFit.expand,
          children: [
            // Tetap hidup di belakang tab lain supaya isian slot yang belum disimpan tidak hilang.
            if (_slotDibuka)
              Visibility(
                key: const ValueKey('tab-slot'),
                visible: diSlot,
                maintainState: true,
                child: tab[_indeksSlot].halaman,
              ),
            if (!diSlot) tab[indeksAktif].halaman,
          ],
        ),
        bottomNavigationBar: SafeArea(
          top: false,
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(
              border: Border(
                top: BorderSide(
                  color: tema.brightness == Brightness.light
                      ? Warna.garis
                      : tema.colorScheme.outlineVariant,
                ),
              ),
            ),
            child: BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              elevation: 0,
              backgroundColor: latarBeranda(tema),
              currentIndex: indeksAktif,
              iconSize: 20,
              selectedFontSize: 11,
              unselectedFontSize: 11,
              selectedLabelStyle: const TextStyle(fontWeight: FontWeight.w700),
              selectedItemColor: tema.colorScheme.primary,
              unselectedItemColor: tema.colorScheme.onSurfaceVariant,
              items: [
                for (final t in tab) BottomNavigationBarItem(icon: Icon(t.ikon), label: t.label),
              ],
              onTap: _pilihTab,
            ),
          ),
        ),
      ),
    );
  }

  static const _indeksSlot = 1;

  void _pilihTab(int indeks) => setState(() {
    _indeks = indeks;
    _pengajuanTerkirim = false;
  });

  void _kembaliKeBerandaSetelahPengajuan() => setState(() {
    _indeks = 0;
    _pengajuanTerkirim = true;
  });

  List<_TabNavigasi> _tabMahasiswa() => [
    _TabNavigasi(
      label: 'Beranda',
      ikon: Icons.home_outlined,
      halaman: BerandaMahasiswa(
        tampilkanNavigasi: false,
        onPilihTab: _pilihTab,
        pengajuanTerkirimAwal: _pengajuanTerkirim,
      ),
    ),
    _TabNavigasi(
      label: 'Riwayat',
      ikon: Icons.grid_view_rounded,
      halaman: LayarRiwayatBimbingan(
        onPilihTab: _pilihTab,
        onPengajuanTerkirim: _kembaliKeBerandaSetelahPengajuan,
      ),
    ),
    const _TabNavigasi(label: 'Logbook', ikon: Icons.menu_book_outlined, halaman: LayarLogbook()),
    _TabNavigasi(label: 'Profil', ikon: Icons.person_outline_rounded, halaman: LayarProfil()),
  ];

  List<_TabNavigasi> _tabDosen() => [
    _TabNavigasi(
      label: 'Beranda',
      ikon: Icons.home_outlined,
      halaman: BerandaDosen(
        onKelolaSlot: () => _pilihTab(_indeksSlot),
        onPengaturan: () => _pilihTab(3),
      ),
    ),
    _TabNavigasi(
      label: 'Slot Saya',
      ikon: Icons.calendar_today_outlined,
      halaman: KelolaSlotBimbingan(aktif: _indeks == _indeksSlot),
    ),
    const _TabNavigasi(
      label: 'Riwayat',
      ikon: Icons.grid_view_rounded,
      halaman: LayarRiwayatBimbinganDosen(),
    ),
    _TabNavigasi(label: 'Profil', ikon: Icons.person_outline_rounded, halaman: LayarProfil()),
  ];
}

class _TabNavigasi {
  const _TabNavigasi({required this.label, required this.ikon, required this.halaman});

  final String label;
  final IconData ikon;
  final Widget halaman;
}
