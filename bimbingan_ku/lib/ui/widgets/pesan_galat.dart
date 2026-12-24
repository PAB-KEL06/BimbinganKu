import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Panel galat di dalam formulir: ikon dan teks, dibacakan pembaca layar saat muncul.
class PesanGalat extends StatelessWidget {
  const PesanGalat(this.pesan, {super.key});

  final String pesan;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: Warna.ditolakLatar,
          borderRadius: BorderRadius.circular(Ruang.sudut),
        ),
        child: Padding(
          padding: Ruang.isiKartu,
          child: Row(
            spacing: Ruang.m,
            children: [
              const Icon(Icons.error_outline, size: 20, color: Warna.ditolakTeks),
              Expanded(
                child: Text(
                  pesan,
                  style: Theme.of(context).textTheme.titleSmall?.copyWith(color: Warna.ditolakTeks),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
