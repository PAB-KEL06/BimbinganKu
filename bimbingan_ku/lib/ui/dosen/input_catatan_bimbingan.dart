import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar 11 — Input Catatan Bimbingan: catatan wajib, tindak lanjut, lalu selesaikan.
class LayarInputCatatanBimbingan extends StatefulWidget {
  const LayarInputCatatanBimbingan({super.key, required this.id});

  final int id;

  @override
  State<LayarInputCatatanBimbingan> createState() => _LayarInputCatatanBimbinganState();
}

class _LayarInputCatatanBimbinganState extends State<LayarInputCatatanBimbingan> {
  final _catatan = TextEditingController();
  final _butir = <TextEditingController>[];
  late final SesiLogin? _sesi;
  bool _mengirim = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _sesi = context.read<SesiLogin?>();
    final draf = _sesi?.ambilDraf(widget.id);
    if (draf == null) return;
    _catatan.text = draf.first;
    _butir.addAll(draf.skip(1).map((teks) => TextEditingController(text: teks)));
  }

  @override
  void dispose() {
    // Ditutup karena sesi habis, bukan oleh pengguna: isian dikembalikan setelah masuk lagi.
    if (_sesi?.sudahMasuk == false && _adaIsian) {
      _sesi!.simpanDraf(widget.id, [_catatan.text, for (final c in _butir) c.text]);
    }
    _catatan.dispose();
    for (final c in _butir) {
      c.dispose();
    }
    super.dispose();
  }

  bool get _adaIsian => [_catatan, ..._butir].any((c) => c.text.trim().isNotEmpty);

  bool _butirTerlaluPanjang(TextEditingController c) => c.text.trim().length > batasTeksPendek;

  Future<void> _simpan(BimbinganStore store) async {
    if (_mengirim || store.menyimpan) return;
    if (_catatan.text.trim().isEmpty) {
      setState(() => _error = 'Catatan bimbingan wajib diisi.');
      return;
    }
    if (_butir.any(_butirTerlaluPanjang)) return;
    setState(() {
      _mengirim = true;
      _error = null;
    });
    var berhasil = false;
    try {
      berhasil = await store.simpanCatatan(
        id: widget.id,
        catatan: _catatan.text,
        tindakLanjut: [
          for (final c in _butir)
            if (c.text.trim().isNotEmpty) c.text.trim(),
        ],
      );
    } catch (_) {
      // Respons tak terduga (bukan ApiException) tidak boleh mengunci layar dalam keadaan mengirim.
    }
    if (!mounted) return;
    if (berhasil) {
      ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Catatan disimpan')));
      Navigator.of(context).pop();
      return;
    }
    setState(() {
      _mengirim = false;
      _error = store.error ?? 'Catatan gagal disimpan. Coba lagi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final b = store.permintaanDosen.where((item) => item.id == widget.id).firstOrNull;
    final tema = Theme.of(context);
    final aktif = !_mengirim && !store.menyimpan;

    return PopScope(
      canPop: !_mengirim && !_adaIsian,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _mengirim) return;
        if (await konfirmasiBuang(context) && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(title: const Text('Input Catatan Bimbingan')),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: ListView(
                padding: Ruang.halaman,
                children: [
                  if (b == null)
                    const Text('Bimbingan tidak ditemukan.')
                  else if (b.status != StatusBimbingan.disetujui)
                    const Text('Catatan hanya dapat diisi untuk bimbingan yang disetujui.')
                  else ...[
                    Text('Bimbingan ${b.id} – ${b.topik}', style: tema.textTheme.titleMedium),
                    const SizedBox(height: Ruang.m),
                    Text('Mahasiswa: ${b.mahasiswa}'),
                    if (b.kesiapan != null) ...[
                      const SizedBox(height: Ruang.m),
                      Align(
                        alignment: Alignment.centerLeft,
                        child: Chip(
                          label: Text('Kesiapan ${b.kesiapan!.selesai}/${b.kesiapan!.total}'),
                        ),
                      ),
                    ],
                    const SizedBox(height: Ruang.l),
                    TextField(
                      key: const Key('isian-catatan'),
                      controller: _catatan,
                      enabled: aktif,
                      minLines: 4,
                      maxLines: 8,
                      decoration: InputDecoration(
                        labelText: 'Catatan hasil bimbingan',
                        alignLabelWithHint: true,
                        errorText: _error == 'Catatan bimbingan wajib diisi.' ? _error : null,
                      ),
                      onChanged: (_) => setState(() => _error = null),
                    ),
                    const SizedBox(height: Ruang.l),
                    Text('Daftar tindak lanjut', style: tema.textTheme.titleSmall),
                    for (var i = 0; i < _butir.length; i++)
                      Padding(
                        padding: const EdgeInsets.only(top: Ruang.m),
                        child: TextField(
                          key: Key('tindak-lanjut-$i'),
                          controller: _butir[i],
                          enabled: aktif,
                          decoration: InputDecoration(
                            labelText: 'Tindak lanjut ${i + 1}',
                            errorText: _butirTerlaluPanjang(_butir[i])
                                ? 'Tindak lanjut maksimal $batasTeksPendek huruf.'
                                : null,
                          ),
                          onChanged: (_) => setState(() {}),
                        ),
                      ),
                    Align(
                      alignment: Alignment.centerLeft,
                      child: TextButton(
                        onPressed: aktif
                            ? () => setState(() => _butir.add(TextEditingController()))
                            : null,
                        child: const Text('+ Tambah tindak lanjut'),
                      ),
                    ),
                    Text(
                      'Mahasiswa dapat mencentang tindak lanjut yang telah selesai.',
                      style: tema.textTheme.bodySmall?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: Ruang.l),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Ruang.sudut),
                        ),
                      ),
                      onPressed: aktif ? () => _simpan(store) : null,
                      child: const Text('Simpan Catatan & Selesaikan'),
                    ),
                    if (_error != null && _error != 'Catatan bimbingan wajib diisi.') ...[
                      const SizedBox(height: Ruang.m),
                      Semantics(
                        liveRegion: true,
                        child: Text(_error!, style: TextStyle(color: tema.colorScheme.error)),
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
