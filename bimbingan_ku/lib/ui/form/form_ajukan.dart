import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FormAjukan extends StatefulWidget {
  const FormAjukan({super.key});

  @override
  State<FormAjukan> createState() => _FormAjukanState();
}

class _FormAjukanState extends State<FormAjukan> {
  final _form = GlobalKey<FormState>();
  final _pilihanSlot = GlobalKey<FormFieldState<int>>();
  final _topik = TextEditingController();
  final _tautan = TextEditingController();
  bool _mengirim = false;
  String? _error;

  Future<void> _kirim() async {
    if (_mengirim || !_form.currentState!.validate()) return;
    final store = context.read<BimbinganStore>();
    setState(() {
      _mengirim = true;
      _error = null;
    });
    try {
      await store.ajukan(
        slotId: _pilihanSlot.currentState!.value!,
        topik: _topik.text.trim(),
        tautanDokumen: _tautan.text.trim().isEmpty ? null : _tautan.text.trim(),
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _error = e.pesan);
      if (e.statusCode == 409) {
        _pilihanSlot.currentState?.didChange(null);
        await store.muat();
      }
      if (mounted) setState(() => _mengirim = false);
    }
  }

  @override
  void dispose() {
    _topik.dispose();
    _tautan.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final sekarang = DateTime.now();
    final slotTersedia = store.slotTersedia
        .where((slot) => jadwalBelumBerakhir(slot.tanggal, slot.jamSelesai, sekarang))
        .toList();
    final dipilih = _pilihanSlot.currentState?.value;
    // Pertahankan nilai dropdown selama animasi kembali setelah slot berhasil dipesan.
    if (_mengirim && dipilih != null && !slotTersedia.any((slot) => slot.id == dipilih)) {
      slotTersedia.addAll(store.slot.where((slot) => slot.id == dipilih));
    }
    final tema = Theme.of(context);
    final warna = tema.colorScheme;

    return PopScope(
      canPop: !_mengirim,
      child: Scaffold(
        appBar: AppBar(title: const Text('Ajukan Bimbingan')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 600),
              child: Form(
                key: _form,
                child: ListView(
                  padding: const EdgeInsets.all(Ruang.xl),
                  children: [
                    if (slotTersedia.isEmpty) ...[
                      const Text('Belum ada slot yang tersedia.'),
                      TextButton(
                        onPressed: _mengirim || store.memuat ? null : store.muat,
                        child: const Text('Muat ulang slot'),
                      ),
                    ] else ...[
                      DropdownButtonFormField<int>(
                        key: _pilihanSlot,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Slot bimbingan',
                          border: OutlineInputBorder(),
                        ),
                        items: [
                          for (final slot in slotTersedia)
                            DropdownMenuItem(
                              value: slot.id,
                              child: Text(
                                '${slot.dosen}\n'
                                '${formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai)}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                        ],
                        onChanged: _mengirim ? null : (_) {},
                        validator: (nilai) => nilai == null ? 'Pilih slot bimbingan.' : null,
                      ),
                      const SizedBox(height: Ruang.l),
                      TextFormField(
                        controller: _topik,
                        readOnly: _mengirim,
                        decoration: const InputDecoration(
                          labelText: 'Topik Bimbingan',
                          border: OutlineInputBorder(),
                        ),
                        validator: (nilai) => nilai!.trim().isEmpty ? 'Isi topik bimbingan.' : null,
                      ),
                      const SizedBox(height: Ruang.l),
                      TextFormField(
                        controller: _tautan,
                        readOnly: _mengirim,
                        keyboardType: TextInputType.url,
                        decoration: const InputDecoration(
                          labelText: 'Tautan Dokumen (opsional)',
                          border: OutlineInputBorder(),
                        ),
                        validator: _validasiTautan,
                      ),
                    ],
                    if (_error ?? store.error case final pesan?) ...[
                      const SizedBox(height: Ruang.l),
                      Text(pesan, style: tema.textTheme.bodyMedium?.copyWith(color: warna.error)),
                    ],
                    const SizedBox(height: 12),
                    FilledButton(
                      onPressed: _mengirim || store.memuat || slotTersedia.isEmpty ? null : _kirim,
                      child: Text(_mengirim ? 'Mengirim…' : 'Kirim Pengajuan'),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

String? _validasiTautan(String? nilai) {
  final teks = nilai!.trim();
  if (teks.isEmpty) return null;
  final uri = Uri.tryParse(teks);
  if (uri != null && (uri.isScheme('http') || uri.isScheme('https')) && uri.host.isNotEmpty) {
    return null;
  }
  return 'Gunakan tautan http atau https.';
}
