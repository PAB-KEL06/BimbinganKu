import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Header/app bar bersama untuk layar aplikasi.
///
/// Bisa menampilkan brand "BimbinganKu" + judul layar, atau judul biasa.
class HeaderLayar extends StatelessWidget implements PreferredSizeWidget {
  const HeaderLayar({
    super.key,
    required this.judul,
    this.subjudul,
    this.tampilkanBrand = false,
    this.actions,
    this.leading,
  });

  final String judul;
  final String? subjudul;
  final bool tampilkanBrand;
  final List<Widget>? actions;
  final Widget? leading;

  @override
  Size get preferredSize => const Size.fromHeight(kToolbarHeight);

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    final warna = tema.colorScheme;

    final title = tampilkanBrand
        ? Row(
            children: [
              Container(
                width: 38,
                height: 38,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: warna.primary,
                  borderRadius: BorderRadius.circular(11),
                ),
                child: Text(
                  'BK',
                  style: tema.textTheme.labelMedium?.copyWith(color: warna.onPrimary),
                ),
              ),
              const SizedBox(width: 9),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'BimbinganKu',
                      style: tema.textTheme.titleSmall?.copyWith(color: warna.primary),
                    ),
                    Text(
                      judul,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tema.textTheme.titleLarge,
                    ),
                  ],
                ),
              ),
            ],
          )
        : (subjudul == null
              ? Text(judul)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(judul, style: tema.textTheme.titleLarge),
                    Text(
                      subjudul!,
                      style: tema.textTheme.bodySmall?.copyWith(color: warna.onSurfaceVariant),
                    ),
                  ],
                ));

    return AppBar(
      backgroundColor: latarAplikasi(tema),
      scrolledUnderElevation: 0,
      titleSpacing: tampilkanBrand ? Ruang.tepi : null,
      leading: leading,
      title: title,
      actions: actions,
    );
  }
}
