import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

bool slotDosenTersedia(Slot slot, DateTime sekarang) =>
    !slot.terisi && jadwalBelumBerakhir(slot.tanggal, slot.jamSelesai, sekarang);

class KelolaSlotBimbingan extends StatelessWidget {
  const KelolaSlotBimbingan({super.key});

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SlotStore>();
    final dosen = context.read<BimbinganStore>().dosen;
    final slot = store.daftar.where((item) => item.dosen == dosen).toList()
      ..sort((a, b) => b.tanggal.compareTo(a.tanggal));
    final sekarang = DateTime.now();
    final tema = Theme.of(context);
    return Scaffold(
      backgroundColor: latarBeranda(tema),
      appBar: const HeaderBeranda(
        judul: 'Kelola Slot Bimbingan',
        aksi: SizedBox.shrink(),
        sesuaikanJudul: true,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: store.muat,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                children: [
                  Text(
                    'Slot saya',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: 8),
                  if (store.memuat && slot.isEmpty)
                    const LinearProgressIndicator(semanticsLabel: 'Memuat slot bimbingan')
                  else if (slot.isEmpty && store.error == null)
                    const Text('Belum ada slot bimbingan.'),
                  if (store.error case final pesan?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(pesan),
                      trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
                    ),
                  for (final item in slot)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 8),
                      child: KartuSlotDosen(slot: item, sekarang: sekarang),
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

class KartuSlotDosen extends StatelessWidget {
  const KartuSlotDosen({super.key, required this.slot, required this.sekarang});

  final Slot slot;
  final DateTime sekarang;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final status = slot.terisi
        ? 'Terisi'
        : slotDosenTersedia(slot, sekarang)
        ? 'Tersedia'
        : 'Lewat';
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: panelBeranda(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: ListTile(
        title: Text(
          formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai, tampilkanTahun: false),
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(slot.lokasi),
        trailing: Text(status),
      ),
    );
  }
}
