import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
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
  final layanan = NotifikasiLokal();
  await layanan.siapkan();
  const mahasiswa = String.fromEnvironment(
    'BIMBINGAN_MAHASISWA',
    defaultValue: 'Mahasiswa Contoh',
  );
  final pengaturan = await Pengaturan.muat(namaDefault: mahasiswa);
  runApp(BimbinganKuApp(layananNotifikasi: layanan, pengaturanAwal: pengaturan));
}

class BimbinganKuApp extends StatelessWidget {
  const BimbinganKuApp({
    super.key,
    this.client,
    this.peranAwal = PeranPengguna.mahasiswa,
    this.notifikasi,
    this.layananNotifikasi,
    this.pengaturanAwal,
  });

  final http.Client? client;
  final PeranPengguna peranAwal;

  /// Null = tanpa notifikasi (test dan pratinjau).
  final LayananNotifikasi? notifikasi;
  /// Jika null, pemuatan data tidak mengirim notifikasi (dipakai pengujian widget).
  final LayananNotifikasi? layananNotifikasi;

  /// Opsional untuk pengujian atau inisialisasi dari `SharedPreferences`.
  final Pengaturan? pengaturanAwal;

  @override
  Widget build(BuildContext context) {
    const alamat = String.fromEnvironment('BIMBINGAN_API_URL');
    const mahasiswa = String.fromEnvironment(
      'BIMBINGAN_MAHASISWA',
      defaultValue: 'Mahasiswa Contoh',
    );
    const nim = String.fromEnvironment('BIMBINGAN_NIM', defaultValue: '0000000000');
    const dosen = String.fromEnvironment('BIMBINGAN_DOSEN', defaultValue: 'Dr. Rina Amelia');
    final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? '10.0.2.2'
        : '127.0.0.1';
    final uri = Uri.parse(alamat.isEmpty ? 'http://$host:8080' : alamat);

    final layanan = layananNotifikasi;
    final pengaturan = pengaturanAwal ?? Pengaturan(peran: peranAwal, nama: mahasiswa);
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: pengaturan),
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
            dosen: dosen,
          )..muat(),
          create: (_) {
            final penjaga = layanan == null
                ? null
                : PengawasNotifikasiBimbingan(layanan: layanan, pengaturan: pengaturan);
            return BimbinganStore(
              ApiBimbingan(uri, client: client),
              mahasiswa: mahasiswa,
              nim: nim,
              saatDimuat: penjaga?.perbarui,
            )..muat();
          },
        ),
      ],
      child: const AplikasiBimbinganKu(),
    );
  }
}
