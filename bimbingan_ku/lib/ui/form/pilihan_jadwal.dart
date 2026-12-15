import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:material_ui/material_ui.dart';

class PilihanJadwal extends StatelessWidget {
  const PilihanJadwal({
    super.key,
    required this.slot,
    required this.onPilih,
    required this.memuat,
    required this.muatUlang,
    this.idTerpilih,
    this.error,
    this.errorPilihan,
    this.dosen,
  });

  final List<Slot> slot;
  final ValueChanged<int>? onPilih;
  final bool memuat;
  final VoidCallback? muatUlang;
  final int? idTerpilih;
  final String? error;
  final String? errorPilihan;
  final String? dosen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Pilih slot yang tersedia',
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        const SizedBox(height: 6),
        if (memuat && slot.isEmpty)
          const LinearProgressIndicator(semanticsLabel: 'Memuat slot bimbingan')
        else if (slot.isEmpty)
          Text(
            dosen == null && muatUlang == null
                ? 'Pilih dosen untuk melihat slot.'
                : 'Belum ada slot yang tersedia.',
          ),
        if (error case final pesan?) Text(pesan, style: TextStyle(color: warna.error)),
        if (muatUlang != null) TextButton(onPressed: muatUlang, child: const Text('Coba lagi')),
        if (slot.isNotEmpty)
          FractionallySizedBox(
            widthFactor: 0.74,
            alignment: Alignment.centerLeft,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 7,
              children: [
                for (final item in slot)
                  _KartuSlot(
                    slot: item,
                    dipilih: idTerpilih == item.id,
                    onTap: onPilih == null ? null : () => onPilih!(item.id),
                  ),
              ],
            ),
          ),
        if (errorPilihan case final pesan?)
          Padding(
            padding: const EdgeInsets.only(top: 4),
            child: Text(pesan, style: tema.textTheme.bodySmall?.copyWith(color: warna.error)),
          ),
      ],
    );
  }
}

class _KartuSlot extends StatelessWidget {
  const _KartuSlot({required this.slot, required this.dipilih, this.onTap});

  final Slot slot;
  final bool dipilih;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    final bentuk = RoundedRectangleBorder(
      borderRadius: BorderRadius.circular(12),
      side: BorderSide(color: dipilih ? warna.primary : warna.outline),
    );
    return Semantics(
      selected: dipilih,
      child: Material(
        color: dipilih ? warna.primary.withValues(alpha: 0.09) : warna.surface,
        shape: bentuk,
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              spacing: 2,
              children: [
                Text(
                  formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai, ringkas: true),
                  style: tema.textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
                ),
                Text(
                  slot.lokasi,
                  style: tema.textTheme.bodySmall?.copyWith(color: warna.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
