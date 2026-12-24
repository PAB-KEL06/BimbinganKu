import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:material_ui/material_ui.dart';

/// Slot yang sudah mulai ditolak server saat diajukan, jadi batasnya jam mulai.
bool slotDosenTersedia(Slot slot, DateTime sekarang) =>
    !slot.terisi && jadwalBelumBerakhir(slot.tanggal, slot.jamMulai, sekarang);

String statusSlotDosen(Slot slot, DateTime sekarang) => slot.terisi
    ? 'Terisi'
    : slotDosenTersedia(slot, sekarang)
    ? 'Tersedia'
    : 'Lewat';

class PesanSlot extends StatelessWidget {
  const PesanSlot({
    super.key,
    required this.judul,
    required this.isi,
    required this.teks,
    required this.latar,
  });

  final String judul;
  final String isi;
  final Color teks;
  final Color latar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(Ruang.l)),
        child: Padding(
          padding: Ruang.isiKartu,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: tema.titleSmall?.copyWith(color: teks)),
              Text(isi, style: tema.bodySmall?.copyWith(color: teks)),
            ],
          ),
        ),
      ),
    );
  }
}

class BarisSlot extends StatelessWidget {
  const BarisSlot({
    super.key,
    required this.slot,
    required this.sekarang,
    required this.sibuk,
    required this.selesai,
    required this.pernahDiajukan,
    required this.memeriksaRiwayat,
    required this.onUbah,
    required this.onHapus,
  });

  final Slot slot;
  final DateTime sekarang;
  final bool sibuk;

  /// Bimbingannya sudah selesai: slot tetap terisi, tetapi server mengizinkannya dihapus.
  final bool selesai;

  /// Termasuk yang ditolak atau dibatalkan: server menolak perubahannya agar jadwal riwayat tetap.
  final bool pernahDiajukan;

  /// Riwayat pengajuan belum diketahui, jadi Ubah ditahan dulu.
  final bool memeriksaRiwayat;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final status = statusSlotDosen(slot, sekarang);
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: panelBeranda(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        formatJadwal(
                          slot.tanggal,
                          slot.jamMulai,
                          slot.jamSelesai,
                          tampilkanTahun: false,
                        ),
                        style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                      ),
                      Text(slot.lokasi, style: tema.textTheme.bodySmall),
                      Text(status, style: tema.textTheme.labelSmall),
                    ],
                  ),
                ),
                TextButton(
                  onPressed: sibuk || slot.terisi || pernahDiajukan || memeriksaRiwayat
                      ? null
                      : onUbah,
                  child: const Text('Ubah'),
                ),
                TextButton(
                  onPressed: sibuk || (slot.terisi && !selesai) ? null : onHapus,
                  child: const Text('Hapus'),
                ),
              ],
            ),
            if (pernahDiajukan && (!slot.terisi || selesai))
              Text(
                'Pernah diajukan. Hapus lalu buat slot baru untuk mengganti jadwal.',
                style: tema.textTheme.bodySmall,
              ),
          ],
        ),
      ),
    );
  }
}

class KartuSlotDosen extends StatelessWidget {
  const KartuSlotDosen({super.key, required this.slot, required this.sekarang});

  final Slot slot;
  final DateTime sekarang;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final status = statusSlotDosen(slot, sekarang);
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: panelBeranda(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: ListTile(
        title: Text(
          formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai, tampilkanTahun: false),
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(slot.lokasi),
        trailing: Text(status),
      ),
    );
  }
}
