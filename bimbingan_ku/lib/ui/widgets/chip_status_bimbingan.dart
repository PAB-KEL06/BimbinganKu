import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:material_ui/material_ui.dart';

/// Chip status bimbingan yang memakai warna dari tema terpusat.
class ChipStatusBimbingan extends StatelessWidget {
  const ChipStatusBimbingan({super.key, required this.status});

  final StatusBimbingan status;

  @override
  Widget build(BuildContext context) {
    final nama = status.name;
    final (teks, latar) = warnaStatusBimbingan(status);
    return DecoratedBox(
      decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(Ruang.sudutChip)),
      child: Padding(
        padding: Ruang.isiChip,
        child: Text(
          '${nama[0].toUpperCase()}${nama.substring(1)}',
          style: Theme.of(context).textTheme.labelSmall?.copyWith(color: teks),
        ),
      ),
    );
  }
}
