import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/catatan/catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/riwayat/kartu_riwayat.dart';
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
  const LayarRiwayatBimbingan({
    super.key,
    this.bisaBukaDetail = true,
    this.onPilihTab,
    this.onPengajuanTerkirim,
  });

  final bool bisaBukaDetail;
  final ValueChanged<int>? onPilihTab;
  final VoidCallback? onPengajuanTerkirim;

  @override
  State<LayarRiwayatBimbingan> createState() => _LayarRiwayatBimbinganState();
}

class _LayarRiwayatBimbinganState extends State<LayarRiwayatBimbingan> {
  FilterRiwayat _filter = FilterRiwayat.semua;

  Future<void> _bukaBimbingan(Bimbingan bimbingan) async {
    final rute = MaterialPageRoute<bool>(
      builder: (_) => bimbingan.status == StatusBimbingan.selesai
          ? CatatanBimbingan(id: bimbingan.id, onPilihTab: widget.onPilihTab)
          : DetailBimbingan(id: bimbingan.id, indeksTab: 1, onPilihTab: widget.onPilihTab),
    );
    final terkirim = await Navigator.of(context).push(rute);
    if (terkirim != true) return;
    await rute.completed;
    if (mounted) widget.onPengajuanTerkirim?.call();
  }

  List<Bimbingan> _terapkanFilter(List<Bimbingan> sumber) {
    final terurut = [...sumber]..sort((a, b) => urutJadwal(b, a));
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
      appBar: const HeaderLayar(judul: 'Riwayat Bimbingan', tampilkanBrand: true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.s),
            child: Wrap(
              spacing: Ruang.m,
              children: [
                for (final opsi in FilterRiwayat.values)
                  ChoiceChip(
                    label: Text(opsi.label),
                    selected: _filter == opsi,
                    onSelected: (_) => setState(() => _filter = opsi),
                  ),
              ],
            ),
          ),
          if (store.error case final pesan? when store.daftar.isNotEmpty)
            ListTile(
              title: Text(pesan),
              trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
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
      return RefreshIndicator(
        onRefresh: store.muat,
        child: IsiBisaDitarik(
          child: TampilanKosong(
            icon: Icons.history,
            pesan: _filter == FilterRiwayat.semua
                ? 'Belum ada riwayat bimbingan.'
                : 'Tidak ada riwayat pada filter ${_filter.label}.',
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        itemCount: tampil.length,
        separatorBuilder: (_, _) => const SizedBox(height: Ruang.l),
        itemBuilder: (_, i) => KartuRiwayat(
          bimbingan: tampil[i],
          onTap: widget.bisaBukaDetail ? () => _bukaBimbingan(tampil[i]) : null,
        ),
      ),
    );
  }
}
