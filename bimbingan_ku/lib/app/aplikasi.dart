import 'package:bimbingan_ku/app/kerangka_navigasi.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:material_ui/material_ui.dart';

/// Widget akar aplikasi BimbinganKu yang menerapkan tema dari `tema.dart`.
class AplikasiBimbinganKu extends StatelessWidget {
  const AplikasiBimbinganKu({super.key, this.home = const KerangkaNavigasi()});

  final Widget home;

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'BimbinganKu',
      debugShowCheckedModeBanner: false,
      theme: buatTema(Brightness.light),
      darkTheme: buatTema(Brightness.dark),
      locale: const Locale('id'),
      supportedLocales: const [Locale('id')],
      localizationsDelegates: GlobalMaterialLocalizations.delegates,
      home: home,
    );
  }
}
