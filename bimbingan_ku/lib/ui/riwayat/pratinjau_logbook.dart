import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/logbook.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

/// Pratinjau logbook PDF; bagikan, simpan, dan cetak lewat tombol bawaan pratinjau.
class LayarPratinjauLogbook extends StatelessWidget {
  const LayarPratinjauLogbook({
    super.key,
    required this.nama,
    required this.nim,
    required this.sesi,
    required this.dosenPerSlot,
  });

  final String nama;
  final String nim;
  final List<Bimbingan> sesi;
  final Map<int, String> dosenPerSlot;

  @override
  Widget build(BuildContext context) {
    void galat(dynamic _) => ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Logbook gagal dicetak atau dibagikan. Coba lagi.')),
    );
    return Scaffold(
      appBar: AppBar(title: const Text('Logbook Bimbingan')),
      body: PdfPreview(
        build: (_) => susunLogbook(
          nama: nama,
          nim: nim,
          sesi: sesi,
          dosenPerSlot: dosenPerSlot,
          dicetak: DateTime.now(),
        ).save(),
        // Aksi bawaan hanya berupa ikon tanpa label; diganti agar terbaca pembaca layar.
        allowPrinting: false,
        allowSharing: false,
        actions: [
          PdfPrintAction(
            icon: const Icon(Icons.print, semanticLabel: 'Cetak logbook'),
            onPrintError: galat,
          ),
          PdfShareAction(
            icon: const Icon(Icons.share, semanticLabel: 'Bagikan logbook'),
            filename: 'logbook-bimbingan-$nim.pdf',
            onShareError: galat,
          ),
        ],
        canChangePageFormat: false,
        canChangeOrientation: false,
        canDebug: false,
        onError: (_, _) =>
            const TampilanKosong(pesan: 'Logbook gagal dibuat. Kembali lalu coba lagi.'),
      ),
    );
  }
}
