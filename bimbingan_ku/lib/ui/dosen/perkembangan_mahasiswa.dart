import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/isi_perkembangan_mahasiswa.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Riwayat satu mahasiswa dengan dosen yang sedang masuk: catatan dan progres tindak lanjut.
class LayarPerkembanganMahasiswa extends StatelessWidget {
  const LayarPerkembanganMahasiswa({super.key, required this.nim});

  final String nim;

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final riwayat = [
      for (final b in store.permintaanDosen)
        if (b.nim == nim) b,
    ]..sort((a, b) => _waktu(b).compareTo(_waktu(a)));

    return Scaffold(
      appBar: HeaderBeranda(
        judul: 'Perkembangan Mahasiswa',
        sesuaikanJudul: true,
        aksi: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('‹ Kembali'),
        ),
      ),
      body: SafeArea(child: _isi(store, riwayat)),
    );
  }

  Widget _isi(BimbinganStore store, List<Bimbingan> riwayat) {
    final error = store.errorPermintaanDosen;
    if (riwayat.isEmpty) {
      if (store.memuatPermintaanDosen) {
        return const TampilanMemuat(keyWidget: Key('perkembangan-memuat'));
      }
      if (error != null) {
        return TampilanError(pesan: error, onCobaLagi: store.muatPermintaanDosen);
      }
      return const TampilanKosong(
        icon: Icons.checklist,
        pesan: 'Belum ada riwayat untuk mahasiswa ini.',
      );
    }
    return RefreshIndicator(
      onRefresh: store.muatPermintaanDosen,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: Ruang.daftar,
        children: [
          if (error != null)
            ListTile(
              title: Text(error),
              trailing: TextButton(
                onPressed: store.muatPermintaanDosen,
                child: const Text('Coba lagi'),
              ),
            ),
          RingkasanMahasiswa(riwayat: riwayat),
          for (final b in riwayat) ...[
            const SizedBox(height: Ruang.l),
            KartuSesiMahasiswa(bimbingan: b),
          ],
        ],
      ),
    );
  }
}

String _waktu(Bimbingan b) => '${b.slot.tanggal} ${b.slot.jamMulai}';
