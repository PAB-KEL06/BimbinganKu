import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/form_batal_bimbingan.dart';
import 'package:material_ui/material_ui.dart';

class IsiDetailBimbingan extends StatelessWidget {
  const IsiDetailBimbingan({
    super.key,
    required this.bimbingan,
    required this.dosen,
    required this.lewat,
    required this.membatalkan,
    required this.onBatalkan,
    required this.onBatalDisetujui,
    required this.onAjukanUlang,
    this.onUbah,
  });

  final Bimbingan bimbingan;
  final String? dosen;

  /// Belum diputuskan dosen sampai jam mulainya.
  final bool lewat;
  final bool membatalkan;
  final VoidCallback? onBatalkan;
  final ValueChanged<String>? onBatalDisetujui;
  final VoidCallback onAjukanUlang;
  final VoidCallback? onUbah;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    final status = bimbingan.status;
    final alasan = bimbingan.alasanTolak?.trim();
    final (judulStatus, pesanStatus) = switch (status) {
      StatusBimbingan.diajukan when lewat => (
        'Jadwal sudah lewat',
        'Dosen belum memutuskan sampai jam mulai. Kamu bisa membatalkan atau mengajukan slot lain.',
      ),
      StatusBimbingan.diajukan => (
        'Menunggu persetujuan dosen',
        'Status akan berubah setelah dosen menyetujui atau menolak.',
      ),
      StatusBimbingan.disetujui => (
        'Bimbingan disetujui',
        'Bimbingan berlangsung sesuai jadwal dan lokasi yang tertera.',
      ),
      StatusBimbingan.ditolak => (
        'Pengajuan ditolak',
        alasan == null || alasan.isEmpty
            ? 'Alasan penolakan tidak tersedia.'
            : 'Alasan dosen: $alasan',
      ),
      StatusBimbingan.dibatalkan => (
        'Pengajuan dibatalkan',
        [?bimbingan.keteranganBatal, 'Slot bimbingan sudah dilepas.'].join('\n'),
      ),
      StatusBimbingan.selesai => ('Bimbingan selesai', 'Pertemuan bimbingan telah selesai.'),
    };
    final (aksen, _) = warnaStatus(status.name);
    final gayaAksi = tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700);
    final bentukAksi = RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 8,
      children: [
        Align(
          alignment: Alignment.centerLeft,
          child: ChipStatusBimbingan(status: status),
        ),
        Text(
          'Bimbingan ${bimbingan.id.toString().padLeft(2, '0')} – ${bimbingan.topik}',
          style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
        ),
        KartuInfo(
          judul: 'Jadwal',
          isi: formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai),
        ),
        KartuInfo(judul: 'Lokasi', isi: jadwal.lokasi, bisaDisalin: true),
        KartuInfo(judul: 'Dosen Pembimbing', isi: dosen ?? 'Data dosen tidak tersedia.'),
        KartuInfo(judul: 'Topik', isi: bimbingan.topik),
        KartuInfo(
          judul: 'Tautan Dokumen',
          isi: bimbingan.tautanDokumen ?? 'Belum ada tautan dokumen.',
          bisaDisalin: bimbingan.tautanDokumen != null,
        ),
        Semantics(
          liveRegion: true,
          child: KartuInfo(judul: judulStatus, isi: pesanStatus, aksen: aksen),
        ),
        if (status == StatusBimbingan.disetujui)
          FormBatalBimbingan(jadwal: jadwal, onBatalkan: onBatalDisetujui),
        if (status == StatusBimbingan.diajukan && onUbah != null)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: bentukAksi,
              textStyle: gayaAksi,
            ),
            onPressed: membatalkan ? null : onUbah,
            child: const Text('Ubah Topik dan Tautan'),
          ),
        if (status == StatusBimbingan.diajukan)
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: bentukAksi,
              textStyle: gayaAksi,
            ),
            onPressed: onBatalkan,
            child: Text(membatalkan ? 'Membatalkan…' : 'Batalkan Pengajuan'),
          ),
        if (status == StatusBimbingan.ditolak)
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size.fromHeight(48),
              shape: bentukAksi,
              textStyle: gayaAksi,
            ),
            onPressed: onAjukanUlang,
            child: const Text('Ajukan Ulang'),
          ),
      ],
    );
  }
}

/// Kartu info judul + isi yang dipakai layar detail mahasiswa dan dosen.
class KartuInfo extends StatelessWidget {
  const KartuInfo({
    super.key,
    required this.judul,
    required this.isi,
    this.aksen,
    this.bisaDisalin = false,
  });

  final String judul;
  final String isi;
  final Color? aksen;
  final bool bisaDisalin;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    final terang = tema.brightness == Brightness.light;
    final gayaIsi = tema.textTheme.bodySmall?.copyWith(color: warna.onSurfaceVariant);

    return Card.outlined(
      margin: EdgeInsets.zero,
      color: terang ? Warna.latar : warna.surfaceContainerLow,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: terang ? aksen ?? warna.outlineVariant : warna.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 9),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: 4,
          children: [
            Text(
              judul,
              style: tema.textTheme.titleSmall?.copyWith(
                color: terang ? aksen : warna.onSurface,
                fontWeight: FontWeight.w700,
              ),
            ),
            if (bisaDisalin) SelectableText(isi, style: gayaIsi) else Text(isi, style: gayaIsi),
          ],
        ),
      ),
    );
  }
}
