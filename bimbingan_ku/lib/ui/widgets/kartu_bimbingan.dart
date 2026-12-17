import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/chip_status_bimbingan.dart';
import 'package:material_ui/material_ui.dart';

/// Kartu ringkas untuk menampilkan satu bimbingan pada daftar/beranda.
class KartuBimbingan extends StatelessWidget {
  const KartuBimbingan({
    super.key,
    required this.bimbingan,
    this.judul,
    this.subjudul,
    this.tampilkanStatus = true,
    this.tampilkanLokasi = true,
    this.onTap,
  });

  final Bimbingan bimbingan;
  final String? judul;
  final String? subjudul;
  final bool tampilkanStatus;
  final bool tampilkanLokasi;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    final judulTeks = judul ?? bimbingan.topik;
    final subjudulTeks =
        subjudul ?? formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai);
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);

    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: Ruang.isiKartu,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: Text(judulTeks, style: tema.textTheme.titleSmall)),
                  if (tampilkanStatus) ...[
                    const SizedBox(width: Ruang.m),
                    ChipStatusBimbingan(status: bimbingan.status),
                  ],
                ],
              ),
              const SizedBox(height: Ruang.s),
              Text(subjudulTeks, style: teksIsi),
              if (tampilkanLokasi) Text(jadwal.lokasi, style: teksIsi),
            ],
          ),
        ),
      ),
    );
  }
}
