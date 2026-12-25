import 'package:material_ui/material_ui.dart';

/// Meminta konfirmasi sebelum isian yang belum disimpan dibuang; true bila pengguna memilih membuang.
Future<bool> konfirmasiBuang(BuildContext context) async {
  final buang = await showDialog<bool>(
    context: context,
    builder: (dialog) => AlertDialog(
      title: const Text('Buang perubahan?'),
      content: const Text('Perubahan yang belum disimpan akan hilang.'),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(dialog, false),
          child: const Text('Tetap di sini'),
        ),
        TextButton(onPressed: () => Navigator.pop(dialog, true), child: const Text('Buang')),
      ],
    ),
  );
  return buang ?? false;
}
