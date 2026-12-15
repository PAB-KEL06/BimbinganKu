import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/beranda/beranda_mahasiswa.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/beranda_dosen.dart';
import 'package:bimbingan_ku/ui/dosen/kelola_slot_bimbingan.dart';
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final peran = context.watch<Pengaturan>().peran;
    final tab = peran == PeranPengguna.mahasiswa ? _tabMahasiswa() : _tabDosen();
    final indeksAktif = _indeks >= tab.length ? 0 : _indeks;

    return PopScope(
      canPop: indeksAktif == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && indeksAktif != 0) _pilihTab(0);
      },
      child: Scaffold(
        backgroundColor: latarBeranda(tema),
        body: tab[indeksAktif].halaman,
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

  void _pilihTab(int indeks) => setState(() {
    _indeks = indeks;
    _pengajuanTerkirim = false;
  });

  void _kembaliKeBerandaSetelahPengajuan() => setState(() {
    _indeks = 0;
    _pengajuanTerkirim = true;
  });

  void _ubahPeran(PeranPengguna peran) {
    _pilihTab(0);
    context.read<Pengaturan>().ubahPeran(peran);
  }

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
    _TabNavigasi(
      label: 'Profil',
      ikon: Icons.person_outline_rounded,
      halaman: _HalamanProfil(isDosen: false, onUbahPeran: _ubahPeran),
    ),
  ];

  List<_TabNavigasi> _tabDosen() => [
    _TabNavigasi(
      label: 'Beranda',
      ikon: Icons.home_outlined,
      halaman: BerandaDosen(onKelolaSlot: () => _pilihTab(1), onPengaturan: () => _pilihTab(3)),
    ),
    const _TabNavigasi(
      label: 'Slot Saya',
      ikon: Icons.calendar_today_outlined,
      halaman: KelolaSlotBimbingan(),
    ),
    const _TabNavigasi(
      label: 'Riwayat',
      ikon: Icons.grid_view_rounded,
      halaman: LayarRiwayatBimbingan(bisaBukaDetail: false),
    ),
    _TabNavigasi(
      label: 'Profil',
      ikon: Icons.person_outline_rounded,
      halaman: _HalamanProfil(isDosen: true, onUbahPeran: _ubahPeran),
    ),
  ];
}

class _TabNavigasi {
  const _TabNavigasi({required this.label, required this.ikon, required this.halaman});

  final String label;
  final IconData ikon;
  final Widget halaman;
}

class _HalamanProfil extends StatelessWidget {
  const _HalamanProfil({required this.isDosen, required this.onUbahPeran});

  final bool isDosen;
  final ValueChanged<PeranPengguna> onUbahPeran;

  @override
  Widget build(BuildContext context) {
    final bimbingan = context.watch<BimbinganStore>();
    final pengaturan = context.watch<Pengaturan>();
    return Scaffold(
      appBar: AppBar(title: Text(isDosen ? 'Profil Dosen' : 'Profil Mahasiswa')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          ListTile(
            title: const Text('Nama'),
            subtitle: Text(isDosen ? bimbingan.dosen : bimbingan.mahasiswa),
          ),
          if (!isDosen) ListTile(title: const Text('NIM'), subtitle: Text(bimbingan.nim)),
          SwitchListTile(
            title: const Text('Mode Dosen'),
            value: pengaturan.peran == PeranPengguna.dosen,
            onChanged: (aktif) =>
                onUbahPeran(aktif ? PeranPengguna.dosen : PeranPengguna.mahasiswa),
          ),
        ],
      ),
    );
  }
}
