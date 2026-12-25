import 'dart:typed_data';

import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/logbook.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdf/pdf.dart';
import 'package:printing/printing.dart';

/// Pratinjau logbook PDF dengan tombol cetak dan bagikan.
class LayarPratinjauLogbook extends StatefulWidget {
  const LayarPratinjauLogbook({
    super.key,
    required this.nama,
    required this.nim,
    required this.sesi,
  });

  final String nama;
  final String nim;
  final List<Bimbingan> sesi;

  @override
  State<LayarPratinjauLogbook> createState() => _LayarPratinjauLogbookState();
}

class _LayarPratinjauLogbookState extends State<LayarPratinjauLogbook> {
  late final Future<Uint8List> _berkas = _susun();

  // async agar galat saat menyusun ikut menjadi galat Future.
  Future<Uint8List> _susun() async => susunLogbook(
    nama: widget.nama,
    nim: widget.nim,
    sesi: widget.sesi,
    dicetak: DateTime.now(),
  ).save();

  Future<void> _jalankan(Future<bool> Function() aksi) async {
    try {
      await aksi();
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Logbook gagal dicetak atau dibagikan. Coba lagi.')),
      );
    }
  }

  Future<void> _cetak(Uint8List berkas) => _jalankan(
    () => Printing.layoutPdf(
      onLayout: (_) => berkas,
      name: 'Logbook Bimbingan',
      format: PdfPageFormat.a4.landscape,
    ),
  );

  Future<void> _bagikan(BuildContext tombol, Uint8List berkas) {
    // iPad menempelkan lembar berbagi pada posisi tombol.
    final kotak = tombol.findRenderObject()! as RenderBox;
    return _jalankan(
      () => Printing.sharePdf(
        bytes: berkas,
        filename: 'logbook-bimbingan-${widget.nim}.pdf',
        bounds: kotak.localToGlobal(Offset.zero) & kotak.size,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: HeaderBeranda(
        judul: 'Pratinjau Logbook',
        sesuaikanJudul: true,
        aksi: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('‹ Kembali'),
        ),
      ),
      body: SafeArea(
        child: FutureBuilder(
          future: _berkas,
          builder: (_, hasil) {
            if (hasil.hasError) return _gagal;
            final berkas = hasil.data;
            if (berkas == null) return const TampilanMemuat(jumlah: 1, tinggiItem: 246);
            return Column(
              children: [
                Expanded(
                  child: PdfPreview(
                    build: (_) => berkas,
                    useActions: false,
                    scrollViewDecoration: BoxDecoration(color: garisAplikasi(Theme.of(context))),
                    onError: (_, _) => _gagal,
                  ),
                ),
                Padding(padding: const EdgeInsets.all(Ruang.l), child: _tombol(berkas)),
              ],
            );
          },
        ),
      ),
    );
  }

  static const _gagal = TampilanKosong(
    icon: Icons.error_outline,
    pesan: 'Logbook gagal dibuat. Kembali lalu coba lagi.',
  );

  Widget _tombol(Uint8List berkas) {
    final warna = Theme.of(context).colorScheme;
    const ukuran = Size.fromHeight(Ruang.tinggiTombol);
    final bentuk = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut));
    return Row(
      spacing: Ruang.l,
      children: [
        Expanded(
          child: OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              minimumSize: ukuran,
              shape: bentuk,
              side: BorderSide(color: warna.primary),
            ),
            onPressed: () => _cetak(berkas),
            icon: const Icon(Icons.print_outlined),
            label: const Text('Cetak'),
          ),
        ),
        Expanded(
          child: Builder(
            builder: (tombol) => FilledButton.icon(
              style: FilledButton.styleFrom(minimumSize: ukuran, shape: bentuk),
              onPressed: () => _bagikan(tombol, berkas),
              icon: const Icon(Icons.share_outlined),
              label: const Text('Bagikan'),
            ),
          ),
        ),
      ],
    );
  }
}
