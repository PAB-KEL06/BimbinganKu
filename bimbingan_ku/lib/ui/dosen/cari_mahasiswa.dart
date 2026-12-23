import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:material_ui/material_ui.dart';

/// Benar bila [kata] kosong atau muncul di nama, NIM, atau topik (tanpa peduli huruf besar).
bool cocokCariMahasiswa(Bimbingan b, String kata) {
  final k = kata.trim().toLowerCase();
  if (k.isEmpty) return true;
  return [b.mahasiswa, b.nim, b.topik].any((teks) => teks.toLowerCase().contains(k));
}

/// Kolom pencarian mahasiswa di layar dosen, dengan tombol hapus.
class KolomCariMahasiswa extends StatelessWidget {
  const KolomCariMahasiswa({super.key, required this.pengendali, required this.onUbah});

  final TextEditingController pengendali;
  final VoidCallback onUbah;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(Ruang.xl, Ruang.m, Ruang.xl, 0),
    child: TextField(
      controller: pengendali,
      onChanged: (_) => onUbah(),
      textInputAction: TextInputAction.search,
      decoration: InputDecoration(
        labelText: 'Cari mahasiswa',
        hintText: 'Nama, NIM, atau topik',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: pengendali.text.isEmpty
            ? null
            : IconButton(
                tooltip: 'Hapus pencarian',
                icon: const Icon(Icons.clear),
                onPressed: () {
                  pengendali.clear();
                  onUbah();
                },
              ),
      ),
    ),
  );
}
