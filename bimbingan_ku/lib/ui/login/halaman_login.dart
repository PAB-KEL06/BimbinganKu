import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:bimbingan_ku/ui/login/kepala_login.dart';
import 'package:bimbingan_ku/ui/login/pita_login.dart';
import 'package:bimbingan_ku/ui/widgets/widgets.dart';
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
  bool _sandiTersembunyi = true;
  String? _galat;

  @override
  void initState() {
    super.initState();
    _galat = context.read<SesiLogin>().pesanKeluar;
  }

  @override
  void dispose() {
    _username.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _kirim() async {
    if (!_kunci.currentState!.validate()) return setState(() => _galat = null);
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

  InputDecoration _dekorasi(IconData ikon, {String? bantuan, Widget? akhir}) => InputDecoration(
    helperText: bantuan,
    prefixIcon: Icon(ikon),
    suffixIcon: akhir,
    border: OutlineInputBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
  );

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Scaffold(
      body: SafeArea(
        child: SingleChildScrollView(
          child: Stack(
            children: [
              const Positioned(top: 0, right: 0, child: PitaLogin()),
              Center(
                child: Padding(
                  padding: Ruang.halaman,
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 400),
                    child: Form(
                      key: _kunci,
                      autovalidateMode: AutovalidateMode.onUserInteraction,
                      child: AutofillGroup(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const KepalaLogin(),
                            const SizedBox(height: Ruang.xxl),
                            BidangAjukan(
                              label: 'NIM / NIP',
                              input: TextFormField(
                                controller: _username,
                                enabled: !_memuat,
                                keyboardType: TextInputType.number,
                                textInputAction: TextInputAction.next,
                                autofillHints: const [AutofillHints.username],
                                decoration: _dekorasi(
                                  Icons.person_outline,
                                  bantuan: 'NIM mahasiswa atau NIP dosen',
                                ),
                                validator: (v) =>
                                    (v ?? '').trim().isEmpty ? 'NIM atau NIP wajib diisi' : null,
                              ),
                            ),
                            const SizedBox(height: Ruang.xl),
                            BidangAjukan(
                              label: 'Kata sandi',
                              input: TextFormField(
                                controller: _password,
                                enabled: !_memuat,
                                obscureText: _sandiTersembunyi,
                                autofillHints: const [AutofillHints.password],
                                onFieldSubmitted: (_) => _kirim(),
                                decoration: _dekorasi(
                                  Icons.lock_outline,
                                  akhir: IconButton(
                                    tooltip: _sandiTersembunyi
                                        ? 'Tampilkan kata sandi'
                                        : 'Sembunyikan kata sandi',
                                    icon: Icon(
                                      _sandiTersembunyi
                                          ? Icons.visibility_outlined
                                          : Icons.visibility_off_outlined,
                                    ),
                                    onPressed: _memuat
                                        ? null
                                        : () => setState(
                                            () => _sandiTersembunyi = !_sandiTersembunyi,
                                          ),
                                  ),
                                ),
                                validator: (v) =>
                                    (v ?? '').isEmpty ? 'Kata sandi wajib diisi' : null,
                              ),
                            ),
                            if (_galat case final pesan?) ...[
                              const SizedBox(height: Ruang.xl),
                              PesanGalat(pesan),
                            ],
                            const SizedBox(height: Ruang.xxl),
                            FilledButton(
                              style: FilledButton.styleFrom(
                                minimumSize: const Size.fromHeight(Ruang.tinggiTombol),
                                shape: RoundedRectangleBorder(
                                  borderRadius: BorderRadius.circular(Ruang.sudut),
                                ),
                                textStyle: tema.textTheme.labelLarge,
                                disabledBackgroundColor: Warna.merahUtama,
                              ),
                              onPressed: _memuat ? null : _kirim,
                              child: _memuat
                                  ? SizedBox.square(
                                      dimension: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Warna.putih,
                                        semanticsLabel: 'Memproses masuk',
                                      ),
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
            ],
          ),
        ),
      ),
    );
  }
}
