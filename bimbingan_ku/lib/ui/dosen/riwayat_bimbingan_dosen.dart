import 'dart:async';

import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/cari_mahasiswa.dart';
import 'package:bimbingan_ku/ui/dosen/perkembangan_mahasiswa.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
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
  final _cari = TextEditingController();

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  List<Bimbingan> _terapkanFilter(List<Bimbingan> sumber) {
    final terurut =
        [
          for (final b in sumber)
            if (cocokCariMahasiswa(b, _cari.text)) b,
        ]..sort((a, b) {
          final urutan = b.slot.tanggal.compareTo(a.slot.tanggal);
          return urutan != 0 ? urutan : b.slot.jamMulai.compareTo(a.slot.jamMulai);
        });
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
    final tampil = _terapkanFilter(store.permintaanDosen);

    return Scaffold(
      appBar: const HeaderLayar(judul: 'Riwayat Bimbingan Dosen', tampilkanBrand: true),
      body: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          KolomCariMahasiswa(pengendali: _cari, onUbah: () => setState(() {})),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.s),
            child: Wrap(
              spacing: Ruang.m,
              children: [
                for (final opsi in FilterRiwayatDosen.values)
                  ChoiceChip(
                    label: Text(opsi.label),
                    selected: _filter == opsi,
                    onSelected: (_) => setState(() => _filter = opsi),
                  ),
              ],
            ),
          ),
          Expanded(child: _isi(context, store, tampil)),
        ],
      ),
    );
  }

  Widget _isi(BuildContext context, BimbinganStore store, List<Bimbingan> tampil) {
    final tema = Theme.of(context);
    final sumber = store.permintaanDosen;
    final error = store.errorPermintaanDosen;
    if (store.memuatPermintaanDosen && sumber.isEmpty) {
      return const TampilanMemuat(keyWidget: Key('riwayat-dosen-memuat'));
    }
    if (error != null && sumber.isEmpty) {
      return TampilanError(pesan: error, onCobaLagi: store.muatPermintaanDosen);
    }

    return Column(
      children: [
        if (error != null)
          ListTile(
            title: Text(error),
            trailing: TextButton(
              onPressed: store.muatPermintaanDosen,
              child: const Text('Coba lagi'),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
            onRefresh: store.muatPermintaanDosen,
            child: tampil.isEmpty
                ? IsiBisaDitarik(
                    child: TampilanKosong(
                      key: const Key('riwayat-dosen-kosong'),
                      pesan: _cari.text.trim().isNotEmpty
                          ? 'Tidak ada hasil untuk "${_cari.text.trim()}".'
                          : _filter == FilterRiwayatDosen.semua
                          ? 'Belum ada riwayat bimbingan.'
                          : 'Tidak ada riwayat pada filter ${_filter.label}.',
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: Ruang.daftar,
                    itemCount: tampil.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: Ruang.l),
                    itemBuilder: (_, i) => i == tampil.length
                        ? Text(
                            'Pilih riwayat untuk melihat catatan bimbingan dan tindak lanjut.',
                            style: tema.textTheme.bodySmall?.copyWith(
                              color: tema.colorScheme.onSurfaceVariant,
                            ),
                          )
                        : _KartuRiwayatDosen(bimbingan: tampil[i]),
                  ),
          ),
        ),
      ],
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
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: InkWell(
        onTap: () {
          // Mahasiswa bisa mencentang tindak lanjut kapan saja, jadi ambil progres terbaru.
          unawaited(context.read<BimbinganStore>().muatPermintaanDosen());
          Navigator.of(context).push(
            MaterialPageRoute<void>(builder: (_) => LayarPerkembanganMahasiswa(nim: bimbingan.nim)),
          );
        },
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
      ),
    );
  }
}
