import 'package:material_ui/material_ui.dart';

class BarisTindakLanjut extends StatelessWidget {
  const BarisTindakLanjut({
    super.key,
    required this.teks,
    required this.selesai,
    required this.onChanged,
    this.tinggiMin = 32,
    this.padding = const EdgeInsets.symmetric(horizontal: 12),
  });

  final String teks;
  final bool selesai;
  final ValueChanged<bool?>? onChanged;
  final double tinggiMin;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    return CheckboxListTile(
      contentPadding: padding,
      dense: true,
      minTileHeight: tinggiMin,
      minVerticalPadding: 3,
      horizontalTitleGap: 8,
      checkboxScaleFactor: 0.88,
      checkboxShape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(5)),
      materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      controlAffinity: ListTileControlAffinity.leading,
      title: Text(teks),
      value: selesai,
      onChanged: onChanged,
    );
  }
}
