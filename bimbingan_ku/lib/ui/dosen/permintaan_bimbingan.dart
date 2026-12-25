import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/beranda_dosen.dart';
import 'package:bimbingan_ku/ui/dosen/cari_mahasiswa.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Filter permintaan dosen: Diajukan, Disetujui (09d), dan Lainnya (09e).
enum FilterPermintaan {
  diajukan('Diajukan'),
  disetujui('Disetujui'),
  lainnya('Lainnya');

  const FilterPermintaan(this.label);
  final String label;

  bool cocok(StatusBimbingan status) => switch (this) {
    diajukan => status == StatusBimbingan.diajukan,
    disetujui => status == StatusBimbingan.disetujui,
    lainnya => status != StatusBimbingan.diajukan && status != StatusBimbingan.disetujui,
  };
}

/// Layar 09 — Permintaan Bimbingan (daftar + filter) dengan varian 09a–09e.
class LayarPermintaanBimbingan extends StatefulWidget {
  const LayarPermintaanBimbingan({super.key, required this.onKelolaSlot, this.onBuka});

  /// Dipanggil dari keadaan kosong (09c) untuk membuka Kelola Slot.
  final VoidCallback onKelolaSlot;

  /// Dipanggil saat kartu ditekan; tanpa ini kartu tidak dapat ditekan.
  final ValueChanged<Bimbingan>? onBuka;

  @override
  State<LayarPermintaanBimbingan> createState() => _LayarPermintaanBimbinganState();
}

class _LayarPermintaanBimbinganState extends State<LayarPermintaanBimbingan> {
  FilterPermintaan _filter = FilterPermintaan.diajukan;
  final _cari = TextEditingController();

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<BimbinganStore>().muatPermintaanDosen();
    });
  }

  @override
  void dispose() {
    _cari.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final terurut = [...store.permintaanDosen]..sort(permintaanTerbaru);
    final tampil = [
      for (final b in terurut)
        if (_filter.cocok(b.status) && cocokCariMahasiswa(b, _cari.text)) b,
    ];
    final menunggu = terurut.where((b) => FilterPermintaan.diajukan.cocok(b.status)).length;

    return Scaffold(
      appBar: AppBar(title: const Text('Permintaan Bimbingan')),
      body: Column(
        children: [
          KolomCariMahasiswa(pengendali: _cari, onUbah: () => setState(() {})),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Ruang.xl, vertical: Ruang.m),
            child: Align(
              alignment: Alignment.centerLeft,
              child: Wrap(
                spacing: Ruang.m,
                runSpacing: Ruang.m,
                children: [
                  for (final opsi in FilterPermintaan.values)
                    ChoiceChip(
                      label: Text(
                        opsi == FilterPermintaan.diajukan
                            ? '${opsi.label} ($menunggu)'
                            : opsi.label,
                      ),
                      selected: _filter == opsi,
                      onSelected: (_) => setState(() => _filter = opsi),
                    ),
                ],
              ),
            ),
          ),
          Expanded(child: _isi(store, tampil)),
        ],
      ),
    );
  }

  Widget _isi(BimbinganStore store, List<Bimbingan> tampil) {
    final sumber = store.permintaanDosen;
    final error = store.errorPermintaanDosen;
    if (store.memuatPermintaanDosen && sumber.isEmpty) {
      return const TampilanMemuat(keyWidget: Key('permintaan-memuat'));
    }
    if (error != null && sumber.isEmpty) {
      return TampilanError(pesan: error, onCobaLagi: store.muatPermintaanDosen);
    }
    if (sumber.isEmpty) {
      return Column(
        children: [
          Expanded(
            child: RefreshIndicator(
              onRefresh: store.muatPermintaanDosen,
              child: IsiBisaDitarik(
                child: const TampilanKosong(
                  key: Key('permintaan-kosong'),
                  pesan: 'Belum ada permintaan bimbingan.',
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(Ruang.tepi, 0, Ruang.tepi, Ruang.xxl),
            child: FilledButton(
              style: FilledButton.styleFrom(minimumSize: const Size.fromHeight(Ruang.tinggiTombol)),
              onPressed: widget.onKelolaSlot,
              child: const Text('Kelola Slot Bimbingan'),
            ),
          ),
        ],
      );
    }
    final tema = Theme.of(context);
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
                      pesan: _cari.text.trim().isNotEmpty
                          ? 'Tidak ada hasil untuk "${_cari.text.trim()}".'
                          : 'Tidak ada permintaan pada filter ${_filter.label}.',
                    ),
                  )
                : ListView.separated(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: Ruang.daftar,
                    itemCount: tampil.length + 1,
                    separatorBuilder: (_, _) => const SizedBox(height: Ruang.l),
                    itemBuilder: (_, i) {
                      if (i == 0) {
                        return Text('Permintaan terbaru', style: tema.textTheme.titleMedium);
                      }
                      final b = tampil[i - 1];
                      final jadwal = b.slot;
                      return KartuBimbingan(
                        bimbingan: b,
                        subjudul:
                            '${b.mahasiswa}\n${formatJadwal(jadwal.tanggal, jadwal.jamMulai, null, tampilkanTahun: false)}',
                        tampilkanLokasi: false,
                        onTap: widget.onBuka == null ? null : () => widget.onBuka!(b),
                      );
                    },
                  ),
          ),
        ),
      ],
    );
  }
}
