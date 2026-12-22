import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/logbook.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/riwayat/pratinjau_logbook.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Logbook mahasiswa: tiap bimbingan selesai otomatis menjadi satu entri, tanpa isian manual.
class LayarLogbook extends StatefulWidget {
  const LayarLogbook({super.key});

  @override
  State<LayarLogbook> createState() => _LayarLogbookState();
}

class _LayarLogbookState extends State<LayarLogbook> {
  @override
  void initState() {
    super.initState();
    // Muat ulang tiap dibuka agar bimbingan yang baru diselesaikan dosen langsung masuk logbook.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BimbinganStore>().muat();
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final sesi = sesiLogbook(store.daftar, nim: store.nim);
    final dosenPerSlot = {for (final s in store.slot) s.id: s.dosen};
    return Scaffold(
      appBar: HeaderLayar(
        judul: 'Logbook Bimbingan',
        tampilkanBrand: true,
        actions: [
          IconButton(
            tooltip: 'Ekspor PDF',
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: sesi.isEmpty
                ? null
                : () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => LayarPratinjauLogbook(
                        nama: store.mahasiswa,
                        nim: store.nim,
                        sesi: sesi,
                        dosenPerSlot: dosenPerSlot,
                      ),
                    ),
                  ),
          ),
        ],
      ),
      body: SafeArea(child: _isi(store, sesi, dosenPerSlot)),
    );
  }

  Widget _isi(BimbinganStore store, List<Bimbingan> sesi, Map<int, String> dosenPerSlot) {
    final error = store.error;
    if (sesi.isEmpty) {
      if (store.memuat) return const TampilanMemuat(keyWidget: Key('logbook-memuat'));
      if (error != null) return TampilanError(pesan: error, onCobaLagi: store.muat);
      return RefreshIndicator(
        onRefresh: store.muat,
        child: const IsiBisaDitarik(
          child: TampilanKosong(
            icon: Icons.menu_book_outlined,
            pesan: 'Logbook masih kosong. Entri terisi otomatis setelah bimbingan selesai.',
          ),
        ),
      );
    }
    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        children: [
          if (error != null)
            ListTile(
              title: Text(error),
              trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
            ),
          Padding(
            padding: const EdgeInsets.only(bottom: Ruang.l),
            child: Text(
              'Sudah ${sesi.length} kali bimbingan',
              style: Theme.of(context).textTheme.titleMedium,
            ),
          ),
          for (final (i, b) in sesi.indexed)
            Padding(
              padding: const EdgeInsets.only(bottom: Ruang.l),
              child: _EntriLogbook(nomor: i + 1, bimbingan: b, dosen: dosenPerSlot[b.slotId]),
            ),
        ],
      ),
    );
  }
}

class _EntriLogbook extends StatelessWidget {
  const _EntriLogbook({required this.nomor, required this.bimbingan, this.dosen});

  final int nomor;
  final Bimbingan bimbingan;
  final String? dosen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('$nomor. ${bimbingan.topik}', style: tema.textTheme.titleSmall),
            const SizedBox(height: Ruang.s),
            Text(formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai), style: teksIsi),
            Text([?dosen, jadwal.lokasi].join(' • '), style: teksIsi),
            const SizedBox(height: Ruang.l),
            Text('Catatan dosen', style: tema.textTheme.labelLarge),
            Text(bimbingan.catatan ?? '-', style: tema.textTheme.bodyMedium),
            if (bimbingan.tindakLanjut.isNotEmpty) ...[
              const SizedBox(height: Ruang.l),
              Text('Tindak lanjut', style: tema.textTheme.labelLarge),
              for (final t in bimbingan.tindakLanjut)
                Text(barisTindakLanjut(t), style: tema.textTheme.bodyMedium),
            ],
          ],
        ),
      ),
    );
  }
}
