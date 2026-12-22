import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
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
  const FormAjukan({super.key, this.onPilihTab, this.topikAwal, this.tautanAwal, this.dosenAwal});

  final ValueChanged<int>? onPilihTab;
  final String? topikAwal;
  final String? tautanAwal;
  final String? dosenAwal;

  @override
  State<FormAjukan> createState() => _FormAjukanState();
}

class _FormAjukanState extends State<FormAjukan> {
  final _form = GlobalKey<FormState>();
  final _bidangTopik = GlobalKey<FormFieldState<String>>();
  late final _topik = TextEditingController(text: widget.topikAwal);
  late final _tautan = TextEditingController(text: widget.tautanAwal);
  String? _dosen;
  int? _idSlot;
  bool _validasiAktif = false;
  bool _mengirim = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _dosen = widget.dosenAwal;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) context.read<SlotStore>().muat();
    });
  }

  Future<void> _kirim(List<Slot> jadwal) async {
    if (_mengirim) return;
    setState(() => _validasiAktif = true);
    final slot = jadwal.where((item) => item.id == _idSlot).firstOrNull;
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
    } catch (_) {
      // Respons tak terduga (bukan ApiException) tidak boleh mengunci layar dalam keadaan mengirim.
      if (!mounted) return;
      setState(() {
        _error = 'Terjadi kesalahan. Coba lagi.';
        _mengirim = false;
      });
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
    final pilihanDosen = slotStore.daftar.map((slot) => slot.dosen).toSet();
    final dosenAwal = pilihanDosen.contains(store.dosen)
        ? store.dosen
        : (tersedia.firstOrNull?.dosen ?? pilihanDosen.firstOrNull);
    final dosen = pilihanDosen.contains(_dosen) ? _dosen : dosenAwal;
    final jadwal = tersedia.where((slot) => slot.dosen == dosen).toList()
      ..sort((a, b) {
        final tanggal = a.tanggal.compareTo(b.tanggal);
        return tanggal != 0 ? tanggal : a.jamMulai.compareTo(b.jamMulai);
      });
    final slot = jadwal.where((slot) => slot.id == _idSlot).firstOrNull;
    final kesiapan = sumberKesiapan(store, slotStore.daftar, dosen: dosen, jadwal: slot);
    final tema = Theme.of(context);
    final aktif = !_mengirim && !store.memuat && !store.menyimpan && !slotStore.memuat;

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
              child: SingleChildScrollView(
                padding: const EdgeInsets.fromLTRB(18, 20, 18, 24),
                child: Form(
                  key: _form,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    spacing: 10,
                    children: [
                      Text(
                        'Pilih jadwal dosen yang tersedia.',
                        style: TextStyle(color: tema.colorScheme.onSurfaceVariant),
                      ),
                      PilihanDosen(
                        dosen: dosen,
                        daftar: pilihanDosen,
                        wajib: _validasiAktif,
                        onPilih: aktif
                            ? (nilai) {
                                if (nilai == dosen) return;
                                setState(() {
                                  _dosen = nilai;
                                  _idSlot = null;
                                  _error = null;
                                });
                              }
                            : null,
                      ),
                      PilihanJadwal(
                        dosen: dosen,
                        slot: jadwal,
                        idTerpilih: slot?.id,
                        memuat: slotStore.memuat,
                        error: slotStore.error,
                        errorPilihan: _validasiAktif && jadwal.isNotEmpty && slot == null
                            ? 'Pilih slot bimbingan.'
                            : null,
                        muatUlang:
                            aktif &&
                                (slotStore.error != null ||
                                    (jadwal.isEmpty && dosen != null) ||
                                    pilihanDosen.isEmpty)
                            ? slotStore.muat
                            : null,
                        onPilih: aktif
                            ? (id) => setState(() {
                                _idSlot = id;
                                _error = null;
                              })
                            : null,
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
                      BidangAjukan(
                        label: 'Tautan Dokumen (opsional)',
                        input: TextFormField(
                          controller: _tautan,
                          readOnly: _mengirim,
                          keyboardType: TextInputType.url,
                          decoration: dekorasiAjukan(
                            tema,
                            petunjuk: 'https://drive.google.com/...',
                          ),
                          validator: validasiTautan,
                        ),
                      ),
                      if (kesiapan != null)
                        KartuTindakLanjut(
                          bimbingan: kesiapan,
                          judul: 'Tindak lanjut pertemuan lalu',
                          aktif: !_mengirim,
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
                        onPressed: aktif && tersedia.isNotEmpty ? () => _kirim(jadwal) : null,
                        child: Text(_mengirim ? 'Mengirim…' : 'Kirim Pengajuan'),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
