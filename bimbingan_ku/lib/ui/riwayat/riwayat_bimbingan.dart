import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

enum FilterRiwayat {
  semua('Semua'),
  berlangsung('Berlangsung'),
  selesai('Selesai');

  const FilterRiwayat(this.label);
  final String label;
}

class LayarRiwayatBimbingan extends StatefulWidget {
  const LayarRiwayatBimbingan({super.key});

  @override
  State<LayarRiwayatBimbingan> createState() => _LayarRiwayatBimbinganState();
}

class _LayarRiwayatBimbinganState extends State<LayarRiwayatBimbingan> {
  FilterRiwayat _filter = FilterRiwayat.semua;

  List<Bimbingan> _terapkanFilter(List<Bimbingan> sumber) {
    final terurut = [...sumber]..sort((a, b) => b.slot.tanggal.compareTo(a.slot.tanggal));
    return switch (_filter) {
      FilterRiwayat.semua => terurut,
      FilterRiwayat.berlangsung => [
        for (final b in terurut)
          if (b.status == StatusBimbingan.diajukan || b.status == StatusBimbingan.disetujui) b,
      ],
      FilterRiwayat.selesai => [
        for (final b in terurut)
          if (b.status == StatusBimbingan.selesai) b,
      ],
    };
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final tampil = _terapkanFilter(store.daftar);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Bimbingan')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.m),
            child: Row(
              children: [
                for (final opsi in FilterRiwayat.values) ...[
                  ChoiceChip(
                    label: Text(opsi.label),
                    selected: _filter == opsi,
                    onSelected: (_) => setState(() => _filter = opsi),
                  ),
                  if (opsi != FilterRiwayat.values.last) const SizedBox(width: Ruang.m),
                ],
              ],
            ),
          ),
          Expanded(child: _isi(context, store, tampil)),
        ],
      ),
    );
  }

  Widget _isi(BuildContext context, BimbinganStore store, List<Bimbingan> tampil) {
    if (store.memuat && store.daftar.isEmpty) {
      return const TampilanMemuat(keyWidget: Key('riwayat-memuat'));
    }
    if (store.error != null && store.daftar.isEmpty) {
      return TampilanError(pesan: store.error!, onCobaLagi: store.muat);
    }
    if (tampil.isEmpty) {
      return TampilanKosong(
        pesan: _filter == FilterRiwayat.semua
            ? 'Belum ada riwayat bimbingan.'
            : 'Tidak ada riwayat pada filter ${_filter.label}.',
      );
    }

    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        itemCount: tampil.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => KartuBimbingan(bimbingan: tampil[i]),
      ),
    );
  }
}
