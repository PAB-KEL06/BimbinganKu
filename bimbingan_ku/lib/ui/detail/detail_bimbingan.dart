import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/detail/dialog_ubah_pengajuan.dart';
import 'package:bimbingan_ku/ui/detail/isi_detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/form_ajukan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class DetailBimbingan extends StatefulWidget {
  const DetailBimbingan({super.key, required this.id, this.indeksTab = 0, this.onPilihTab});

  final int id;
  final int indeksTab;
  final ValueChanged<int>? onPilihTab;

  @override
  State<DetailBimbingan> createState() => _DetailBimbinganState();
}

class _DetailBimbinganState extends State<DetailBimbingan> {
  bool _membatalkan = false;
  String? _errorPembatalan;

  Future<void> _batalkan(BimbinganStore store, [String? alasan]) async {
    if (_membatalkan || store.memuat || store.menyimpan) return;
    setState(() {
      _membatalkan = true;
      _errorPembatalan = null;
    });
    final berhasil = await store.batalkan(widget.id, alasan: alasan);
    if (!mounted) return;
    setState(() {
      _membatalkan = false;
      if (!berhasil) _errorPembatalan = store.error ?? 'Pengajuan gagal dibatalkan. Coba lagi.';
    });
  }

  Future<void> _konfirmasiBatalkan(BimbinganStore store) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Batalkan pengajuan?'),
        content: const Text('Slot akan dibuka kembali untuk mahasiswa lain.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Tidak')),
          TextButton(
            onPressed: () => Navigator.pop(dialog, true),
            child: const Text('Ya, batalkan'),
          ),
        ],
      ),
    );
    if (yakin == true && mounted) await _batalkan(store);
  }

  Future<void> _ubah(BimbinganStore store, Bimbingan bimbingan) => showDialog<bool>(
    context: context,
    builder: (_) => DialogUbahPengajuan(store: store, bimbingan: bimbingan),
  );

  Future<void> _ajukanUlang(Bimbingan bimbingan, String? dosen) async {
    final navigator = Navigator.of(context);
    final rute = MaterialPageRoute<bool>(
      builder: (_) => FormAjukan(
        topikAwal: bimbingan.topik,
        tautanAwal: bimbingan.tautanDokumen,
        dosenAwal: dosen,
        onPilihTab: widget.onPilihTab == null ? null : _keluar,
      ),
    );
    final terkirim = await navigator.push(rute);
    if (terkirim != true) return;
    await rute.completed;
    if (mounted) navigator.pop(true);
  }

  /// Menutup layar, dengan konfirmasi bila ada isian yang menahan rute; [tab] dibuka sesudahnya.
  Future<void> _keluar([int? tab]) async {
    final tertahan = ModalRoute.of(context)?.popDisposition == RoutePopDisposition.doNotPop;
    if (tertahan && !await konfirmasiBuang(context)) return;
    if (!mounted) return;
    Navigator.of(context).pop();
    if (tab != null) widget.onPilihTab!(tab);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final bimbingan = store.daftar
        .where((item) => item.id == widget.id && item.nim == store.nim)
        .firstOrNull;
    final dosen = bimbingan?.dosen;
    final tema = Theme.of(context);
    final status = bimbingan?.status;
    final error = status == StatusBimbingan.diajukan
        ? _errorPembatalan ?? store.error
        : store.error;

    return Scaffold(
      backgroundColor: latarBeranda(tema),
      appBar: HeaderBeranda(
        judul: 'Detail Bimbingan',
        aksi: TextButton(
          onPressed: () => Navigator.of(context).maybePop(),
          child: const Text('‹ Kembali'),
        ),
      ),
      bottomNavigationBar: NavigasiBeranda(
        indeksAktif: widget.indeksTab,
        onBeranda: _keluar,
        onPilihTab: widget.onPilihTab == null ? null : _keluar,
        padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: () async {
                setState(() => _errorPembatalan = null);
                await store.muat();
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                children: [
                  if (bimbingan == null && store.memuat)
                    const Center(child: CircularProgressIndicator())
                  else if (bimbingan == null && error == null)
                    const Text('Detail bimbingan tidak tersedia.')
                  else if (bimbingan != null)
                    IsiDetailBimbingan(
                      bimbingan: bimbingan,
                      dosen: dosen,
                      lewat: store.pengajuanLewat(bimbingan),
                      membatalkan: _membatalkan,
                      onBatalkan: store.memuat || store.menyimpan || _membatalkan
                          ? null
                          : () => _konfirmasiBatalkan(store),
                      onBatalDisetujui: store.memuat || store.menyimpan || _membatalkan
                          ? null
                          : (alasan) => _batalkan(store, alasan),
                      onAjukanUlang: () => _ajukanUlang(bimbingan, dosen),
                      onUbah: store.memuat || store.menyimpan
                          ? null
                          : () => _ubah(store, bimbingan),
                    ),
                  if (error != null) ...[
                    const SizedBox(height: 8),
                    Semantics(
                      liveRegion: true,
                      child: Text(error, style: TextStyle(color: tema.colorScheme.error)),
                    ),
                    if (bimbingan == null)
                      TextButton(
                        onPressed: store.memuat ? null : store.muat,
                        child: const Text('Coba lagi'),
                      ),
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
