import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:material_ui/material_ui.dart';

/// Kartu ringkas untuk menampilkan satu slot bimbingan.
class KartuSlot extends StatelessWidget {
  const KartuSlot({super.key, required this.slot, this.onTap, this.trailing});

  final Slot slot;
  final VoidCallback? onTap;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final statusLabel = slot.terisi ? 'Terisi' : 'Tersedia';
    final statusWarna = slot.terisi
        ? (Warna.selesaiTeks, Warna.selesaiLatar)
        : (Warna.disetujuiTeks, Warna.disetujuiLatar);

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
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(slot.dosen, style: tema.textTheme.titleSmall),
                    const SizedBox(height: Ruang.s),
                    Text(
                      formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai),
                      style: teksIsi,
                    ),
                    Text(slot.lokasi, style: teksIsi),
                  ],
                ),
              ),
              const SizedBox(width: Ruang.m),
              trailing ??
                  DecoratedBox(
                    decoration: BoxDecoration(
                      color: statusWarna.$2,
                      borderRadius: BorderRadius.circular(Ruang.sudutChip),
                    ),
                    child: Padding(
                      padding: Ruang.isiChip,
                      child: Text(
                        statusLabel,
                        style: tema.textTheme.labelSmall?.copyWith(color: statusWarna.$1),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      ),
    );
  }
}
