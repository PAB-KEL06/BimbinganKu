import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/detail_permintaan.dart';
import 'package:bimbingan_ku/ui/dosen/input_catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/kartu_slot_dosen.dart';
import 'package:bimbingan_ku/ui/dosen/permintaan_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/slot_tersedia.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class BerandaDosen extends StatefulWidget {
  const BerandaDosen({super.key, required this.onKelolaSlot, required this.onPengaturan});

  final VoidCallback onKelolaSlot;
  final VoidCallback onPengaturan;

  @override
  State<BerandaDosen> createState() => _BerandaDosenState();
}

class _BerandaDosenState extends State<BerandaDosen> {
  bool _tampilkanSlot = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<BimbinganStore>().muatPermintaanDosen();
      context.read<SlotStore>().periksa();
    });
  }

  void _bukaPermintaan() {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (rute) => LayarPermintaanBimbingan(
          onKelolaSlot: () {
            Navigator.of(rute).pop();
            widget.onKelolaSlot();
          },
          onBuka: (b) => _bukaDetail(Navigator.of(rute), b),
        ),
      ),
    );
  }

  Future<void> _bukaDetail(NavigatorState navigator, Bimbingan b) async {
    await navigator.push(
      MaterialPageRoute<void>(
        builder: (detail) => LayarDetailPermintaan(
          id: b.id,
          onIsiCatatan: (id) => Navigator.of(
            detail,
          ).push(MaterialPageRoute<void>(builder: (_) => LayarInputCatatanBimbingan(id: id))),
        ),
      ),
    );
    // Menolak atau membatalkan di layar detail membuka lagi slotnya.
    if (mounted) await context.read<SlotStore>().muat();
  }

  Future<void> _segarkan() async {
    await Future.wait([
      context.read<BimbinganStore>().muatPermintaanDosen(),
      context.read<SlotStore>().muat(),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final bimbingan = context.watch<BimbinganStore>();
    final slot = context.watch<SlotStore>();
    final sekarang = DateTime.now();
    final permintaan = [
      ...bimbingan.permintaanDosen.where((item) => item.status != StatusBimbingan.dibatalkan),
    ]..sort(permintaanTerbaru);
    final menunggu = permintaan.where((item) => item.status == StatusBimbingan.diajukan).length;
    final slotSaya = jadwalDosen(
      slot.daftar.where((item) => jadwalBelumBerakhir(item.tanggal, item.jamSelesai, sekarang)),
      bimbingan.dosen,
    );
    final slotTersedia = slotSaya.where((item) => slotDosenTersedia(item, sekarang)).length;
    final tema = Theme.of(context);
    final judulBagian = tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800);
    final error = _tampilkanSlot ? slot.error : bimbingan.errorPermintaanDosen;
    final memuat = _tampilkanSlot ? slot.memuat : bimbingan.memuatPermintaanDosen;
    final kosong = _tampilkanSlot ? slotSaya.isEmpty : permintaan.isEmpty;

    return Scaffold(
      backgroundColor: latarBeranda(tema),
      appBar: HeaderBeranda(
        judul: 'Beranda Dosen',
        aksi: IconButton(
          tooltip: 'Pengaturan',
          color: tema.colorScheme.primary,
          icon: const Icon(Icons.notifications_none_rounded, size: 22),
          onPressed: widget.onPengaturan,
        ),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: _segarkan,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                children: [
                  Stack(
                    clipBehavior: Clip.none,
                    children: [
                      const Positioned(
                        top: 0,
                        right: 0,
                        width: 148,
                        height: 154,
                        child: CustomPaint(painter: PitaBeranda(Warna.merahUtama)),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          FractionallySizedBox(
                            alignment: Alignment.centerLeft,
                            widthFactor: 0.78,
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  'Halo, ${bimbingan.dosen}! 👋',
                                  style: tema.textTheme.titleLarge?.copyWith(
                                    fontWeight: FontWeight.w800,
                                  ),
                                ),
                                const SizedBox(height: 3),
                                Text(
                                  'Kelola permintaan dan jadwal bimbingan.',
                                  style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
                                ),
                              ],
                            ),
                          ),
                          const SizedBox(height: 10),
                          IntrinsicHeight(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.stretch,
                              spacing: 10,
                              children: [
                                Expanded(
                                  child: KartuStatistikBeranda(
                                    label: 'Permintaan',
                                    labelSemantik: 'Permintaan menunggu',
                                    jumlah:
                                        permintaan.isEmpty &&
                                            (bimbingan.memuatPermintaanDosen ||
                                                bimbingan.errorPermintaanDosen != null)
                                        ? null
                                        : menunggu,
                                  ),
                                ),
                                Expanded(
                                  child: KartuStatistikBeranda(
                                    label: 'Slot tersedia',
                                    jumlah: slotSaya.isEmpty && (slot.memuat || slot.error != null)
                                        ? null
                                        : slotTersedia,
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 10,
                    children: [
                      ChoiceChip(
                        label: const Text('Permintaan'),
                        showCheckmark: false,
                        selected: !_tampilkanSlot,
                        onSelected: (_) => setState(() => _tampilkanSlot = false),
                      ),
                      ChoiceChip(
                        label: const Text('Slot Saya'),
                        showCheckmark: false,
                        selected: _tampilkanSlot,
                        onSelected: (_) => setState(() => _tampilkanSlot = true),
                      ),
                    ],
                  ),
                  const SizedBox(height: 10),
                  Text(_tampilkanSlot ? 'Slot saya' : 'Permintaan terbaru', style: judulBagian),
                  const SizedBox(height: 6),
                  if (memuat && kosong)
                    const LinearProgressIndicator(semanticsLabel: 'Memuat ringkasan dosen')
                  else if (kosong && error == null)
                    Text(
                      _tampilkanSlot
                          ? 'Belum ada slot bimbingan mendatang.'
                          : 'Belum ada permintaan bimbingan.',
                    ),
                  if (error != null)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(error),
                      trailing: TextButton(onPressed: _segarkan, child: const Text('Coba lagi')),
                    ),
                  if (_tampilkanSlot)
                    for (final item in slotSaya.take(2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: KartuSlotDosen(slot: item, sekarang: sekarang),
                      )
                  else
                    for (final item in permintaan.take(2))
                      Padding(
                        padding: const EdgeInsets.only(bottom: 8),
                        child: _KartuPermintaan(
                          bimbingan: item,
                          onTap: () => _bukaDetail(Navigator.of(context), item),
                        ),
                      ),
                  if (!_tampilkanSlot && permintaan.isNotEmpty)
                    Text(
                      'Ketuk permintaan untuk melihat detail dan memberi keputusan.',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                  if (!_tampilkanSlot)
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: _bukaPermintaan,
                        child: const Text('Lihat semua permintaan'),
                      ),
                    ),
                  const SizedBox(height: 6),
                  FilledButton(
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(48),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                      textStyle: tema.textTheme.labelLarge?.copyWith(fontWeight: FontWeight.w700),
                    ),
                    onPressed: widget.onKelolaSlot,
                    child: const Text('Kelola Slot Bimbingan'),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Urutan terbaru dulu: waktu dibuat, lalu id sebagai pemecah seri.
int permintaanTerbaru(Bimbingan a, Bimbingan b) {
  final waktuA = DateTime.tryParse(a.dibuat)?.millisecondsSinceEpoch ?? 0;
  final waktuB = DateTime.tryParse(b.dibuat)?.millisecondsSinceEpoch ?? 0;
  final urutan = waktuB.compareTo(waktuA);
  return urutan == 0 ? b.id.compareTo(a.id) : urutan;
}

class _KartuPermintaan extends StatelessWidget {
  const _KartuPermintaan({required this.bimbingan, required this.onTap});

  final Bimbingan bimbingan;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final jadwal = bimbingan.slot;
    return Card.outlined(
      margin: EdgeInsets.zero,
      clipBehavior: Clip.antiAlias,
      color: permukaanAplikasi(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: garisAplikasi(tema)),
      ),
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 4,
            children: [
              Text(
                '${bimbingan.topik} • ${bimbingan.mahasiswa}',
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
              ),
              Text(
                formatJadwal(jadwal.tanggal, jadwal.jamMulai, null, tampilkanTahun: false),
                style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
              ),
              ChipStatusBimbingan(status: bimbingan.status),
            ],
          ),
        ),
      ),
    );
  }
}
