import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:material_ui/material_ui.dart';

/// Bagian Profil untuk mengganti kata sandi akun yang sedang masuk.
class GantiKataSandi extends StatefulWidget {
  const GantiKataSandi({super.key, required this.sesi});

  final SesiLogin sesi;

  @override
  State<GantiKataSandi> createState() => _GantiKataSandiState();
}

class _GantiKataSandiState extends State<GantiKataSandi> {
  final _kunci = GlobalKey<FormState>();
  final _lama = TextEditingController();
  final _baru = TextEditingController();
  final _ulang = TextEditingController();
  bool _mengirim = false;
  String? _galat;

  @override
  void dispose() {
    _lama.dispose();
    _baru.dispose();
    _ulang.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_kunci.currentState!.validate()) return;
    final pesan = ScaffoldMessenger.of(context);
    setState(() {
      _mengirim = true;
      _galat = null;
    });
    try {
      await widget.sesi.gantiSandi(_lama.text, _baru.text);
      if (!mounted) return;
      _kunci.currentState!.reset();
      pesan.showSnackBar(const SnackBar(content: Text('Kata sandi diganti.')));
    } on ApiException catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _mengirim = false);
    }
  }

  Widget _isian(
    String kunci,
    String label,
    TextEditingController isian,
    String? Function(String) cek,
  ) => TextFormField(
    key: Key(kunci),
    controller: isian,
    enabled: !_mengirim,
    obscureText: true,
    decoration: InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
    ),
    validator: (nilai) => cek(nilai ?? ''),
  );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Form(
      key: _kunci,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: Ruang.m,
        children: [
          Text('Ganti Kata Sandi', style: tema.textTheme.titleMedium),
          _isian(
            'sandi-lama',
            'Kata sandi lama',
            _lama,
            (v) => v.isEmpty ? 'Kata sandi lama wajib diisi.' : null,
          ),
          _isian(
            'sandi-baru',
            'Kata sandi baru',
            _baru,
            (v) => v.length < 8 ? 'Minimal 8 karakter.' : null,
          ),
          _isian(
            'sandi-ulang',
            'Ulangi kata sandi baru',
            _ulang,
            (v) => v != _baru.text ? 'Tidak sama dengan kata sandi baru.' : null,
          ),
          if (_galat != null)
            Semantics(
              liveRegion: true,
              child: Text(_galat!, style: TextStyle(color: tema.colorScheme.error)),
            ),
          OutlinedButton(
            style: OutlinedButton.styleFrom(
              minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
            ),
            onPressed: _mengirim ? null : _kirim,
            child: const Text('Ganti Kata Sandi'),
          ),
        ],
      ),
    );
  }
}
