import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';

/// Dialog mengubah topik dan tautan dokumen pengajuan yang masih berstatus diajukan.
class DialogUbahPengajuan extends StatefulWidget {
  const DialogUbahPengajuan({super.key, required this.store, required this.bimbingan});

  final BimbinganStore store;
  final Bimbingan bimbingan;

  @override
  State<DialogUbahPengajuan> createState() => _DialogUbahPengajuanState();
}

class _DialogUbahPengajuanState extends State<DialogUbahPengajuan> {
  final _kunci = GlobalKey<FormState>();
  late final _topik = TextEditingController(text: widget.bimbingan.topik);
  late final _tautan = TextEditingController(text: widget.bimbingan.tautanDokumen);
  bool _menyimpan = false;
  String? _error;

  @override
  void dispose() {
    _topik.dispose();
    _tautan.dispose();
    super.dispose();
  }

  bool get _adaIsian =>
      _topik.text.trim() != widget.bimbingan.topik.trim() ||
      _tautan.text.trim() != (widget.bimbingan.tautanDokumen ?? '').trim();

  Future<void> _simpan() async {
    if (_menyimpan) return;
    if (!_kunci.currentState!.validate()) return setState(() => _error = null);
    setState(() {
      _menyimpan = true;
      _error = null;
    });
    final berhasil = await widget.store.ubahPengajuan(
      id: widget.bimbingan.id,
      topik: _topik.text,
      tautanDokumen: _tautan.text,
    );
    if (!mounted) return;
    if (berhasil) return Navigator.of(context).pop(true);
    setState(() {
      _menyimpan = false;
      _error = widget.store.error ?? 'Perubahan gagal disimpan. Coba lagi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return PopScope(
      canPop: !_menyimpan && !_adaIsian,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || _menyimpan) return;
        if (await konfirmasiBuang(context) && context.mounted) Navigator.of(context).pop(false);
      },
      child: AlertDialog(
        // Mode gelap memakai latar bawaan agar dialog tidak menyatu dengan layar.
        backgroundColor: tema.brightness == Brightness.light ? latarAplikasi(tema) : null,
        insetPadding: const EdgeInsets.all(Ruang.xxl),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.xxl)),
        titleTextStyle: tema.textTheme.titleLarge,
        title: const Text('Ubah Pengajuan'),
        content: SingleChildScrollView(
          child: Form(
            key: _kunci,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: 12,
              children: [
                BidangAjukan(
                  label: 'Topik Bimbingan *',
                  input: TextFormField(
                    controller: _topik,
                    readOnly: _menyimpan,
                    textInputAction: TextInputAction.next,
                    validator: validasiTopik,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                BidangAjukan(
                  label: 'Tautan Dokumen (opsional)',
                  input: TextFormField(
                    controller: _tautan,
                    readOnly: _menyimpan,
                    keyboardType: TextInputType.url,
                    validator: validasiTautan,
                    onChanged: (_) => setState(() {}),
                  ),
                ),
                if (_error case final pesan?) PesanGalat(pesan),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: _menyimpan ? null : () => Navigator.of(context).pop(false),
            child: const Text('Batal'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              minimumSize: const Size(0, 48),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
            ),
            onPressed: _menyimpan ? null : _simpan,
            child: const Text('Simpan'),
          ),
        ],
      ),
    );
  }
}
