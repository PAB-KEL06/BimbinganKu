import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/ui/widgets/header_layar.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar Profil & Pengaturan (layar 06 untuk Mahasiswa, 06b untuk Dosen).
///
/// Mengatur peran pengguna (Mahasiswa/Dosen), nama pengguna, dan sakelar
/// notifikasi yang disimpan melalui [Pengaturan] (`shared_preferences`).
/// Dengan akun login, peran dan nama hanya ditampilkan dari akun.
class LayarProfil extends StatefulWidget {
  const LayarProfil({super.key, this.tampilkanTombolKembali = false});

  final bool tampilkanTombolKembali;

  @override
  State<LayarProfil> createState() => _LayarProfilState();
}

class _LayarProfilState extends State<LayarProfil> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _namaController;
  late PeranPengguna _peranDipilih;
  String? _namaTerakhirDariStore;
  PeranPengguna? _peranTerakhirDariStore;

  @override
  void initState() {
    super.initState();
    final pengaturan = context.read<Pengaturan>();
    _peranDipilih = pengaturan.peran;
    _peranTerakhirDariStore = pengaturan.peran;
    _namaTerakhirDariStore = pengaturan.nama;
    _namaController = TextEditingController(text: pengaturan.nama);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final pengaturan = context.watch<Pengaturan>();
    if (_peranTerakhirDariStore != pengaturan.peran) {
      _peranDipilih = pengaturan.peran;
      _peranTerakhirDariStore = pengaturan.peran;
    }
    if (_namaTerakhirDariStore != pengaturan.nama) {
      _namaController.text = pengaturan.nama;
      _namaTerakhirDariStore = pengaturan.nama;
    }
  }

  @override
  void dispose() {
    _namaController.dispose();
    super.dispose();
  }

  Future<void> _simpan() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    await context.read<Pengaturan>().simpanProfil(peran: _peranDipilih, nama: _namaController.text);
    if (!mounted) return;
    ScaffoldMessenger.of(
      context,
    ).showSnackBar(const SnackBar(content: Text('Pengaturan profil disimpan.')));
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    final pengaturan = context.watch<Pengaturan>();
    final bimbingan = context.watch<BimbinganStore>();
    final isDosen = pengaturan.peran == PeranPengguna.dosen;
    final sesi = context.read<SesiLogin?>();

    return Scaffold(
      backgroundColor: latarAplikasi(tema),
      appBar: HeaderLayar(
        judul: isDosen ? 'Profil Dosen' : 'Profil Mahasiswa',
        subjudul: isDosen ? 'Mode Dosen Pembimbing' : 'Mode Mahasiswa',
        leading: widget.tampilkanTombolKembali ? const BackButton() : null,
      ),
      body: SafeArea(
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(Ruang.tepi, Ruang.m, Ruang.tepi, Ruang.xxl),
                children: [
                  _KartuIdentitas(
                    nama: pengaturan.nama,
                    keterangan: isDosen
                        ? (sesi == null ? 'Peran aktif: Dosen Pembimbing' : 'NIP: ${sesi.username}')
                        : 'NIM: ${bimbingan.nim}',
                    isDosen: isDosen,
                  ),
                  // Peran dan nama akun login ditentukan server, tidak diubah dari sini.
                  if (sesi == null) ...[
                    const SizedBox(height: Ruang.xl),
                    Text('Peran Aplikasi', style: tema.textTheme.titleMedium),
                    const SizedBox(height: Ruang.m),
                    SegmentedButton<PeranPengguna>(
                      segments: const [
                        ButtonSegment<PeranPengguna>(
                          value: PeranPengguna.mahasiswa,
                          label: Text('Mahasiswa'),
                          icon: Icon(Icons.school_outlined),
                        ),
                        ButtonSegment<PeranPengguna>(
                          value: PeranPengguna.dosen,
                          label: Text('Dosen'),
                          icon: Icon(Icons.badge_outlined),
                        ),
                      ],
                      selected: {_peranDipilih},
                      onSelectionChanged: (pilihan) {
                        setState(() => _peranDipilih = pilihan.first);
                      },
                    ),
                    const SizedBox(height: Ruang.xl),
                    Text('Nama Pengguna', style: tema.textTheme.titleMedium),
                    const SizedBox(height: Ruang.m),
                    TextFormField(
                      key: const Key('input-nama-pengguna'),
                      controller: _namaController,
                      textInputAction: TextInputAction.done,
                      decoration: InputDecoration(
                        labelText: _peranDipilih == PeranPengguna.dosen
                            ? 'Nama Dosen'
                            : 'Nama Mahasiswa',
                        hintText: 'Masukkan nama lengkap',
                        border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(Ruang.sudut),
                        ),
                      ),
                      validator: (nilai) {
                        if (nilai == null || nilai.trim().isEmpty) {
                          return 'Nama pengguna wajib diisi.';
                        }
                        return null;
                      },
                    ),
                  ],
                  const SizedBox(height: Ruang.xl),
                  Text('Notifikasi', style: tema.textTheme.titleMedium),
                  const SizedBox(height: Ruang.m),
                  Material(
                    color: permukaanAplikasi(tema),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(Ruang.sudut),
                      side: BorderSide(color: garisAplikasi(tema)),
                    ),
                    clipBehavior: Clip.antiAlias,
                    child: Column(
                      children: [
                        SwitchListTile(
                          title: const Text('Notifikasi Perubahan Status'),
                          subtitle: const Text(
                            'Beri tahu saat pengajuan disetujui, ditolak, atau selesai.',
                          ),
                          value: pengaturan.notifikasiStatus,
                          onChanged: pengaturan.aturNotifikasiStatus,
                        ),
                        Divider(height: 1, color: garisAplikasi(tema)),
                        SwitchListTile(
                          title: const Text('Pengingat Bimbingan H-1'),
                          subtitle: const Text(
                            'Ingatkan sehari sebelum jadwal bimbingan yang disetujui.',
                          ),
                          value: pengaturan.pengingatH1,
                          onChanged: (aktif) {
                            pengaturan.aturPengingatH1(aktif);
                            // Mematikan menghapus semua jadwal, jadi disusun ulang saat dinyalakan.
                            if (aktif) bimbingan.beritahuUlang();
                          },
                        ),
                      ],
                    ),
                  ),
                  if (sesi == null) ...[
                    const SizedBox(height: Ruang.xxl),
                    SizedBox(
                      height: Ruang.tinggiTombol,
                      child: FilledButton(
                        key: const Key('tombol-simpan-profil'),
                        style: FilledButton.styleFrom(
                          backgroundColor: warna.primary,
                          foregroundColor: warna.onPrimary,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(Ruang.sudut),
                          ),
                        ),
                        onPressed: _simpan,
                        child: const Text('Simpan Pengaturan'),
                      ),
                    ),
                  ] else ...[
                    const SizedBox(height: Ruang.xl),
                    OutlinedButton(
                      key: const Key('tombol-keluar'),
                      onPressed: sesi.keluar,
                      child: const Text('Keluar'),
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

class _KartuIdentitas extends StatelessWidget {
  const _KartuIdentitas({required this.nama, required this.keterangan, required this.isDosen});

  final String nama;
  final String keterangan;
  final bool isDosen;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;
    return Container(
      padding: Ruang.isiKartu,
      decoration: BoxDecoration(
        color: panelAplikasi(tema),
        borderRadius: BorderRadius.circular(Ruang.sudut),
        border: Border.all(color: garisAplikasi(tema)),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: warna.primary.withValues(alpha: 0.12),
            foregroundColor: warna.primary,
            child: Icon(isDosen ? Icons.badge_outlined : Icons.school_outlined),
          ),
          const SizedBox(width: Ruang.l),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Halo, $nama', style: tema.textTheme.titleMedium),
                const SizedBox(height: Ruang.xs),
                Text(
                  keterangan,
                  style: tema.textTheme.bodySmall?.copyWith(color: warna.onSurfaceVariant),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
