import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Item navigasi bawah bersama.
class NavItemBimbingan {
  const NavItemBimbingan({required this.label, required this.icon});

  final String label;
  final IconData icon;
}

/// Bottom navigation bar bersama untuk peran mahasiswa/dosen.
class BottomNavBimbingan extends StatelessWidget {
  const BottomNavBimbingan({
    super.key,
    required this.items,
    required this.currentIndex,
    required this.onTap,
  });

  final List<NavItemBimbingan> items;
  final int currentIndex;
  final ValueChanged<int> onTap;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    return SafeArea(
      top: false,
      child: DecoratedBox(
        position: DecorationPosition.foreground,
        decoration: BoxDecoration(
          border: Border(top: BorderSide(color: garisAplikasi(tema))),
        ),
        child: BottomNavigationBar(
          type: BottomNavigationBarType.fixed,
          elevation: 0,
          backgroundColor: latarAplikasi(tema),
          currentIndex: currentIndex,
          iconSize: 20,
          selectedLabelStyle: labelNavigasi(tema, aktif: true),
          unselectedLabelStyle: labelNavigasi(tema, aktif: false),
          selectedItemColor: tema.colorScheme.primary,
          unselectedItemColor: tema.colorScheme.onSurfaceVariant,
          items: [
            for (final item in items)
              BottomNavigationBarItem(icon: Icon(item.icon), label: item.label),
          ],
          onTap: onTap,
        ),
      ),
    );
  }
}
