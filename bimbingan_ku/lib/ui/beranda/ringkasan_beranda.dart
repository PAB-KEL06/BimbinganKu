import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

class RingkasanBeranda extends StatelessWidget {
  const RingkasanBeranda({
    super.key,
    required this.nama,
    required this.jadwalAktif,
    required this.tindakLanjut,
    required this.tampilkanKartu,
    this.onTindakLanjut,
  });

  final String nama;
  final int jadwalAktif;
  final int tindakLanjut;
  final bool tampilkanKartu;
  final VoidCallback? onTindakLanjut;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Stack(
      clipBehavior: Clip.none,
      children: [
        Positioned(
          top: 0,
          right: 0,
          width: 148,
          height: tampilkanKartu ? 154 : 58,
          child: CustomPaint(painter: _Pita(tema.colorScheme.primary)),
        ),
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            FractionallySizedBox(
              alignment: Alignment.centerLeft,
              widthFactor: 0.78,
              child: ConstrainedBox(
                constraints: const BoxConstraints(minHeight: 58),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Halo, $nama! 👋', style: tema.textTheme.titleLarge),
                    const SizedBox(height: Ruang.xs),
                    Text(
                      'Semangat menyelesaikan tugas akhirmu.',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
            ),
            if (tampilkanKartu)
              IntrinsicHeight(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Expanded(
                      child: KartuStatistikBeranda(label: 'Jadwal Aktif', jumlah: jadwalAktif),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: KartuStatistikBeranda(
                        label: 'Tindak Lanjut',
                        labelSemantik: 'Tindak lanjut belum selesai',
                        jumlah: tindakLanjut,
                        onTap: onTindakLanjut,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ],
    );
  }
}

class KartuStatistikBeranda extends StatelessWidget {
  const KartuStatistikBeranda({
    super.key,
    required this.label,
    required this.jumlah,
    this.labelSemantik,
    this.bergaris = false,
    this.onTap,
  });

  final String label;
  final int? jumlah;
  final String? labelSemantik;
  final bool bergaris;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    return Semantics(
      label: '${labelSemantik ?? label}, ${jumlah ?? 'data belum tersedia'}',
      container: true,
      button: onTap != null,
      onTap: onTap,
      excludeSemantics: true,
      child: Material(
        color: panelBeranda(tema),
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(Ruang.sudut),
          side: bergaris ? BorderSide(color: warna.outlineVariant) : BorderSide.none,
        ),
        child: InkWell(
          onTap: onTap,
          child: Container(
            constraints: const BoxConstraints(minHeight: 72),
            padding: const EdgeInsets.symmetric(horizontal: Ruang.kartu, vertical: 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text(
                        label,
                        style: tema.textTheme.labelSmall?.copyWith(color: warna.onSurfaceVariant),
                      ),
                    ),
                    if (onTap != null)
                      Icon(Icons.chevron_right, size: 16, color: warna.onSurfaceVariant),
                  ],
                ),
                const Spacer(),
                Text(
                  jumlah?.toString().padLeft(2, '0') ?? '—',
                  style: tema.textTheme.headlineSmall?.copyWith(
                    color: warna.primary,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Kompatibel untuk pemanggil lama; warna diambil dari tema terpusat.
Color panelBeranda(ThemeData tema) => panelAplikasi(tema);

class _Pita extends CustomPainter {
  const _Pita(this.warna);

  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    const tinggiAksen = 58.0;
    final latar = Path()
      ..moveTo(0, 0)
      ..lineTo(w, 0)
      ..lineTo(w, size.height)
      ..lineTo(w * .36, size.height)
      ..cubicTo(w * .32, tinggiAksen, w * .48, tinggiAksen * .32, 0, 0)
      ..close();
    canvas.drawPath(latar, Paint()..color = warna.withValues(alpha: .08));

    final pita = Path()
      ..moveTo(w * .55, tinggiAksen)
      ..cubicTo(w * .73, tinggiAksen * .53, w * .68, 0, w * .89, 0)
      ..lineTo(w, 0)
      ..cubicTo(w * .94, tinggiAksen * .38, w * .9, tinggiAksen * .87, w * .79, tinggiAksen)
      ..close();
    final gradasi = LinearGradient(
      colors: [Warna.merahTua, warna, warna],
      stops: const [0, .46, 1],
    );
    final areaPita = Rect.fromLTWH(w * .55, 0, w * .45, tinggiAksen);
    canvas.drawPath(pita, Paint()..shader = gradasi.createShader(areaPita));
  }

  @override
  bool shouldRepaint(_Pita oldDelegate) => warna != oldDelegate.warna;
}
