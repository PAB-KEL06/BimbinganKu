import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:material_ui/material_ui.dart';

class BidangAjukan extends StatelessWidget {
  const BidangAjukan({super.key, required this.label, required this.input});

  final String label;
  final Widget input;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 4,
      children: [
        Text(
          label,
          style: Theme.of(context).textTheme.bodyMedium?.copyWith(fontWeight: FontWeight.w700),
        ),
        Semantics(label: label, child: input),
      ],
    );
  }
}

class PilihanDosen extends StatelessWidget {
  const PilihanDosen({
    super.key,
    required this.dosen,
    required this.daftar,
    required this.wajib,
    this.onPilih,
  });

  final String? dosen;
  final Set<String> daftar;
  final bool wajib;
  final ValueChanged<String?>? onPilih;

  @override
  Widget build(BuildContext context) {
    return BidangAjukan(
      label: 'Dosen Pembimbing',
      input: InputDecorator(
        isEmpty: dosen == null,
        decoration: dekorasiAjukan(
          Theme.of(context),
          error: wajib && dosen == null && daftar.isNotEmpty ? 'Pilih dosen pembimbing.' : null,
        ),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<String>(
            value: dosen,
            hint: const Text('Pilih dosen pembimbing'),
            isExpanded: true,
            isDense: true,
            items: [
              for (final nama in daftar)
                DropdownMenuItem(
                  value: nama,
                  child: Text(nama, overflow: TextOverflow.ellipsis),
                ),
            ],
            onChanged: daftar.isEmpty ? null : onPilih,
          ),
        ),
      ),
    );
  }
}

InputDecoration dekorasiAjukan(ThemeData tema, {String? petunjuk, String? error}) {
  final warna = tema.colorScheme;
  const bentuk = OutlineInputBorder(borderRadius: BorderRadius.all(Radius.circular(10)));
  return InputDecoration(
    hintText: petunjuk,
    errorText: error,
    isDense: true,
    contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
    border: bentuk,
    enabledBorder: bentuk.copyWith(borderSide: BorderSide(color: warna.outline)),
    focusedBorder: bentuk.copyWith(borderSide: BorderSide(color: warna.primary, width: 2)),
    errorBorder: bentuk.copyWith(borderSide: BorderSide(color: warna.error, width: 2)),
    focusedErrorBorder: bentuk.copyWith(borderSide: BorderSide(color: warna.error, width: 2)),
  );
}

String? validasiTopik(String? nilai) {
  final teks = nilai!.trim();
  if (teks.isEmpty) return 'Topik wajib diisi';
  return teks.length > batasTeksPendek ? 'Topik maksimal $batasTeksPendek huruf' : null;
}

String? validasiTautan(String? nilai) {
  final teks = nilai!.trim();
  if (teks.isEmpty) return null;
  if (teks.length > batasTeksPanjang) return 'Tautan maksimal $batasTeksPanjang huruf';
  final uri = Uri.tryParse(teks);
  if (uri != null && (uri.isScheme('http') || uri.isScheme('https')) && uri.host.isNotEmpty) {
    return null;
  }
  return 'Gunakan tautan http atau https.';
}
