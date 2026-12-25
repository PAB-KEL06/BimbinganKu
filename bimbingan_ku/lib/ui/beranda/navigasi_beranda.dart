import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/profil/profil_layar.dart';
import 'package:bimbingan_ku/ui/riwayat/logbook.dart';
import 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Kompatibel untuk pemanggil lama; warna diambil dari tema terpusat.
Color latarBeranda(ThemeData tema) => latarAplikasi(tema);

class HeaderBeranda extends StatelessWidget implements PreferredSizeWidget {
  const HeaderBeranda({
    super.key,
    this.judul = 'Beranda Mahasiswa',
    this.aksi,
    this.sesuaikanJudul = false,
  });

  final String judul;
  final Widget? aksi;
  final bool sesuaikanJudul;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    final teksJudul = Text(
      judul,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      style: tema.textTheme.titleLarge,
    );
    return AppBar(
      automaticallyImplyLeading: false,
      backgroundColor: latarBeranda(tema),
      scrolledUnderElevation: 0,
      titleSpacing: Ruang.tepi,
      title: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: warna.primary,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Text('BK', style: tema.textTheme.labelMedium?.copyWith(color: warna.onPrimary)),
          ),
          const SizedBox(width: 9),
          Flexible(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'BimbinganKu',
                  style: tema.textTheme.titleSmall?.copyWith(color: warna.primary),
                ),
                if (sesuaikanJudul)
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.centerLeft,
                    child: teksJudul,
                  )
                else
                  teksJudul,
              ],
            ),
          ),
        ],
      ),
      actions: [
        Padding(
          padding: const EdgeInsets.only(right: Ruang.l),
          child:
              aksi ??
              IconButton(
                tooltip: 'Notifikasi',
                color: warna.primary,
                icon: const Icon(Icons.notifications_none_rounded, size: 22),
                onPressed: () => _bukaDaftarBimbingan(context, notifikasi: true),
              ),
        ),
      ],
    );
  }
}

class NavigasiBeranda extends StatelessWidget {
  const NavigasiBeranda({
    super.key,
    required this.onBeranda,
    this.onPilihTab,
    this.aktif = true,
    this.indeksAktif = 0,
    this.padding = const EdgeInsets.fromLTRB(18, 0, 18, 64),
  });

  final VoidCallback onBeranda;
  final ValueChanged<int>? onPilihTab;
  final bool aktif;
  final int indeksAktif;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SafeArea(
      top: false,
      minimum: padding,
      child: Center(
        heightFactor: 1,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: DecoratedBox(
            position: DecorationPosition.foreground,
            decoration: BoxDecoration(border: Border.all(color: garisAplikasi(tema))),
            child: BottomNavigationBar(
              type: BottomNavigationBarType.fixed,
              elevation: 0,
              backgroundColor: latarBeranda(tema),
              currentIndex: indeksAktif,
              iconSize: 18,
              selectedLabelStyle: labelNavigasi(tema, aktif: true),
              unselectedLabelStyle: labelNavigasi(tema, aktif: false),
              selectedItemColor: tema.colorScheme.primary,
              unselectedItemColor: tema.colorScheme.onSurfaceVariant,
              items: const [
                BottomNavigationBarItem(icon: Icon(Icons.home_outlined), label: 'Beranda'),
                BottomNavigationBarItem(icon: Icon(Icons.grid_view_rounded), label: 'Riwayat'),
                BottomNavigationBarItem(icon: Icon(Icons.menu_book_outlined), label: 'Logbook'),
                BottomNavigationBarItem(icon: Icon(Icons.person_outline_rounded), label: 'Profil'),
              ],
              onTap: !aktif
                  ? null
                  : onPilihTab ??
                        (indeks) {
                          switch (indeks) {
                            case 0:
                              onBeranda();
                            case 1:
                              _bukaDaftarBimbingan(context);
                            case 2:
                              Navigator.of(
                                context,
                              ).push(MaterialPageRoute<void>(builder: (_) => const LayarLogbook()));
                            case 3:
                              final store = context.read<BimbinganStore>();
                              _bukaPanel(context, 'Profil Mahasiswa', [
                                ListTile(
                                  title: const Text('Nama'),
                                  subtitle: Text(store.mahasiswa),
                                ),
                                ListTile(title: const Text('NIM'), subtitle: Text(store.nim)),
                              ]);
                          }
                        },
            ),
          ),
        ),
      ),
    );
  }
}

void _bukaDaftarBimbingan(BuildContext context, {bool notifikasi = false}) {
  final daftar = [...context.read<BimbinganStore>().daftar]
    ..sort((a, b) => notifikasi ? b.diubah.compareTo(a.diubah) : urutJadwal(b, a));
  _bukaPanel(context, notifikasi ? 'Notifikasi' : 'Riwayat Bimbingan', [
    if (notifikasi)
      Align(
        alignment: Alignment.centerRight,
        child: TextButton.icon(
          icon: const Icon(Icons.tune_rounded, size: 18),
          label: const Text('Atur Notifikasi'),
          onPressed: () {
            Navigator.of(context).pop();
            Navigator.of(context).push(
              MaterialPageRoute<void>(
                builder: (_) => const LayarProfil(tampilkanTombolKembali: true),
              ),
            );
          },
        ),
      ),
    if (daftar.isEmpty)
      ListTile(
        title: Text(notifikasi ? 'Belum ada pembaruan bimbingan.' : 'Belum ada riwayat bimbingan.'),
      ),
    for (final item in daftar)
      ListTile(
        title: Text(item.topik),
        subtitle: Text(formatJadwal(item.slot.tanggal, item.slot.jamMulai, item.slot.jamSelesai)),
        trailing: ChipStatusBimbingan(status: item.status),
      ),
  ]);
}

void _bukaPanel(BuildContext context, String judul, List<Widget> isi) {
  showModalBottomSheet<void>(
    context: context,
    showDragHandle: true,
    builder: (context) => SafeArea(
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
        children: [
          ListTile(title: Text(judul, style: Theme.of(context).textTheme.titleLarge)),
          ...isi,
        ],
      ),
    ),
  );
}
