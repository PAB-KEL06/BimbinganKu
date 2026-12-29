import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/dosen/form_slot.dart';
import 'package:bimbingan_ku/ui/dosen/kartu_slot_dosen.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

class KelolaSlotBimbingan extends StatefulWidget {
  const KelolaSlotBimbingan({super.key, this.aktif = true});

  /// False saat layar tersimpan di belakang tab lain; daftar dimuat ulang ketika kembali aktif.
  final bool aktif;

  @override
  State<KelolaSlotBimbingan> createState() => _KelolaSlotBimbinganState();
}

class _KelolaSlotBimbinganState extends State<KelolaSlotBimbingan> {
  static final _polaJam = RegExp(r'^([01]\d|2[0-3])\.[0-5]\d$');

  final _jamMulai = TextEditingController();
  final _jamSelesai = TextEditingController();
  final _lokasi = TextEditingController();
  String? _tanggal;
  int? _idDiubah;
  Map<String, String> _salah = {};
  String? _galat;
  // Galat store dari simpan/hapus yang gagal; ditampilkan di form, bukan sebagai galat muat daftar.
  String? _galatStore;
  final _gulir = ScrollController();

  @override
  void initState() {
    super.initState();
    _muatUlang();
  }

  @override
  void didUpdateWidget(KelolaSlotBimbingan lama) {
    super.didUpdateWidget(lama);
    if (widget.aktif && !lama.aktif) _muatUlang();
  }

  // Pengajuan, penolakan, dan pembatalan mengubah status slot di server.
  void _muatUlang() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _muatDaftar();
    });
  }

  Future<void> _muatDaftar() {
    // Galat muat yang teksnya sama dengan galat simpan sebelumnya harus tetap tampil di daftar.
    _galatStore = null;
    return context.read<SlotStore>().muat();
  }

  @override
  void dispose() {
    _jamMulai.dispose();
    _jamSelesai.dispose();
    _lokasi.dispose();
    _gulir.dispose();
    super.dispose();
  }

  void _kosongkan() {
    _jamMulai.clear();
    _jamSelesai.clear();
    _lokasi.clear();
    _tanggal = null;
    _idDiubah = null;
    _salah = {};
    _galat = null;
  }

  void _ubah(Slot slot) {
    setState(() {
      _kosongkan();
      _idDiubah = slot.id;
      _tanggal = slot.tanggal;
      _jamMulai.text = slot.jamMulai;
      _jamSelesai.text = slot.jamSelesai;
      _lokasi.text = slot.lokasi;
    });
    if (_gulir.hasClients) {
      _gulir.animateTo(0, duration: const Duration(milliseconds: 200), curve: Curves.easeOut);
    }
  }

  Future<void> _pilihTanggal() async {
    final sekarang = DateTime.now();
    final awal = _tanggal == null ? sekarang : DateTime.parse(_tanggal!);
    final dipilih = await showDatePicker(
      context: context,
      initialDate: awal,
      firstDate: awal.isBefore(sekarang) ? awal : sekarang,
      lastDate: DateTime(sekarang.year + 5),
    );
    if (dipilih == null || !mounted) return;
    setState(() => _tanggal = dipilih.toIso8601String().substring(0, 10));
  }

  String _hariIni() => DateTime.now().toIso8601String().substring(0, 10);

  /// Papan ketik angka lazim memakai titik dua; server hanya menerima HH.mm.
  String _jam(TextEditingController isian) => isian.text.trim().replaceFirst(':', '.');

  // Cermin validasiSlot di server; server tetap menjadi penentu akhir.
  Map<String, String> _periksa() {
    final mulai = _jam(_jamMulai);
    final selesai = _jam(_jamSelesai);
    final salah = <String, String>{};
    if (_tanggal == null) {
      salah['tanggal'] = 'Pilih tanggal.';
    } else if (_tanggal!.compareTo(_hariIni()) < 0) {
      salah['tanggal'] = 'Tanggal tidak boleh sebelum hari ini.';
    }
    if (!_polaJam.hasMatch(mulai)) {
      salah['jamMulai'] = 'Format HH.mm';
    } else if (_idDiubah == null &&
        salah.isEmpty &&
        !jadwalBelumBerakhir(_tanggal!, mulai, DateTime.now())) {
      salah['jamMulai'] = 'Jam mulai sudah lewat.';
    }
    if (!_polaJam.hasMatch(selesai)) {
      salah['jamSelesai'] = 'Format HH.mm';
    } else if (!salah.containsKey('jamMulai') && selesai.compareTo(mulai) <= 0) {
      salah['jamSelesai'] = 'Harus setelah jam mulai';
    }
    final lokasi = _lokasi.text.trim();
    if (lokasi.isEmpty) salah['lokasi'] = 'Lokasi wajib diisi.';
    if (lokasi.length > batasTeksPendek) {
      salah['lokasi'] = 'Lokasi maksimal $batasTeksPendek huruf.';
    }
    return salah;
  }

  Future<void> _simpan() async {
    final salah = _periksa();
    setState(() {
      _salah = salah;
      _galat = null;
    });
    if (salah.isNotEmpty) return;
    final store = context.read<SlotStore>();
    final dosen = context.read<BimbinganStore>().dosen;
    final id = _idDiubah;
    final berhasil = id == null
        ? await store.buka(
            dosen: dosen,
            tanggal: _tanggal!,
            jamMulai: _jam(_jamMulai),
            jamSelesai: _jam(_jamSelesai),
            lokasi: _lokasi.text.trim(),
          )
        : await store.ubah(
            id: id,
            dosen: dosen,
            tanggal: _tanggal!,
            jamMulai: _jam(_jamMulai),
            jamSelesai: _jam(_jamSelesai),
            lokasi: _lokasi.text.trim(),
          );
    if (!mounted) return;
    setState(() {
      if (berhasil) {
        _kosongkan();
      } else {
        _galat = _galatStore = store.error ?? 'Slot tidak dapat disimpan.';
      }
    });
  }

  Future<void> _hapus(Slot slot) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (dialog) => AlertDialog(
        title: const Text('Hapus slot?'),
        content: Text(
          'Slot ${formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai, tampilkanTahun: false)}'
          ' akan dihapus.',
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(dialog, false), child: const Text('Batal')),
          TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Hapus')),
        ],
      ),
    );
    if (yakin != true || !mounted) return;
    final store = context.read<SlotStore>();
    final berhasil = await store.hapus(slot.id);
    if (!mounted) return;
    setState(() {
      if (!berhasil) {
        _galat = _galatStore = store.error ?? 'Slot tidak dapat dihapus.';
      } else if (_idDiubah == slot.id) {
        _kosongkan();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<SlotStore>();
    final dosen = context.read<BimbinganStore>().dosen;
    final slot = store.daftar.where((item) => item.dosen == dosen).toList()
      ..sort((a, b) {
        final urutan = a.tanggal.compareTo(b.tanggal);
        return urutan != 0 ? urutan : a.jamMulai.compareTo(b.jamMulai);
      });
    final bimbingan = context.watch<BimbinganStore>();
    final permintaan = bimbingan.permintaanDosen;
    final slotDiajukan = {for (final item in permintaan) item.slotId};
    final slotSelesai = {
      for (final item in permintaan)
        if (item.status == StatusBimbingan.selesai) item.slotId,
    };
    final sekarang = DateTime.now();
    final tema = Theme.of(context);
    final galatMuat = store.error != _galatStore ? store.error : null;
    return Scaffold(
      backgroundColor: latarBeranda(tema),
      appBar: const HeaderBeranda(
        judul: 'Kelola Slot Bimbingan',
        aksi: SizedBox.shrink(),
        sesuaikanJudul: true,
      ),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: () => Future.wait([_muatDaftar(), bimbingan.muatPermintaanDosen()]),
              child: ListView(
                controller: _gulir,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(Ruang.tepi, Ruang.m, Ruang.tepi, Ruang.xxl),
                children: [
                  Text(
                    'Tentukan waktu yang dapat dipilih mahasiswa.',
                    style: tema.textTheme.bodyMedium,
                  ),
                  const SizedBox(height: Ruang.l),
                  FormSlot(
                    jamMulai: _jamMulai,
                    jamSelesai: _jamSelesai,
                    lokasi: _lokasi,
                    tanggal: _tanggal,
                    salah: _salah,
                    galat: _galat,
                    sedangMengubah: _idDiubah != null,
                    menyimpan: store.menyimpan,
                    memuat: store.memuat,
                    onPilihTanggal: _pilihTanggal,
                    onSimpan: _simpan,
                    onBatalUbah: () => setState(_kosongkan),
                  ),
                  const SizedBox(height: Ruang.xl),
                  Text(
                    'Slot saya',
                    style: tema.textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w800),
                  ),
                  const SizedBox(height: Ruang.m),
                  if (store.memuat && slot.isEmpty)
                    const LinearProgressIndicator(semanticsLabel: 'Memuat slot bimbingan')
                  else if (slot.isEmpty && galatMuat == null)
                    const Text('Belum ada slot bimbingan.'),
                  if (galatMuat case final pesan?)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(pesan),
                      trailing: TextButton(onPressed: store.muat, child: const Text('Coba lagi')),
                    ),
                  for (final item in slot)
                    Padding(
                      padding: const EdgeInsets.only(bottom: Ruang.m),
                      child: BarisSlot(
                        selesai: slotSelesai.contains(item.id),
                        pernahDiajukan: slotDiajukan.contains(item.id),
                        memeriksaRiwayat: permintaan.isEmpty && bimbingan.memuatPermintaanDosen,
                        slot: item,
                        sekarang: sekarang,
                        sibuk: store.menyimpan || store.memuat,
                        onUbah: () => _ubah(item),
                        onHapus: () => _hapus(item),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
