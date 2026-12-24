import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Hiasan pita merah di kanan atas layar login (desain 13), senada dengan pita di Beranda.
class PitaLogin extends StatelessWidget {
  const PitaLogin({super.key});

  @override
  Widget build(BuildContext context) => CustomPaint(
    size: const Size(218, 200),
    painter: _Pita(Theme.of(context).colorScheme.primary),
  );
}

class _Pita extends CustomPainter {
  const _Pita(this.warna);

  final Color warna;

  @override
  void paint(Canvas canvas, Size size) {
    // Koordinat mengikuti gambar desain selebar 145.
    canvas.scale(size.width / 145);
    final latar = Path()
      ..lineTo(145, 0)
      ..lineTo(145, 132)
      ..cubicTo(96, 130, 74, 104, 66, 70)
      ..cubicTo(58, 34, 40, 10, 0, 0)
      ..close();
    canvas.drawPath(latar, Paint()..color = warna.withValues(alpha: .08));

    final pita = Path()
      ..moveTo(78, 66)
      ..cubicTo(108, 40, 99, 0, 129, 0)
      ..lineTo(145, 0)
      ..cubicTo(138, 30, 124, 56, 78, 66)
      ..close();
    final gradasi = LinearGradient(
      colors: [Warna.merahTua, warna, warna],
      stops: const [0, .46, 1],
    );
    canvas.drawPath(pita, Paint()..shader = gradasi.createShader(pita.getBounds()));
  }

  @override
  bool shouldRepaint(_Pita oldDelegate) => warna != oldDelegate.warna;
}
