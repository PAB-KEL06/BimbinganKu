import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/beranda_mahasiswa.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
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

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final peran = context.watch<Pengaturan>().peran;
    final tab = peran == PeranPengguna.mahasiswa ? _tabMahasiswa() : _tabDosen();
    final indeksAktif = _indeks >= tab.length ? 0 : _indeks;

    return PopScope(
      canPop: indeksAktif == 0,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop && indeksAktif != 0) setState(() => _indeks = 0);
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
              onTap: (baru) => setState(() => _indeks = baru),
            ),
          ),
        ),
      ),
    );
  }

  List<_TabNavigasi> _tabMahasiswa() => const [
    _TabNavigasi(
      label: 'Beranda',
      ikon: Icons.home_outlined,
      halaman: BerandaMahasiswa(tampilkanNavigasi: false),
    ),
    _TabNavigasi(label: 'Riwayat', ikon: Icons.grid_view_rounded, halaman: _HalamanRiwayat()),
    _TabNavigasi(
      label: 'Profil',
      ikon: Icons.person_outline_rounded,
      halaman: _HalamanProfil(isDosen: false),
    ),
  ];

  List<_TabNavigasi> _tabDosen() => const [
    _TabNavigasi(label: 'Beranda', ikon: Icons.home_outlined, halaman: _HalamanBerandaDosen()),
    _TabNavigasi(
      label: 'Slot Saya',
      ikon: Icons.calendar_today_outlined,
      halaman: _HalamanSlotDosen(),
    ),
    _TabNavigasi(label: 'Riwayat', ikon: Icons.grid_view_rounded, halaman: _HalamanRiwayat()),
    _TabNavigasi(
      label: 'Profil',
      ikon: Icons.person_outline_rounded,
      halaman: _HalamanProfil(isDosen: true),
    ),
  ];
}

class _TabNavigasi {
  const _TabNavigasi({required this.label, required this.ikon, required this.halaman});

  final String label;
  final IconData ikon;
  final Widget halaman;
}

class _HalamanBerandaDosen extends StatelessWidget {
  const _HalamanBerandaDosen();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final daftar = store.daftar;
    return Scaffold(
      appBar: AppBar(title: const Text('Beranda Dosen')),
      body: store.error != null && daftar.isEmpty
          ? Center(child: Text(store.error!))
          : daftar.isEmpty
          ? const Center(child: Text('Belum ada pengajuan bimbingan.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: daftar.length,
              itemBuilder: (_, i) {
                final b = daftar[i];
                return ListTile(
                  title: Text(b.topik),
                  subtitle: Text('${b.mahasiswa} • ${b.slot.tanggal}'),
                  trailing: Text(b.status.name),
                );
              },
            ),
    );
  }
}

class _HalamanSlotDosen extends StatelessWidget {
  const _HalamanSlotDosen();

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SlotStore>();
    final slot = store.daftar;
    return Scaffold(
      appBar: AppBar(title: const Text('Slot Saya')),
      body: store.error != null && slot.isEmpty
          ? Center(child: Text(store.error!))
          : slot.isEmpty
          ? const Center(child: Text('Belum ada slot bimbingan.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: slot.length,
              itemBuilder: (_, i) {
                final s = slot[i];
                return ListTile(
                  title: Text('${s.tanggal} • ${s.jamMulai}-${s.jamSelesai}'),
                  subtitle: Text(s.lokasi),
                  trailing: Text(s.terisi ? 'Terisi' : 'Tersedia'),
                );
              },
            ),
    );
  }
}

class _HalamanRiwayat extends StatelessWidget {
  const _HalamanRiwayat();

  @override
  Widget build(BuildContext context) {
    final daftar = [...context.watch<BimbinganStore>().daftar]
      ..sort((a, b) => b.slot.tanggal.compareTo(a.slot.tanggal));
    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Bimbingan')),
      body: daftar.isEmpty
          ? const Center(child: Text('Belum ada riwayat bimbingan.'))
          : ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: daftar.length,
              itemBuilder: (_, i) {
                final b = daftar[i];
                return ListTile(
                  title: Text(b.topik),
                  subtitle: Text('${b.slot.tanggal} • ${b.status.name}'),
                );
              },
            ),
    );
  }
}

class _HalamanProfil extends StatelessWidget {
  const _HalamanProfil({required this.isDosen});

  final bool isDosen;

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
            subtitle: Text(isDosen ? pengaturan.nama : bimbingan.mahasiswa),
          ),
          if (!isDosen) ListTile(title: const Text('NIM'), subtitle: Text(bimbingan.nim)),
          SwitchListTile(
            title: const Text('Mode Dosen'),
            value: pengaturan.peran == PeranPengguna.dosen,
            onChanged: (aktif) =>
                pengaturan.ubahPeran(aktif ? PeranPengguna.dosen : PeranPengguna.mahasiswa),
          ),
        ],
      ),
    );
  }
}
