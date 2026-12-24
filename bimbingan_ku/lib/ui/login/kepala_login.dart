import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Logo, nama aplikasi, dan petunjuk di atas formulir login (desain 13).
class KepalaLogin extends StatelessWidget {
  const KepalaLogin({super.key});

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // Layar pendek: tombol Masuk tetap terlihat tanpa menggulir.
        SizedBox(height: MediaQuery.sizeOf(context).height < 700 ? Ruang.xxl : 118),
        Container(
          width: 56,
          height: 56,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            color: tema.colorScheme.primary,
            borderRadius: BorderRadius.circular(Ruang.xl),
          ),
          child: Text(
            'BK',
            textScaler: TextScaler.noScaling,
            style: tema.textTheme.titleLarge?.copyWith(color: tema.colorScheme.onPrimary),
          ),
        ),
        const SizedBox(height: Ruang.xl),
        Text(
          'BimbinganKu',
          style: tema.textTheme.headlineMedium?.copyWith(
            color: tema.colorScheme.primary,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: Ruang.s),
        Text(
          'Masuk dengan NIM atau NIP.',
          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ],
    );
  }
}
