import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Tampilan memuat generik untuk daftar (skeleton baris).
class TampilanMemuat extends StatelessWidget {
  const TampilanMemuat({super.key, this.jumlah = 3, this.tinggiItem = 84, this.keyWidget});

  final int jumlah;
  final double tinggiItem;
  final Key? keyWidget;

  @override
  Widget build(BuildContext context) {
    final warna = Theme.of(context).colorScheme.surfaceContainerHighest;
    return ListView.separated(
      key: keyWidget,
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
      itemCount: jumlah,
      separatorBuilder: (_, _) => const SizedBox(height: 10),
      itemBuilder: (_, _) => Container(
        height: tinggiItem,
        decoration: BoxDecoration(color: warna, borderRadius: BorderRadius.circular(Ruang.sudut)),
      ),
    );
  }
}

/// Tampilan error generik dengan tombol "Coba lagi".
class TampilanError extends StatelessWidget {
  const TampilanError({super.key, required this.pesan, required this.onCobaLagi});

  final String pesan;
  final VoidCallback onCobaLagi;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Ruang.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              Icons.error_outline,
              size: 40,
              color: Theme.of(context).colorScheme.onSurfaceVariant,
            ),
            const SizedBox(height: Ruang.m),
            Text(pesan, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
              style: FilledButton.styleFrom(
                minimumSize: const Size(0, 48),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(Ruang.sudut)),
              ),
              onPressed: onCobaLagi,
              child: const Text('Coba lagi'),
            ),
          ],
        ),
      ),
    );
  }
}

/// Tampilan kosong generik untuk daftar.
class TampilanKosong extends StatelessWidget {
  const TampilanKosong({super.key, required this.pesan, this.icon});

  final String pesan;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(Ruang.xxl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) ...[
              Icon(icon, size: 40, color: tema.colorScheme.onSurfaceVariant),
              const SizedBox(height: Ruang.m),
            ],
            Text(
              pesan,
              textAlign: TextAlign.center,
              style: tema.textTheme.bodyMedium?.copyWith(color: tema.colorScheme.onSurfaceVariant),
            ),
          ],
        ),
      ),
    );
  }
}

/// Membuat [child] setinggi area bisa digulir, karena RefreshIndicator butuh isi yang bisa ditarik.
class IsiBisaDitarik extends StatelessWidget {
  const IsiBisaDitarik({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) => CustomScrollView(
    physics: const AlwaysScrollableScrollPhysics(),
    slivers: [SliverFillRemaining(hasScrollBody: false, child: child)],
  );
}
