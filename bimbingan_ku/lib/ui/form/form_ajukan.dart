import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/isi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:bimbingan_ku/ui/form/kesiapan_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/pilihan_jadwal.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class FormAjukan extends StatefulWidget {
  const FormAjukan({super.key, this.onPilihTab});

  final ValueChanged<int>? onPilihTab;

  @override
  State<FormAjukan> createState() => _FormAjukanState();
}

class _FormAjukanState extends State<FormAjukan> {
  final _form = GlobalKey<FormState>();
  final _bidangTopik = GlobalKey<FormFieldState<String>>();
  final _topik = TextEditingController();
  final _tautan = TextEditingController();
  String? _dosen;
  int? _idSlot;
  bool _validasiAktif = false;
  bool _mengirim = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SlotStore>().muat();
    });
  }

  Future<void> _kirim(Slot? slot) async {
    if (_mengirim) return;
    setState(() => _validasiAktif = true);
    final slotValid =
        slot != null && jadwalBelumBerakhir(slot.tanggal, slot.jamSelesai, DateTime.now());
    final formValid = _form.currentState!.validate();
    if (!formValid || !slotValid) {
      if (_bidangTopik.currentState!.hasError) {
        Scrollable.ensureVisible(_bidangTopik.currentContext!, alignment: 0.4);
      }
      return;
    }

    final store = context.read<BimbinganStore>();
    final slotStore = context.read<SlotStore>();
    final tautan = _tautan.text.trim();
    FocusScope.of(context).unfocus();
    setState(() {
      _mengirim = true;
      _error = null;
    });
    try {
      await store.ajukan(
        slotId: slot.id,
        topik: _topik.text.trim(),
        tautanDokumen: tautan.isEmpty ? null : tautan,
      );
      if (mounted) Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.pesan;
        if (e.statusCode == 409) _idSlot = null;
      });
      if (e.statusCode == 409) await slotStore.muat();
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
    final slotStore = context.watch<SlotStore>();
    final sekarang = DateTime.now();
    final terpakai = {
      for (final bimbingan in store.daftar)
        if (switch (bimbingan.status) {
          StatusBimbingan.diajukan || StatusBimbingan.disetujui || StatusBimbingan.selesai => true,
          _ => false,
        })
          bimbingan.slotId,
    };
    final tersedia = slotStore.slotTerbuka
        .where(
          (slot) =>
              !terpakai.contains(slot.id) &&
              jadwalBelumBerakhir(slot.tanggal, slot.jamSelesai, sekarang),
        )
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
        backgroundColor: latarBeranda(tema),
        appBar: HeaderBeranda(
          judul: 'Ajukan Bimbingan',
          aksi: TextButton(
            onPressed: _mengirim ? null : () => Navigator.of(context).maybePop(),
            child: const Text('‹ Kembali'),
          ),
        ),
        bottomNavigationBar: NavigasiBeranda(
          onBeranda: () => Navigator.of(context).pop(),
          onPilihTab: widget.onPilihTab == null
              ? null
              : (indeks) {
                  Navigator.of(context).pop();
                  widget.onPilihTab!(indeks);
                },
          aktif: !_mengirim,
          padding: const EdgeInsets.fromLTRB(18, 0, 18, 12),
        ),
        body: SafeArea(
          child: Align(
            alignment: Alignment.topCenter,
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
                      BidangAjukan(
                        label: 'Topik Bimbingan *',
                        input: TextFormField(
                          key: _bidangTopik,
                          controller: _topik,
                          readOnly: _mengirim,
                          textInputAction: TextInputAction.next,
                          autovalidateMode: _validasiAktif
                              ? AutovalidateMode.onUserInteraction
                              : null,
                          decoration: dekorasiAjukan(tema, petunjuk: 'Tulis topik bimbingan'),
                          validator: (nilai) => nilai!.trim().isEmpty ? 'Topik wajib diisi' : null,
                        ),
                      ),
                      const SizedBox(height: Ruang.l),
                      TextFormField(
                        controller: _topik,
                        readOnly: _mengirim,
                        decoration: const InputDecoration(
                          labelText: 'Topik Bimbingan',
                          border: OutlineInputBorder(),
                        ),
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
                      if (_error case final pesan?)
                        Text(pesan, style: TextStyle(color: tema.colorScheme.error)),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          minimumSize: const Size.fromHeight(48),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                          textStyle: tema.textTheme.labelLarge?.copyWith(
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                        onPressed: aktif && tersedia.isNotEmpty ? () => _kirim(slot) : null,
                        child: Text(_mengirim ? 'Mengirim…' : 'Kirim Pengajuan'),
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
