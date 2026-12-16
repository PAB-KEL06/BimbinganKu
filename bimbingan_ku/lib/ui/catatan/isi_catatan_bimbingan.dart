import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/ui/widgets/baris_tindak_lanjut.dart';
import 'package:material_ui/material_ui.dart';

class IsiCatatanBimbingan extends StatelessWidget {
  const IsiCatatanBimbingan({
    super.key,
    required this.bimbingan,
    required this.draf,
    required this.menyimpan,
    this.error,
    this.onCentang,
    this.onSimpan,
  });

  final Bimbingan bimbingan;
  final Map<int, TindakLanjut> draf;
  final bool menyimpan;
  final String? error;
  final void Function(int, TindakLanjut, bool)? onCentang;
  final VoidCallback? onSimpan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    final judul = tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: warna.onSurfaceVariant);
    final jadwal = bimbingan.slot;
    final catatan = bimbingan.catatan?.trim();
    final daftar = bimbingan.tindakLanjut;
    final centang = [
      for (final (indeks, butir) in daftar.indexed)
        draf[indeks]?.teks == butir.teks ? draf[indeks]!.selesai : butir.selesai,
    ];
    final selesai = centang.where((nilai) => nilai).length;
    final total = daftar.length;
    final progres = '$selesai dari $total tindak lanjut selesai';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 10,
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 3,
          children: [
            Text(
              'Bimbingan ${bimbingan.id.toString().padLeft(2, '0')} – ${bimbingan.topik}',
              style: judul,
            ),
            Text(formatJadwal(jadwal.tanggal, jadwal.jamMulai, null), style: teksIsi),
          ],
        ),
        _PanelCatatan(
          tegas: true,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                'CATATAN DOSEN',
                style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                catatan == null || catatan.isEmpty ? 'Belum ada catatan dari dosen.' : catatan,
                style: teksIsi,
              ),
            ],
          ),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Tindak Lanjut', style: judul),
            const SizedBox(height: 4),
            if (daftar.isEmpty)
              Text('Belum ada tindak lanjut untuk bimbingan ini.', style: teksIsi)
            else ...[
              Text('Centang setiap arahan setelah selesai dikerjakan.', style: teksIsi),
              const SizedBox(height: 4),
              for (final (indeks, butir) in daftar.indexed)
                BarisTindakLanjut(
                  teks: butir.teks,
                  selesai: centang[indeks],
                  padding: EdgeInsets.zero,
                  onChanged: onCentang == null
                      ? null
                      : (nilai) => onCentang!(indeks, butir, nilai!),
                ),
            ],
          ],
        ),
        _PanelCatatan(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 8,
            children: [
              Semantics(
                liveRegion: true,
                child: Text(
                  progres,
                  style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                ),
              ),
              LinearProgressIndicator(
                value: total == 0 ? 0 : selesai / total,
                minHeight: 8,
                borderRadius: BorderRadius.circular(8),
                trackGap: 0,
                backgroundColor: tema.brightness == Brightness.light
                    ? Warna.garis
                    : warna.surfaceContainerHighest,
              ),
            ],
          ),
        ),
        if (error case final pesan?)
          Semantics(
            liveRegion: true,
            child: Text(pesan, style: teksIsi?.copyWith(color: warna.error)),
          ),
        FilledButton(
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(48),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            textStyle: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
          ),
          onPressed: onSimpan,
          child: Text(menyimpan ? 'Menyimpan…' : 'Simpan Perubahan'),
        ),
      ],
    );
  }
}

class _PanelCatatan extends StatelessWidget {
  const _PanelCatatan({required this.child, this.tegas = false});

  final Widget child;
  final bool tegas;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: tema.brightness == Brightness.light ? Warna.latar : warna.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tegas ? warna.outline : warna.outlineVariant),
      ),
      child: Padding(padding: const EdgeInsets.all(12), child: child),
    );
  }
}
