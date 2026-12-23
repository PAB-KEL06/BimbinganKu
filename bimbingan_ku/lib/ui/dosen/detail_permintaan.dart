import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/detail/isi_detail_bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar 10 — Detail Permintaan: dosen menyetujui, menolak, atau membatalkan (dengan alasan).
class LayarDetailPermintaan extends StatefulWidget {
  const LayarDetailPermintaan({super.key, required this.id, this.onIsiCatatan});

  final int id;

  /// Dipanggil dari tombol "Isi Catatan Bimbingan" (permintaan disetujui); null menonaktifkannya.
  final ValueChanged<int>? onIsiCatatan;

  @override
  State<LayarDetailPermintaan> createState() => _LayarDetailPermintaanState();
}

class _LayarDetailPermintaanState extends State<LayarDetailPermintaan> {
  final _alasan = TextEditingController();
  bool _mengirim = false;
  String? _errorAlasan;
  String? _error;

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  Future<void> _konfirmasiTidakHadir(BimbinganStore store) async {
    final yakin = await showDialog<bool>(
      context: context,
      builder: (konteks) => AlertDialog(
        title: const Text('Tandai tidak hadir?'),
        content: const Text('Status tidak bisa dikembalikan dan slot tidak dibuka kembali.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(konteks, false), child: const Text('Kembali')),
          FilledButton(
            onPressed: () => Navigator.pop(konteks, true),
            child: const Text('Ya, tidak hadir'),
          ),
        ],
      ),
    );
    if (yakin == true && mounted) await _putuskan(store, StatusBimbingan.tidakHadir);
  }

  Future<void> _putuskan(
    BimbinganStore store,
    StatusBimbingan status, {
    String? alasanBatal,
  }) async {
    if (_mengirim || store.menyimpan) return;
    final alasan = _alasan.text.trim();
    if (status == StatusBimbingan.ditolak && alasan.isEmpty) {
      setState(() => _errorAlasan = 'Alasan penolakan wajib diisi.');
      return;
    }
    setState(() {
      _mengirim = true;
      _error = null;
    });
    final berhasil = await store.ubahStatus(
      id: widget.id,
      status: status,
      alasanTolak: status == StatusBimbingan.ditolak ? alasan : null,
      alasanBatal: alasanBatal,
      olehDosen: true,
    );
    if (!mounted) return;
    setState(() {
      _mengirim = false;
      if (!berhasil) _error = store.error ?? 'Keputusan gagal disimpan. Coba lagi.';
    });
  }

  @override
  Widget build(BuildContext context) {
    final store = context.watch<BimbinganStore>();
    final b = store.permintaanDosen.where((item) => item.id == widget.id).firstOrNull;
    final tema = Theme.of(context);

    return Scaffold(
      appBar: AppBar(title: const Text('Detail Permintaan')),
      body: SafeArea(
        child: Align(
          alignment: Alignment.topCenter,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: RefreshIndicator(
              onRefresh: store.muatPermintaanDosen,
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: Ruang.halaman,
                children: [
                  if (b != null)
                    ..._isi(store, b, tema)
                  else if (store.memuatPermintaanDosen)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    Text(store.errorPermintaanDosen ?? 'Detail permintaan tidak tersedia.'),
                    if (store.errorPermintaanDosen != null)
                      TextButton(
                        onPressed: store.muatPermintaanDosen,
                        child: const Text('Coba lagi'),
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

  List<Widget> _isi(BimbinganStore store, Bimbingan b, ThemeData tema) {
    final jadwal = b.slot;
    final aktif = !_mengirim && !store.menyimpan;
    final bentuk = RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut));
    final tinggi = const Size.fromHeight(Ruang.tinggiTombol);
    final (judulStatus, pesanStatus) = switch (b.status) {
      StatusBimbingan.diajukan => (null, null),
      StatusBimbingan.disetujui => ('Bimbingan disetujui', 'Mahasiswa sudah diberi tahu.'),
      StatusBimbingan.ditolak => ('Pengajuan ditolak', 'Alasan: ${b.alasanTolak ?? '-'}'),
      StatusBimbingan.selesai => ('Bimbingan selesai', b.catatan ?? 'Catatan belum diisi.'),
      StatusBimbingan.tidakHadir => (
        'Mahasiswa tidak hadir',
        'Mahasiswa tercatat tidak hadir pada jadwal ini.',
      ),
      StatusBimbingan.dibatalkan => (
        'Pengajuan dibatalkan',
        [
          if (b.dibatalkanOleh != 'dosen') 'Dibatalkan oleh mahasiswa.',
          ?b.keteranganBatal,
        ].join('\n'),
      ),
    };

    return [
      Align(
        alignment: Alignment.centerLeft,
        child: ChipStatusBimbingan(status: b.status),
      ),
      const SizedBox(height: Ruang.l),
      Text(b.topik, style: tema.textTheme.titleMedium),
      const SizedBox(height: Ruang.l),
      KartuInfo(judul: 'Mahasiswa', isi: '${b.mahasiswa} • ${b.nim}'),
      const SizedBox(height: Ruang.m),
      KartuInfo(
        judul: 'Jadwal yang diajukan',
        isi:
            '${formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai)} • ${jadwal.lokasi}',
      ),
      const SizedBox(height: Ruang.m),
      KartuInfo(judul: 'Topik Bimbingan', isi: b.topik),
      const SizedBox(height: Ruang.m),
      KartuInfo(
        judul: 'Tautan Dokumen',
        isi: b.tautanDokumen ?? 'Belum ada tautan dokumen.',
        bisaDisalin: b.tautanDokumen != null,
      ),
      const SizedBox(height: Ruang.l),
      if (b.status == StatusBimbingan.diajukan) ...[
        TextField(
          controller: _alasan,
          enabled: aktif,
          minLines: 3,
          maxLines: 5,
          textInputAction: TextInputAction.newline,
          decoration: InputDecoration(
            labelText: 'Alasan penolakan (wajib saat Tolak)',
            hintText: 'Tuliskan alasan penolakan kepada mahasiswa...',
            alignLabelWithHint: true,
            errorText: _errorAlasan,
          ),
          onChanged: (_) {
            if (_errorAlasan != null) setState(() => _errorAlasan = null);
          },
        ),
        const SizedBox(height: Ruang.l),
        Row(
          spacing: Ruang.l,
          children: [
            Expanded(
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(minimumSize: tinggi, shape: bentuk),
                onPressed: aktif ? () => _putuskan(store, StatusBimbingan.ditolak) : null,
                child: const Text('Tolak'),
              ),
            ),
            Expanded(
              child: FilledButton(
                style: FilledButton.styleFrom(minimumSize: tinggi, shape: bentuk),
                onPressed: aktif ? () => _putuskan(store, StatusBimbingan.disetujui) : null,
                child: const Text('Setuju'),
              ),
            ),
          ],
        ),
        const SizedBox(height: Ruang.m),
        Text(
          'Keputusan dosen akan memperbarui status pengajuan mahasiswa.',
          style: tema.textTheme.bodySmall?.copyWith(color: tema.colorScheme.onSurfaceVariant),
        ),
      ] else ...[
        Semantics(
          liveRegion: true,
          child: KartuInfo(judul: judulStatus!, isi: pesanStatus!),
        ),
        if (b.status == StatusBimbingan.disetujui) ...[
          const SizedBox(height: Ruang.l),
          FilledButton(
            style: FilledButton.styleFrom(minimumSize: tinggi, shape: bentuk),
            onPressed: widget.onIsiCatatan == null ? null : () => widget.onIsiCatatan!(b.id),
            child: const Text('Isi Catatan Bimbingan'),
          ),
          if (store.sudahMulai(b)) ...[
            const SizedBox(height: Ruang.l),
            OutlinedButton(
              style: OutlinedButton.styleFrom(minimumSize: tinggi, shape: bentuk),
              onPressed: aktif ? () => _konfirmasiTidakHadir(store) : null,
              child: const Text('Tandai tidak hadir'),
            ),
          ],
          const SizedBox(height: Ruang.l),
          FormBatalBimbingan(
            jadwal: jadwal,
            onBatalkan: aktif
                ? (alasan) => _putuskan(store, StatusBimbingan.dibatalkan, alasanBatal: alasan)
                : null,
          ),
        ],
      ],
      if (_error != null) ...[
        const SizedBox(height: Ruang.m),
        Semantics(
          liveRegion: true,
          child: Text(_error!, style: TextStyle(color: tema.colorScheme.error)),
        ),
      ],
    ];
  }
}
