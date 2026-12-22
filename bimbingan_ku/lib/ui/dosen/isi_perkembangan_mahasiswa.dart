import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Identitas mahasiswa dan progres seluruh tindak lanjutnya. [riwayat] tidak boleh kosong.
class RingkasanMahasiswa extends StatelessWidget {
  const RingkasanMahasiswa({super.key, required this.riwayat});

  final List<Bimbingan> riwayat;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final sesi = riwayat.where((b) => b.status == StatusBimbingan.selesai);
    final butir = [for (final b in sesi) ...b.tindakLanjut];
    final selesai = butir.where((item) => item.selesai).length;
    final progres = butir.isEmpty
        ? 'belum ada tindak lanjut'
        : '$selesai dari ${butir.length} tindak lanjut selesai';

    return Material(
      color: panelAplikasi(tema),
      borderRadius: BorderRadius.circular(Ruang.sudut),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(riwayat.first.mahasiswa, style: tema.textTheme.titleMedium),
            Text('NIM: ${riwayat.first.nim}', style: teksIsi),
            const SizedBox(height: Ruang.m),
            Text('${sesi.length} sesi selesai • $progres', style: teksIsi),
            if (butir.isNotEmpty) ...[
              const SizedBox(height: Ruang.m),
              ExcludeSemantics(
                child: LinearProgressIndicator(
                  value: selesai / butir.length,
                  minHeight: Ruang.m,
                  borderRadius: BorderRadius.circular(Ruang.m),
                  trackGap: 0,
                  backgroundColor: garisAplikasi(tema),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class KartuSesiMahasiswa extends StatelessWidget {
  const KartuSesiMahasiswa({super.key, required this.bimbingan});

  final Bimbingan bimbingan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);

    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(bimbingan.topik, style: tema.textTheme.titleSmall),
            const SizedBox(height: Ruang.s),
            Text(formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai), style: teksIsi),
            const SizedBox(height: Ruang.m),
            ChipStatusBimbingan(status: bimbingan.status),
            if (bimbingan.catatan case final catatan?) ...[
              const SizedBox(height: Ruang.l),
              Text('Catatan dosen', style: tema.textTheme.labelLarge),
              const SizedBox(height: Ruang.s),
              Text(catatan, style: tema.textTheme.bodyMedium),
            ],
            if (bimbingan.tindakLanjut.isNotEmpty) ...[
              const SizedBox(height: Ruang.l),
              Text('Tindak lanjut', style: tema.textTheme.labelLarge),
              for (final butir in bimbingan.tindakLanjut) _BarisButir(butir: butir),
            ],
          ],
        ),
      ),
    );
  }
}

class _BarisButir extends StatelessWidget {
  const _BarisButir({required this.butir});

  final TindakLanjut butir;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Semantics(
      container: true,
      label: '${butir.selesai ? 'Selesai' : 'Belum selesai'}: ${butir.teks}',
      excludeSemantics: true,
      child: Padding(
        padding: const EdgeInsets.only(top: Ruang.s),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(
              butir.selesai ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 20,
              color: butir.selesai ? tema.colorScheme.primary : tema.colorScheme.onSurfaceVariant,
            ),
            const SizedBox(width: Ruang.m),
            Expanded(child: Text(butir.teks, style: tema.textTheme.bodyMedium)),
          ],
        ),
      ),
    );
  }
}
