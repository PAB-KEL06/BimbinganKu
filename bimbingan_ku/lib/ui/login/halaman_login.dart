import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Layar Login (SCRUM-40): NIM atau NIP dan kata sandi, memakai komponen dan token tema yang ada.
class HalamanLogin extends StatefulWidget {
  const HalamanLogin({super.key});

  @override
  State<HalamanLogin> createState() => _HalamanLoginState();
}

class _HalamanLoginState extends State<HalamanLogin> {
  final _kunci = GlobalKey<FormState>();
  final _username = TextEditingController();
  final _password = TextEditingController();
  bool _memuat = false;
  bool _sembunyi = true;
  String? _galat;

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_kunci.currentState!.validate()) return;
    final sesi = context.read<SesiLogin>();
    setState(() {
      _memuat = true;
      _galat = null;
    });
    try {
      await sesi.masuk(_username.text, _password.text);
    } on ApiException catch (e) {
      if (mounted) setState(() => _galat = e.pesan);
    } finally {
      if (mounted) setState(() => _memuat = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: Ruang.halaman,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 400),
              child: Form(
                key: _kunci,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      'BimbinganKu',
                      style: tema.textTheme.headlineSmall?.copyWith(
                        color: tema.colorScheme.primary,
                      ),
                    ),
                    const SizedBox(height: Ruang.s),
                    Text(
                      'Masuk dengan NIM atau NIP.',
                      style: tema.textTheme.bodyMedium?.copyWith(
                        color: tema.colorScheme.onSurfaceVariant,
                      ),
                    ),
                    const SizedBox(height: Ruang.xxl),
                    TextFormField(
                      controller: _username,
                      enabled: !_memuat,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.next,
                      autofillHints: const [AutofillHints.username],
                      decoration: const InputDecoration(labelText: 'NIM / NIP'),
                      validator: (v) =>
                          (v ?? '').trim().isEmpty ? 'NIM atau NIP wajib diisi' : null,
                    ),
                    const SizedBox(height: Ruang.l),
                    TextFormField(
                      controller: _password,
                      enabled: !_memuat,
                      obscureText: _sembunyi,
                      autofillHints: const [AutofillHints.password],
                      onFieldSubmitted: (_) => _kirim(),
                      decoration: InputDecoration(
                        labelText: 'Kata sandi',
                        suffixIcon: IconButton(
                          tooltip: _sembunyi ? 'Tampilkan kata sandi' : 'Sembunyikan kata sandi',
                          icon: Icon(
                            _sembunyi ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                          ),
                          onPressed: _memuat ? null : () => setState(() => _sembunyi = !_sembunyi),
                        ),
                      ),
                      validator: (v) => (v ?? '').isEmpty ? 'Kata sandi wajib diisi' : null,
                    ),
                    if (_galat != null) ...[
                      const SizedBox(height: Ruang.l),
                      Semantics(
                        liveRegion: true,
                        child: Text(
                          _galat!,
                          style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.error),
                        ),
                      ),
                    ],
                    const SizedBox(height: Ruang.xl),
                    FilledButton(
                      style: FilledButton.styleFrom(
                        minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(Ruang.sudut),
                        ),
                        textStyle: tema.textTheme.labelLarge,
                      ),
                      onPressed: _memuat ? null : _kirim,
                      child: _memuat
                          ? const SizedBox.square(
                              dimension: 20,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Text('Masuk'),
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
