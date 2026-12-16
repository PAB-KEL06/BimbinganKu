import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/baris_tindak_lanjut.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

export 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';

class BannerPengajuan extends StatelessWidget {
  const BannerPengajuan({super.key});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: Ruang.l),
      child: Semantics(
        liveRegion: true,
        child: const ListTile(
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(Ruang.l))),
          tileColor: Warna.disetujuiLatar,
          textColor: Warna.disetujuiTeks,
          iconColor: Warna.disetujuiTeks,
          leading: Icon(Icons.check_circle_outline),
          title: Text('Pengajuan terkirim'),
        ),
      ),
    );
  }
}

class KartuBimbinganBerikutnya extends StatelessWidget {
  const KartuBimbinganBerikutnya({super.key, required this.bimbingan, this.dosen, this.onTap});

  final Bimbingan? bimbingan;
  final String? dosen;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final item = bimbingan;
    if (item == null) {
      return const _PanelBeranda(child: Text('Belum ada jadwal bimbingan berikutnya.'));
    }
    final jadwal = item.slot;
    final tahunWib = DateTime.now().toUtc().add(const Duration(hours: 7)).year;
    final tema = Theme.of(context);
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: permukaanAplikasi(tema),
      clipBehavior: Clip.antiAlias,
      color: tema.brightness == Brightness.light ? Colors.white : tema.colorScheme.surface,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(18),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(dosen ?? item.topik, style: tema.textTheme.titleSmall),
            const SizedBox(height: 3),
            Text(
              formatJadwal(
                jadwal.tanggal,
                jadwal.jamMulai,
                jadwal.jamSelesai,
                tampilkanTahun: DateTime.parse(jadwal.tanggal).year != tahunWib,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                dosen ?? item.topik,
                style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              const SizedBox(height: 3),
              Text(
                formatJadwal(
                  jadwal.tanggal,
                  jadwal.jamMulai,
                  jadwal.jamSelesai,
                  tampilkanTahun: DateTime.parse(jadwal.tanggal).year != tahunWib,
                ),
                style: teksIsi,
              ),
              Text(jadwal.lokasi, style: teksIsi),
              const SizedBox(height: 6),
              ChipStatusBimbingan(status: item.status),
            ],
          ),
        ),
      ),
    );
  }
}

class KartuTindakLanjut extends StatelessWidget {
  const KartuTindakLanjut({super.key, required this.bimbingan, this.judul, this.aktif = true});

  final Bimbingan? bimbingan;
  final String? judul;
  final bool aktif;

  @override
  Widget build(BuildContext context) {
    final item = bimbingan;
    if (item == null || item.tindakLanjut.isEmpty) {
      return const _PanelBeranda(child: Text('Belum ada tindak lanjut dari bimbingan terakhir.'));
    }

    final store = context.watch<BimbinganStore>();
    final tema = Theme.of(context);
    final selesai = item.tindakLanjut.where((butir) => butir.selesai).length;
    final total = item.tindakLanjut.length;
    final judulKartu = judul;
    return _PanelBeranda(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (judulKartu != null)
            Padding(
              padding: const EdgeInsets.fromLTRB(12, 6, 12, 4),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    judulKartu,
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(
                    '$selesai dari $total selesai',
                    style: tema.textTheme.bodySmall?.copyWith(
                      color: tema.colorScheme.onSurfaceVariant,
                    ),
                  ),
                ],
              ),
            ),
          for (final (indeks, butir) in item.tindakLanjut.indexed)
            CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(horizontal: Ruang.l),
              dense: true,
              minTileHeight: 32,
              minVerticalPadding: 3,
              horizontalTitleGap: 8,
              checkboxScaleFactor: 0.88,
              checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
              materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
              controlAffinity: ListTileControlAffinity.leading,
              title: Text(butir.teks),
              value: butir.selesai,
            BarisTindakLanjut(
              teks: butir.teks,
              selesai: butir.selesai,
              onChanged: !aktif || store.menyimpan || store.memuat
                  ? null
                  : (nilai) async {
                      try {
                        final tersimpan = await store.centangTindakLanjut(
                          id: item.id,
                          butir: indeks,
                          selesai: nilai!,
                        );
                        if (!tersimpan && context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(content: Text(store.error ?? 'Tindak lanjut gagal disimpan.')),
                          );
                        }
                      } on ApiException catch (e) {
                        if (context.mounted) {
                          ScaffoldMessenger.of(
                            context,
                          ).showSnackBar(SnackBar(content: Text(e.pesan)));
                        }
                      }
                    },
            ),
        ],
      ),
    );
  }
}

class _PanelBeranda extends StatelessWidget {
  const _PanelBeranda({required this.child, this.padding = Ruang.isiKartu});

  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Material(
      color: panelBeranda(tema),
      borderRadius: BorderRadius.circular(Ruang.sudut),
      clipBehavior: Clip.antiAlias,
      child: Padding(padding: padding, child: child),
    );
  }
}
