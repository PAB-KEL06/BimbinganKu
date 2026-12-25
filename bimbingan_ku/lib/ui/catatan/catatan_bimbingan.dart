import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/catatan/isi_catatan_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class CatatanBimbingan extends StatefulWidget {
  const CatatanBimbingan({super.key, required this.id, this.onPilihTab});

  final int id;
  final ValueChanged<int>? onPilihTab;

  @override
  State<CatatanBimbingan> createState() => _CatatanBimbinganState();
}

class _CatatanBimbinganState extends State<CatatanBimbingan> {
  final _draf = <int, TindakLanjut>{};
  bool _menyimpan = false;
  String? _error;

  Bimbingan? _catatan(BimbinganStore store) => store.daftar
      .where(
        (item) =>
            item.id == widget.id && item.nim == store.nim && item.status == StatusBimbingan.selesai,
      )
      .firstOrNull;

  void _centang(int indeks, TindakLanjut butir, bool selesai) {
    if (_menyimpan) return;
    setState(() {
      if (selesai == butir.selesai) {
        _draf.remove(indeks);
      } else {
        _draf[indeks] = TindakLanjut(teks: butir.teks, selesai: selesai);
      }
      _error = null;
    });
  }

  Future<void> _simpan(BimbinganStore store) async {
    if (_menyimpan || store.menyimpan || store.memuat) return;
    if (_draf.isEmpty) {
      _kembaliKeRiwayat();
      return;
    }
    setState(() {
      _menyimpan = true;
      _error = null;
    });

    String? pesan;
    for (final MapEntry(:key, :value) in _draf.entries.toList()) {
      final butir = _catatan(store)?.tindakLanjut.elementAtOrNull(key);
      if (butir?.teks != value.teks) {
        _draf.remove(key);
        pesan = 'Daftar tindak lanjut berubah. Periksa kembali pilihanmu.';
        break;
      }
      if (butir!.selesai != value.selesai) {
        final berhasil = await store.centangTindakLanjut(
          id: widget.id,
          butir: key,
          selesai: value.selesai,
        );
        if (!mounted) return;
        if (!berhasil) {
          pesan = store.error ?? 'Tindak lanjut gagal disimpan. Coba lagi.';
          break;
        }
      }
      _draf.remove(key);
    }

    setState(() {
      _menyimpan = false;
      _error = pesan;
    });
    if (pesan != null) return;
    ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Perubahan disimpan')));
    _kembaliKeRiwayat();
  }

  void _kembaliKeRiwayat() {
    final navigator = Navigator.of(context);
    if (navigator.canPop()) {
      navigator.pop();
      widget.onPilihTab?.call(1);
    }
  }

  Future<void> _pindahTab(int indeks) async {
    if (_menyimpan) return;
    if (_draf.isNotEmpty && !await konfirmasiBuang(context)) return;
    if (!mounted) return;
    Navigator.of(context).pop();
    widget.onPilihTab!(indeks);
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final bimbingan = _catatan(store);
    final tema = Theme.of(context);
    final aktif = !_menyimpan && !store.memuat && !store.menyimpan;
    final error = _error ?? (bimbingan == null ? store.error : null);

    return PopScope(
      canPop: !_menyimpan && _draf.isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _menyimpan) return;
        if (await konfirmasiBuang(context) && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        backgroundColor: latarBeranda(tema),
        appBar: HeaderBeranda(
          judul: 'Catatan & Tindak Lanjut',
          sesuaikanJudul: true,
          aksi: TextButton(
            onPressed: _menyimpan ? null : () => Navigator.of(context).maybePop(),
            child: const Text('‹ Kembali'),
          ),
        ),
        bottomNavigationBar: NavigasiBeranda(
          indeksAktif: 1,
          onBeranda: () => Navigator.of(context).maybePop(),
          onPilihTab: widget.onPilihTab == null ? null : _pindahTab,
          aktif: !_menyimpan,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                children: [
                  if (bimbingan != null)
                    IsiCatatanBimbingan(
                      bimbingan: bimbingan,
                      draf: _draf,
                      error: error,
                      menyimpan: _menyimpan,
                      onCentang: aktif ? _centang : null,
                      onSimpan: aktif && bimbingan.tindakLanjut.isNotEmpty
                          ? () => _simpan(store)
                          : null,
                    )
                  else if (store.memuat)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    Text(error ?? 'Catatan bimbingan tidak tersedia.'),
                    if (error != null)
                      TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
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
