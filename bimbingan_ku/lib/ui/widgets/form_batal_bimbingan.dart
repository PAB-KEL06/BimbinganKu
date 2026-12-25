import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/ui/widgets/konfirmasi_buang.dart';
import 'package:material_ui/material_ui.dart';

/// Isian alasan dan tombol untuk membatalkan bimbingan disetujui; kosong setelah jam mulai.
class FormBatalBimbingan extends StatefulWidget {
  const FormBatalBimbingan({super.key, required this.jadwal, required this.onBatalkan});

  final JadwalBimbingan jadwal;

  /// Null menonaktifkan tombol (sedang menyimpan atau memuat).
  final ValueChanged<String>? onBatalkan;

  @override
  State<FormBatalBimbingan> createState() => _FormBatalBimbinganState();
}

class _FormBatalBimbinganState extends State<FormBatalBimbingan> {
  final _alasan = TextEditingController();
  String? _galat;

  @override
  void dispose() {
    _alasan.dispose();
    super.dispose();
  }

  void _kirim() {
    final alasan = _alasan.text.trim();
    if (alasan.isEmpty) {
      setState(() => _galat = 'Alasan pembatalan wajib diisi.');
      return;
    }
    widget.onBatalkan!(alasan);
  }

  @override
  Widget build(BuildContext context) {
    final mulai = waktuMulai(widget.jadwal.tanggal, widget.jadwal.jamMulai);
    if (!mulai.isAfter(DateTime.now())) return const SizedBox.shrink();
    final warna = Theme.of(context).colorScheme;

    return PopScope(
      canPop: _alasan.text.trim().isEmpty,
      onPopInvokedWithResult: (didPop, _) async {
        if (didPop || widget.onBatalkan == null) return;
        if (await konfirmasiBuang(context) && context.mounted) Navigator.of(context).pop();
      },
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Ruang.m,
        children: [
          // Tanpa container, pembaca layar menggabungkan kolom ini dengan judul dan status.
          Semantics(
            container: true,
            child: TextField(
              key: const Key('isian-alasan-batal'),
              controller: _alasan,
              enabled: widget.onBatalkan != null,
              minLines: 2,
              maxLines: 4,
              decoration: InputDecoration(
                labelText: 'Alasan pembatalan',
                helperText: 'Untuk jadwal ulang, batalkan lalu ajukan slot lain.',
                alignLabelWithHint: true,
                errorText: _galat,
              ),
              onChanged: (_) => setState(() => _galat = null),
            ),
          ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              foregroundColor: warna.error,
              minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
            ),
            onPressed: widget.onBatalkan == null ? null : _kirim,
            child: const Text('Batalkan Bimbingan'),
          ),
        ],
      ),
    );
  }
}
