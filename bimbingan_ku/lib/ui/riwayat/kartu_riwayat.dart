import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Kartu satu bimbingan di layar Riwayat (desain 04).
class KartuRiwayat extends StatelessWidget {
  const KartuRiwayat({super.key, required this.bimbingan, this.onTap});

  final Bimbingan bimbingan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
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
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(bimbingan.topik, style: tema.textTheme.titleSmall),
                    const SizedBox(height: Ruang.s),
                    _BarisInfo(
                      icon: Icons.event_outlined,
                      teks: formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai),
                    ),
                    const SizedBox(height: Ruang.xs),
                    _BarisInfo(icon: Icons.place_outlined, teks: jadwal.lokasi),
                    const SizedBox(height: Ruang.m),
                    ChipStatusBimbingan(status: bimbingan.status),
                  ],
                ),
              ),
              if (onTap != null)
                Icon(Icons.chevron_right, color: tema.colorScheme.onSurfaceVariant),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisInfo extends StatelessWidget {
  const _BarisInfo({required this.icon, required this.teks});

  final IconData icon;
  final String teks;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme.onSurfaceVariant;
    return Row(
      children: [
        Icon(icon, size: Ruang.xl, color: warna),
        const SizedBox(width: Ruang.m),
        Expanded(
          child: Text(teks, style: tema.textTheme.bodySmall?.copyWith(color: warna)),
        ),
      ],
    );
  }
}
