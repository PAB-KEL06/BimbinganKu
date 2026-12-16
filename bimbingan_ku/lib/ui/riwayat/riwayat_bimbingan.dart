import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/catatan/catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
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
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Row(
              children: [
                for (final opsi in FilterRiwayat.values) ...[
                  ChoiceChip(
                    label: Text(opsi.label),
                    selected: _filter == opsi,
                    onSelected: (_) => setState(() => _filter = opsi),
                  ),
                  if (opsi != FilterRiwayat.values.last) const SizedBox(width: 8),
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
      return const _SkeletonRiwayat();
    }
    if (store.error != null && store.daftar.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(store.error!, textAlign: TextAlign.center),
              const SizedBox(height: 12),
              FilledButton(onPressed: store.muat, child: const Text('Coba lagi')),
            ],
          ),
        ),
      );
    }
    if (tampil.isEmpty) {
      return Center(
        child: Text(
          _filter == FilterRiwayat.semua
              ? 'Belum ada riwayat bimbingan.'
              : 'Tidak ada riwayat pada filter ${_filter.label}.',
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        itemCount: tampil.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _KartuRiwayat(
          bimbingan: tampil[i],
          onTap: widget.bisaBukaDetail ? () => _bukaBimbingan(tampil[i]) : null,
        ),
      ),
    );
  }
}

class _KartuRiwayat extends StatelessWidget {
  const _KartuRiwayat({required this.bimbingan, this.onTap});

  final Bimbingan bimbingan;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(
          color: tema.brightness == Brightness.light
              ? Warna.garis
              : tema.colorScheme.outlineVariant,
        ),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      bimbingan.topik,
                      style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ChipStatusBimbingan(status: bimbingan.status),
                ],
              ),
              const SizedBox(height: 4),
              Text(
                formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai),
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              Text(
                jadwal.lokasi,
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _SkeletonRiwayat extends StatelessWidget {
  const _SkeletonRiwayat();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.separated(
      key: const Key('riwayat-memuat'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        height: 84,
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(14)),
      ),
    );
  }
}
