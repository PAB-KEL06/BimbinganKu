import 'dart:async';

import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/catatan/catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/detail/detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/form_ajukan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class BerandaMahasiswa extends StatefulWidget {
  const BerandaMahasiswa({
    super.key,
    this.tampilkanNavigasi = true,
    this.onPilihTab,
    this.pengajuanTerkirimAwal = false,
  });

  final bool tampilkanNavigasi;
  final ValueChanged<int>? onPilihTab;
  final bool pengajuanTerkirimAwal;

  @override
  State<BerandaMahasiswa> createState() => _BerandaMahasiswaState();
}

class _BerandaMahasiswaState extends State<BerandaMahasiswa> {
  final _gulir = ScrollController();
  late final AppLifecycleListener _siklus;
  Timer? _timerBanner;
  bool _tampilkanBanner = false;

  @override
  void initState() {
    super.initState();
    _siklus = AppLifecycleListener(
      onResume: () {
        if (ModalRoute.isCurrentOf(context) == true) context.read<BimbinganStore>().muat();
      },
    );
    if (widget.pengajuanTerkirimAwal) {
      _tampilkanBanner = true;
      _jadwalkanTutupBanner();
    }
  }

  Future<void> _bukaLayar(Widget layar) async {
    final rute = MaterialPageRoute<bool>(builder: (_) => layar);
    final terkirim = await Navigator.of(context).push(rute);
    if (terkirim != true) return;
    await rute.completed;
    if (!mounted) return;

    if (_gulir.hasClients) _gulir.jumpTo(0);
    setState(() => _tampilkanBanner = true);
    _jadwalkanTutupBanner();
  }

  void _jadwalkanTutupBanner() {
    _timerBanner?.cancel();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _timerBanner = Timer(const Duration(seconds: 2), () {
        setState(() => _tampilkanBanner = false);
      });
    });
  }

  @override
  void dispose() {
    _timerBanner?.cancel();
    _siklus.dispose();
    _gulir.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final terurut = [...store.daftar]..sort(_urutJadwal);
    final aktif = terurut.where(
      (item) => switch (item.status) {
        StatusBimbingan.diajukan || StatusBimbingan.disetujui => true,
        _ => false,
      },
    );
    final sekarang = DateTime.now();
    final berikutnya = aktif.where((item) {
      final jadwal = item.slot;
      return jadwalBelumBerakhir(jadwal.tanggal, jadwal.jamSelesai, sekarang);
    }).firstOrNull;
    final selesai = terurut.reversed.where((item) => item.status == StatusBimbingan.selesai);
    final terakhir = selesai.firstOrNull;
    final tertunda = selesai.expand((item) => item.tindakLanjut).where((item) => !item.selesai);
    final dosen = store.slot.where((item) => item.id == berikutnya?.slotId).firstOrNull?.dosen;
    final memuatPertama = store.memuat && store.daftar.isEmpty;
    final tampilkanIsi = store.error == null || store.daftar.isNotEmpty;
    final tema = Theme.of(context);
    final judulBagian = tema.textTheme.titleMedium;

    return Scaffold(
      backgroundColor: latarBeranda(tema),
      appBar: const HeaderBeranda(),
      bottomNavigationBar: widget.tampilkanNavigasi
          ? NavigasiBeranda(
              onBeranda: () {
                if (_gulir.hasClients) {
                  _gulir.animateTo(
                    0,
                    duration: const Duration(milliseconds: 180),
                    curve: Curves.easeOut,
                  );
                }
              },
            )
          : null,
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: store.muat,
              child: ListView(
                controller: _gulir,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: Ruang.halaman,
                children: [
                  if (_tampilkanBanner) const BannerPengajuan(),
                  RingkasanBeranda(
                    nama: store.mahasiswa.trim().split(' ').first,
                    jadwalAktif: aktif.length,
                    tindakLanjut: tertunda.length,
                    tampilkanKartu: !memuatPertama && tampilkanIsi,
                  ),
                  const SizedBox(height: Ruang.kartu),
                  if (memuatPertama)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    if (store.error case final pesan?)
                      ListTile(
                        title: Text(pesan),
                        trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
                      ),
                    if (tampilkanIsi) ...[
                      Text('Bimbingan berikutnya', style: judulBagian),
                      const SizedBox(height: Ruang.m),
                      KartuBimbinganBerikutnya(bimbingan: berikutnya, dosen: dosen),
                      const SizedBox(height: 10),
                      Text('Tindak lanjut terakhir', style: judulBagian),
                      const SizedBox(height: Ruang.m),
                      const SizedBox(height: 8),
                      KartuBimbinganBerikutnya(
                        bimbingan: berikutnya,
                        dosen: dosen,
                        onTap: berikutnya == null
                            ? null
                            : () => _bukaLayar(
                                DetailBimbingan(id: berikutnya.id, onPilihTab: widget.onPilihTab),
                              ),
                      ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(child: Text('Tindak lanjut terakhir', style: judulBagian)),
                          if (terakhir != null)
                            TextButton(
                              onPressed: () => _bukaLayar(
                                CatatanBimbingan(id: terakhir.id, onPilihTab: widget.onPilihTab),
                              ),
                              child: const Text('Lihat Catatan'),
                            ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      KartuTindakLanjut(bimbingan: terakhir),
                      const SizedBox(height: Ruang.kartu),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Ruang.sudut),
                          ),
                          textStyle: tema.textTheme.labelLarge,
                        ),
                        onPressed: store.memuat || store.menyimpan
                            ? null
                            : () => _bukaLayar(FormAjukan(onPilihTab: widget.onPilihTab)),
                        child: const Text('Ajukan Bimbingan'),
                      ),
                    ],
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

int _urutJadwal(Bimbingan a, Bimbingan b) {
  final tanggal = a.slot.tanggal.compareTo(b.slot.tanggal);
  if (tanggal != 0) return tanggal;
  final jam = a.slot.jamMulai.compareTo(b.slot.jamMulai);
  return jam != 0 ? jam : a.id.compareTo(b.id);
}
