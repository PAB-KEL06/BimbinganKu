import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pemeriksa_notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifikasi = NotifikasiLokal();
  await notifikasi.siapkan();
  runApp(BimbinganKuApp(notifikasi: notifikasi));
}

class BimbinganKuApp extends StatelessWidget {
  const BimbinganKuApp({
    super.key,
    this.client,
    this.peranAwal = PeranPengguna.mahasiswa,
    this.notifikasi,
  });

  final http.Client? client;
  final PeranPengguna peranAwal;

  /// Null = tanpa notifikasi (test dan pratinjau).
  final LayananNotifikasi? notifikasi;

  @override
  Widget build(BuildContext context) {
    const alamat = String.fromEnvironment('BIMBINGAN_API_URL');
    const mahasiswa = String.fromEnvironment(
      'BIMBINGAN_MAHASISWA',
      defaultValue: 'Mahasiswa Contoh',
    );
    const nim = String.fromEnvironment('BIMBINGAN_NIM', defaultValue: '0000000000');
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    final uri = Uri.parse(alamat.isEmpty ? 'http://$host:8080' : alamat);

    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => Pengaturan(peran: peranAwal, nama: mahasiswa),
        ),
        ChangeNotifierProvider(
          create: (_) => SlotStore(SlotService(uri, client: client))..muat(),
        ),
        ChangeNotifierProvider(
          create: (context) => BimbinganStore(
            ApiBimbingan(uri, client: client),
            mahasiswa: mahasiswa,
            nim: nim,
            pemeriksa: notifikasi == null
                ? null
                : PemeriksaNotifikasi(notifikasi!, context.read<Pengaturan>()),
          )..muat(),
        ),
      ],
      child: const AplikasiBimbinganKu(),
    );
  }
}
