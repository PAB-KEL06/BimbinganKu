import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Filter riwayat dosen: layar 12 (Semua), 12a (Disetujui), dan 12b (Selesai).
enum FilterRiwayatDosen {
  semua('Semua'),
  disetujui('Disetujui'),
  selesai('Selesai');

  const FilterRiwayatDosen(this.label);
  final String label;
}

/// Layar 12 — Riwayat Bimbingan Dosen.
class LayarRiwayatBimbinganDosen extends StatefulWidget {
  const LayarRiwayatBimbinganDosen({super.key});

  @override
  State<LayarRiwayatBimbinganDosen> createState() => _LayarRiwayatBimbinganDosenState();
}

class _LayarRiwayatBimbinganDosenState extends State<LayarRiwayatBimbinganDosen> {
  FilterRiwayatDosen _filter = FilterRiwayatDosen.semua;

  List<Bimbingan> _terapkanFilter(List<Bimbingan> sumber) {
    final terurut = [...sumber]..sort((a, b) => b.slot.tanggal.compareTo(a.slot.tanggal));
    if (_filter == FilterRiwayatDosen.semua) return terurut;
    final status = _filter == FilterRiwayatDosen.disetujui
        ? StatusBimbingan.disetujui
        : StatusBimbingan.selesai;
    return [
      for (final b in terurut)
        if (b.status == status) b,
    ];
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final tampil = _terapkanFilter(store.daftar);

    return Scaffold(
      appBar: AppBar(title: const Text('Riwayat Bimbingan Dosen')),
      body: Column(
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.m),
            child: Row(
              children: [
                for (final opsi in FilterRiwayatDosen.values) ...[
                  ChoiceChip(
                    label: Text(opsi.label),
                    selected: _filter == opsi,
                    onSelected: (_) => setState(() => _filter = opsi),
                  ),
                  if (opsi != FilterRiwayatDosen.values.last) const SizedBox(width: Ruang.m),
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
      return const _SkeletonRiwayatDosen();
    }
    if (store.error != null && store.daftar.isEmpty) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(Ruang.xxl),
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
        key: const Key('riwayat-dosen-kosong'),
        child: Text(
          _filter == FilterRiwayatDosen.semua
              ? 'Belum ada riwayat bimbingan.'
              : 'Tidak ada riwayat pada filter ${_filter.label}.',
          textAlign: TextAlign.center,
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: store.muat,
      child: ListView.separated(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        itemCount: tampil.length,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, i) => _KartuRiwayatDosen(bimbingan: tampil[i]),
      ),
    );
  }
}

class _KartuRiwayatDosen extends StatelessWidget {
  const _KartuRiwayatDosen({required this.bimbingan});

  final Bimbingan bimbingan;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    final teksIsi = tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant);
    final jadwalTeks = formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai);

    return Card.outlined(
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Bimbingan ${bimbingan.id} • ${bimbingan.mahasiswa}',
              style: tema.textTheme.titleSmall,
            ),
            const SizedBox(height: Ruang.s),
            Text('${bimbingan.topik} • $jadwalTeks', style: teksIsi),
            const SizedBox(height: Ruang.m),
            ChipStatusBimbingan(status: bimbingan.status),
          ],
        ),
      ),
    );
  }
}

class _SkeletonRiwayatDosen extends StatelessWidget {
  const _SkeletonRiwayatDosen();

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.separated(
      key: const Key('riwayat-dosen-memuat'),
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: 3,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        height: 84,
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(Ruang.sudut)),
      ),
    );
  }
}
