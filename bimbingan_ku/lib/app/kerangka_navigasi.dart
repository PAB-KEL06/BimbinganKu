import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/beranda_mahasiswa.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/beranda_dosen.dart';
import 'package:bimbingan_ku/ui/dosen/kelola_slot_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/riwayat_bimbingan_dosen.dart';
import 'package:bimbingan_ku/ui/profil/profil_layar.dart';
import 'package:bimbingan_ku/ui/riwayat/riwayat_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/tampilan_state.dart';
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
      halaman: LayarProfil(),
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
      halaman: LayarRiwayatBimbinganDosen(),
      halaman: LayarRiwayatBimbingan(bisaBukaDetail: false),
    ),
    _TabNavigasi(
      label: 'Profil',
      ikon: Icons.person_outline_rounded,
      halaman: _HalamanProfil(isDosen: true, onUbahPeran: _ubahPeran),
      halaman: LayarProfil(),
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
      appBar: AppBar(
        title: const Text('Beranda Dosen'),
        actions: [
          IconButton(
            tooltip: 'Notifikasi',
            icon: const Icon(Icons.notifications_none_rounded),
            onPressed: () => Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LayarProfil(tampilkanTombolKembali: true),
              ),
            ),
          ),
        ],
      ),
      appBar: AppBar(title: const Text('Beranda Dosen')),
      body: store.memuat && daftar.isEmpty
          ? const TampilanMemuat(keyWidget: Key('beranda-dosen-memuat'))
          : store.error != null && daftar.isEmpty
          ? TampilanError(pesan: store.error!, onCobaLagi: store.muat)
          : daftar.isEmpty
          ? const TampilanKosong(pesan: 'Belum ada pengajuan bimbingan.')
          : RefreshIndicator(
              onRefresh: store.muat,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(Ruang.xl),
                itemCount: daftar.length,
                separatorBuilder: (_, _) => const SizedBox(height: Ruang.m),
                itemBuilder: (_, i) {
                  final b = daftar[i];
                  return ListTile(
                    title: Text(b.topik),
                    subtitle: Text('${b.mahasiswa} - ${b.slot.tanggal}'),
                    trailing: Text(b.status.name),
                  );
                },
              ),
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
      body: store.memuat && slot.isEmpty
          ? const TampilanMemuat(keyWidget: Key('slot-dosen-memuat'))
          : store.error != null && slot.isEmpty
          ? TampilanError(pesan: store.error!, onCobaLagi: store.muat)
          : slot.isEmpty
          ? const TampilanKosong(pesan: 'Belum ada slot bimbingan.')
          : RefreshIndicator(
              onRefresh: store.muat,
              child: ListView.separated(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.all(Ruang.xl),
                itemCount: slot.length,
                separatorBuilder: (_, _) => const SizedBox(height: Ruang.m),
                itemBuilder: (_, i) {
                  final s = slot[i];
                  return ListTile(
                    title: Text('${s.tanggal} - ${s.jamMulai}-${s.jamSelesai}'),
                    subtitle: Text(s.lokasi),
                    trailing: Text(s.terisi ? 'Terisi' : 'Tersedia'),
                  );
                },
              ),
            ),
    );
  }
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
        padding: const EdgeInsets.all(Ruang.xl),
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
          SwitchListTile(
            title: const Text('Notifikasi status bimbingan'),
            value: pengaturan.notifikasiStatus,
            onChanged: pengaturan.aturNotifikasiStatus,
          ),
          SwitchListTile(
            title: const Text('Pengingat sehari sebelum jadwal'),
            value: pengaturan.pengingatH1,
            onChanged: pengaturan.aturPengingatH1,
          ),
          if (context.read<SesiLogin?>() case final sesi?)
            ListTile(
              leading: const Icon(Icons.logout),
              title: const Text('Keluar'),
              onTap: sesi.keluar,
            ),
        ],
      ),
    );
  }
}
