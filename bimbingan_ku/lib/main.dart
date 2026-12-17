import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pemeriksa_notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:bimbingan_ku/ui/login/halaman_login.dart';
import 'package:flutter/foundation.dart';
import 'package:http/http.dart' as http;
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  final notifikasi = NotifikasiLokal();
  await notifikasi.siapkan();
  final sesi = SesiLogin(_alamatApi());
  await sesi.muat();
  runApp(BimbinganKuApp(notifikasi: notifikasi, sesi: sesi));
}

Uri _alamatApi() {
  const alamat = String.fromEnvironment('BIMBINGAN_API_URL');
  final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  return Uri.parse(alamat.isEmpty ? 'http://$host:8080' : alamat);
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
    this.sesi,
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

  /// Null = tanpa login (test dan pengembangan): identitas dari BIMBINGAN_MAHASISWA/BIMBINGAN_NIM.
  final SesiLogin? sesi;

  @override
  Widget build(BuildContext context) {
    final sesi = this.sesi;
    if (sesi == null) {
      return InheritedProvider<SesiLogin?>.value(
        value: null,
        child: _isi(
          mahasiswa: const String.fromEnvironment(
            'BIMBINGAN_MAHASISWA',
            defaultValue: 'Mahasiswa Contoh',
          ),
          nim: const String.fromEnvironment('BIMBINGAN_NIM', defaultValue: '0000000000'),
          peran: peranAwal,
        ),
      );
    }
    return InheritedProvider<SesiLogin?>.value(
      value: sesi,
      child: ListenableBuilder(
        listenable: sesi,
        builder: (_, _) => sesi.sudahMasuk
            ? KeyedSubtree(
                key: ValueKey(sesi.token),
                child: _isi(
                  mahasiswa: sesi.nama,
                  nim: sesi.username,
                  peran: sesi.peran,
                  token: () => sesi.token,
                  tidakSah: sesi.keluar,
                ),
              )
            : ChangeNotifierProvider.value(
                value: sesi,
                child: const AplikasiBimbinganKu(home: HalamanLogin()),
              ),
      ),
    );
  }

  Widget _isi({
    required String mahasiswa,
    required String nim,
    required PeranPengguna peran,
    String? Function()? token,
    void Function()? tidakSah,
  }) {
    final uri = _alamatApi();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(
          create: (_) => Pengaturan(peran: peran, nama: mahasiswa),
        ),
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
          create: (_) =>
              SlotStore(SlotService(uri, client: client, token: token, tidakSah: tidakSah))..muat(),
        ),
        ChangeNotifierProvider(
          create: (context) => BimbinganStore(
            ApiBimbingan(uri, client: client, token: token, tidakSah: tidakSah),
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
