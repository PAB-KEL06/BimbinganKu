import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Tindak lanjut dari semua bimbingan selesai milik mahasiswa, sesi terbaru lebih dulu.
class LayarSemuaTindakLanjut extends StatefulWidget {
  const LayarSemuaTindakLanjut({super.key});

  @override
  State<LayarSemuaTindakLanjut> createState() => _LayarSemuaTindakLanjutState();
}

class _LayarSemuaTindakLanjutState extends State<LayarSemuaTindakLanjut> {
  bool _semua = false;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final sesi =
        [
          for (final b in store.daftar)
            if (b.nim == store.nim &&
                b.status == StatusBimbingan.selesai &&
                b.tindakLanjut.isNotEmpty)
              b,
        ]..sort((a, b) {
          final urutan = _waktu(b).compareTo(_waktu(a));
          return urutan != 0 ? urutan : b.id.compareTo(a.id);
        });
    final tampil = _semua
        ? sesi
        : [
            for (final b in sesi)
              if (b.tindakLanjut.any((butir) => !butir.selesai)) b,
          ];

    return Scaffold(
      appBar: HeaderBeranda(
        judul: 'Semua Tindak Lanjut',
        sesuaikanJudul: true,
        aksi: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('‹ Kembali'),
        ),
      ),
      body: SafeArea(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.m),
              child: Wrap(
                spacing: Ruang.m,
                children: [
                  for (final (label, nilai) in const [('Belum selesai', false), ('Semua', true)])
                    ChoiceChip(
                      label: Text(label),
                      padding: const EdgeInsets.symmetric(horizontal: Ruang.m, vertical: Ruang.l),
                      selected: _semua == nilai,
                      onSelected: (_) => setState(() => _semua = nilai),
                    ),
                ],
              ),
            ),
            if (store.error case final pesan? when store.daftar.isNotEmpty)
              ListTile(
                title: Text(pesan),
                trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
              ),
            Expanded(child: _isi(store, tampil, adaTindakLanjut: sesi.isNotEmpty)),
          ],
        ),
      ),
    );
  }

  Widget _isi(BimbinganStore store, List<Bimbingan> tampil, {required bool adaTindakLanjut}) {
    if (store.memuat && store.daftar.isEmpty) {
      return const TampilanMemuat(keyWidget: Key('tindak-lanjut-memuat'));
    }
    final error = store.error;
    if (error != null && store.daftar.isEmpty) {
      return TampilanError(pesan: error, onCobaLagi: store.muat);
    }
    if (tampil.isEmpty) {
      return TampilanKosong(
        icon: Icons.checklist,
        pesan: adaTindakLanjut
            ? 'Semua tindak lanjut sudah selesai.'
            : 'Belum ada tindak lanjut dari dosen.',
      );
    }
    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        itemCount: tampil.length,
        separatorBuilder: (_, _) => const SizedBox(height: Ruang.l),
        itemBuilder: (_, i) => KartuTindakLanjut(
          key: ValueKey(tampil[i].id),
          bimbingan: tampil[i],
          tinggiButir: 44,
          judul: '${tampil[i].topik} • ${formatTanggal(tampil[i].slot.tanggal)}',
        ),
      ),
    );
  }
}

String _waktu(Bimbingan b) => '${b.slot.tanggal} ${b.slot.jamMulai}';
