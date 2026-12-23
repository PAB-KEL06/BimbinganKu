import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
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

  Future<void> _simpan() async {
    if (_menyimpan || !_kunci.currentState!.validate()) return;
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
    return AlertDialog(
      title: const Text('Ubah Pengajuan'),
      content: SingleChildScrollView(
        child: Form(
          key: _kunci,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              TextFormField(
                controller: _topik,
                readOnly: _menyimpan,
                textInputAction: TextInputAction.next,
                decoration: const InputDecoration(labelText: 'Topik Bimbingan *'),
                validator: (nilai) => nilai!.trim().isEmpty ? 'Topik wajib diisi' : null,
              ),
              TextFormField(
                controller: _tautan,
                readOnly: _menyimpan,
                keyboardType: TextInputType.url,
                decoration: const InputDecoration(labelText: 'Tautan Dokumen (opsional)'),
                validator: validasiTautan,
              ),
              if (_error case final pesan?)
                Semantics(
                  liveRegion: true,
                  child: Text(pesan, style: TextStyle(color: tema.colorScheme.error)),
                ),
            ],
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _menyimpan ? null : () => Navigator.of(context).pop(false),
          child: const Text('Batal'),
        ),
        FilledButton(onPressed: _menyimpan ? null : _simpan, child: const Text('Simpan')),
      ],
    );
  }
}
