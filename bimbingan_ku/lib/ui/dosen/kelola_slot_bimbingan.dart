import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/beranda/navigasi_beranda.dart';
import 'package:bimbingan_ku/ui/beranda/ringkasan_beranda.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

bool slotDosenTersedia(Slot slot, DateTime sekarang) =>
    !slot.terisi && jadwalBelumBerakhir(slot.tanggal, slot.jamSelesai, sekarang);

class KelolaSlotBimbingan extends StatefulWidget {
  const KelolaSlotBimbingan({super.key});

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

  // Cermin validasiSlot di server; server tetap menjadi penentu akhir.
  Map<String, String> _periksa() {
    final mulai = _jamMulai.text.trim();
    final selesai = _jamSelesai.text.trim();
    final salah = <String, String>{};
    if (_tanggal == null) {
      salah['tanggal'] = 'Pilih tanggal.';
    } else if (_tanggal!.compareTo(_hariIni()) < 0) {
      salah['tanggal'] = 'Tanggal tidak boleh sebelum hari ini.';
    }
    if (!_polaJam.hasMatch(mulai)) salah['jamMulai'] = 'Format HH.mm';
    if (!_polaJam.hasMatch(selesai)) {
      salah['jamSelesai'] = 'Format HH.mm';
    } else if (!salah.containsKey('jamMulai') && selesai.compareTo(mulai) <= 0) {
      salah['jamSelesai'] = 'Harus setelah jam mulai';
    }
    if (_lokasi.text.trim().isEmpty) salah['lokasi'] = 'Lokasi wajib diisi.';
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
            jamMulai: _jamMulai.text.trim(),
            jamSelesai: _jamSelesai.text.trim(),
            lokasi: _lokasi.text.trim(),
          )
        : await store.ubah(
            id: id,
            dosen: dosen,
            tanggal: _tanggal!,
            jamMulai: _jamMulai.text.trim(),
            jamSelesai: _jamSelesai.text.trim(),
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
              onRefresh: store.muat,
              child: ListView(
                controller: _gulir,
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(Ruang.tepi, Ruang.m, Ruang.tepi, Ruang.xxl),
                children: [
                  Text(
                    'Tentukan waktu yang dapat dipilih mahasiswa.',
                    style: tema.textTheme.bodyMedium?.copyWith(color: Warna.abuTua),
                  ),
                  const SizedBox(height: Ruang.l),
                  _bentuk(tema, store),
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
                      child: _BarisSlot(
                        slot: item,
                        sekarang: sekarang,
                        sibuk: store.menyimpan,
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

  Widget _bentuk(ThemeData tema, SlotStore store) {
    InputDecoration dekorasi(String kunci, {String? petunjuk}) =>
        dekorasiAjukan(tema, petunjuk: petunjuk, error: _salah[kunci]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Ruang.l,
      children: [
        BidangAjukan(
          label: 'Tanggal',
          input: InkWell(
            key: const Key('tanggal'),
            onTap: _pilihTanggal,
            child: InputDecorator(
              isEmpty: _tanggal == null,
              decoration: dekorasi('tanggal', petunjuk: 'Pilih tanggal'),
              child: _tanggal == null ? null : Text(formatTanggal(_tanggal!)),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Ruang.xl,
          children: [
            Expanded(
              child: BidangAjukan(
                label: 'Jam mulai',
                input: TextField(
                  key: const Key('jamMulai'),
                  enabled: !store.menyimpan,
                  controller: _jamMulai,
                  keyboardType: TextInputType.datetime,
                  decoration: dekorasi('jamMulai', petunjuk: '10.00'),
                ),
              ),
            ),
            Expanded(
              child: BidangAjukan(
                label: 'Jam selesai',
                input: TextField(
                  key: const Key('jamSelesai'),
                  enabled: !store.menyimpan,
                  controller: _jamSelesai,
                  keyboardType: TextInputType.datetime,
                  decoration: dekorasi('jamSelesai', petunjuk: '11.00'),
                ),
              ),
            ),
          ],
        ),
        BidangAjukan(
          label: 'Lokasi',
          input: TextField(
            key: const Key('lokasi'),
            enabled: !store.menyimpan,
            controller: _lokasi,
            decoration: dekorasi('lokasi', petunjuk: 'Ruang dosen atau tautan rapat'),
          ),
        ),
        if (_galat case final pesan?)
          _Pesan(
            judul: 'Permintaan gagal',
            isi: pesan,
            teks: Warna.ditolakTeks,
            latar: Warna.ditolakLatar,
          )
        else
          const _Pesan(
            judul: 'Periksa jadwal sebelum menyimpan',
            isi: 'Slot yang bentrok dengan slot Anda yang lain akan ditolak.',
            teks: Warna.diajukanTeks,
            latar: Warna.diajukanLatar,
          ),
        SizedBox(
          height: Ruang.tinggiTombol,
          child: FilledButton(
            onPressed: store.menyimpan || store.memuat ? null : _simpan,
            child: const Text('Simpan Slot'),
          ),
        ),
        if (_idDiubah != null)
          TextButton(
            onPressed: store.menyimpan ? null : () => setState(_kosongkan),
            child: const Text('Batal ubah'),
          ),
      ],
    );
  }
}

class _Pesan extends StatelessWidget {
  const _Pesan({required this.judul, required this.isi, required this.teks, required this.latar});

  final String judul;
  final String isi;
  final Color teks;
  final Color latar;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context).textTheme;
    return Semantics(
      liveRegion: true,
      child: DecoratedBox(
        decoration: BoxDecoration(color: latar, borderRadius: BorderRadius.circular(Ruang.l)),
        child: Padding(
          padding: Ruang.isiKartu,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(judul, style: tema.titleSmall?.copyWith(color: teks)),
              Text(isi, style: tema.bodySmall?.copyWith(color: teks)),
            ],
          ),
        ),
      ),
    );
  }
}

class _BarisSlot extends StatelessWidget {
  const _BarisSlot({
    required this.slot,
    required this.sekarang,
    required this.sibuk,
    required this.onUbah,
    required this.onHapus,
  });

  final Slot slot;
  final DateTime sekarang;
  final bool sibuk;
  final VoidCallback onUbah;
  final VoidCallback onHapus;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final status = slot.terisi
        ? 'Terisi'
        : slotDosenTersedia(slot, sekarang)
        ? 'Tersedia'
        : 'Lewat';
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: panelBeranda(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(Ruang.sudut),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: Ruang.isiKartu,
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    formatJadwal(
                      slot.tanggal,
                      slot.jamMulai,
                      slot.jamSelesai,
                      tampilkanTahun: false,
                    ),
                    style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
                  ),
                  Text(slot.lokasi, style: tema.textTheme.bodySmall),
                  Text(status, style: tema.textTheme.labelSmall),
                ],
              ),
            ),
            TextButton(onPressed: sibuk || slot.terisi ? null : onUbah, child: const Text('Ubah')),
            TextButton(
              onPressed: sibuk || slot.terisi ? null : onHapus,
              child: const Text('Hapus'),
            ),
          ],
        ),
      ),
    );
  }
}

class KartuSlotDosen extends StatelessWidget {
  const KartuSlotDosen({super.key, required this.slot, required this.sekarang});

  final Slot slot;
  final DateTime sekarang;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final status = slot.terisi
        ? 'Terisi'
        : slotDosenTersedia(slot, sekarang)
        ? 'Tersedia'
        : 'Lewat';
    return Card.outlined(
      margin: EdgeInsets.zero,
      color: panelBeranda(tema),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: tema.colorScheme.outlineVariant),
      ),
      child: ListTile(
        title: Text(
          formatJadwal(slot.tanggal, slot.jamMulai, slot.jamSelesai, tampilkanTahun: false),
          style: tema.textTheme.titleSmall?.copyWith(fontWeight: FontWeight.w700),
        ),
        subtitle: Text(slot.lokasi),
        trailing: Text(status),
      ),
    );
  }
}
