import 'package:bimbingan_ku/app/aplikasi.dart';
import 'package:bimbingan_ku/app/penyegar_notifikasi.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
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
  final layanan = NotifikasiLokal();
  await layanan.siapkan();
  const mahasiswa = String.fromEnvironment('BIMBINGAN_MAHASISWA', defaultValue: 'Mahasiswa Contoh');
  final pengaturan = await Pengaturan.muat(namaDefault: mahasiswa);
  final sesi = SesiLogin(_alamatApi());
  await sesi.muat();
  // Tanpa sesi atau dengan sakelar mati tidak boleh ada pengingat yang tertinggal.
  void hapusPengingatBilaKeluar() {
    if (sesi.sudahMasuk && pengaturan.pengingatH1) return;
    layanan
        .aturTerjadwal(const [])
        .catchError((Object e) => debugPrint('Pengingat gagal dihapus: $e'));
  }

  sesi.addListener(hapusPengingatBilaKeluar);
  pengaturan.addListener(hapusPengingatBilaKeluar);
  hapusPengingatBilaKeluar();
  runApp(BimbinganKuApp(layananNotifikasi: layanan, pengaturanAwal: pengaturan, sesi: sesi));
}

Uri _alamatApi() {
  const alamat = String.fromEnvironment('BIMBINGAN_API_URL');
  final host = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
      ? '10.0.2.2'
      : '127.0.0.1';
  return amankanAlamat(Uri.parse(alamat.isEmpty ? 'http://$host:8080' : alamat));
}

/// Build rilis tidak boleh mengirim kata sandi dan token lewat HTTP biasa.
// dart:io mengabaikan `usesCleartextTraffic`, jadi manifest saja tidak cukup.
@visibleForTesting
Uri amankanAlamat(Uri alamat, {bool rilis = kReleaseMode}) =>
    rilis ? alamat.replace(scheme: 'https') : alamat;

class BimbinganKuApp extends StatelessWidget {
  const BimbinganKuApp({
    super.key,
    this.client,
    this.peranAwal = PeranPengguna.mahasiswa,
    this.layananNotifikasi,
    this.pengaturanAwal,
    this.sesi,
    this.alamatApi,
  });

  final http.Client? client;
  final PeranPengguna peranAwal;

  /// Jika null, pemuatan data tidak mengirim notifikasi (dipakai pengujian widget).
  final LayananNotifikasi? layananNotifikasi;

  /// Opsional untuk pengujian atau inisialisasi dari `SharedPreferences`.
  final Pengaturan? pengaturanAwal;

  /// Null = tanpa login (test dan pengembangan): identitas dari BIMBINGAN_MAHASISWA/BIMBINGAN_NIM.
  final SesiLogin? sesi;

  /// Mengganti alamat server (uji E2E); null memakai BIMBINGAN_API_URL atau alamat bawaan.
  final Uri? alamatApi;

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
                  tidakSah: sesi.keluarKarenaHabis,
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
    final uri = alamatApi ?? _alamatApi();
    final layanan = layananNotifikasi;
    final pengaturan = pengaturanAwal ?? Pengaturan(peran: peran, nama: mahasiswa);
    if (pengaturanAwal != null && token != null) {
      pengaturan.ubahNama(mahasiswa);
      pengaturan.ubahPeran(peran);
    }
    final akunDosen = token != null && peran == PeranPengguna.dosen;
    final tokenAwal = token?.call();
    return MultiProvider(
      providers: [
        ChangeNotifierProvider.value(value: pengaturan),
        ChangeNotifierProvider(
          create: (_) =>
              SlotStore(SlotService(uri, client: client, token: token, tidakSah: tidakSah))..muat(),
        ),
        ChangeNotifierProvider(
          create: (_) {
            final penjaga = layanan == null
                ? null
                : PengawasNotifikasiBimbingan(
                    layanan: layanan,
                    pengaturan: pengaturan,
                    // Pemuatan yang selesai setelah keluar tidak boleh menjadwalkan lagi.
                    pengingatAktif: () => pengaturan.pengingatH1 && token?.call() == tokenAwal,
                    kunciSimpan: nim,
                    untukDosen: akunDosen,
                  );
            return BimbinganStore(
              ApiBimbingan(uri, client: client, token: token, tidakSah: tidakSah),
              mahasiswa: mahasiswa,
              nim: nim,
              dosen: akunDosen ? mahasiswa : null,
              akunDosen: akunDosen,
              saatDimuat: penjaga?.perbarui,
            )..muat();
          },
        ),
      ],
      child: layanan == null
          ? const AplikasiBimbinganKu()
          : const PenyegarNotifikasi(child: AplikasiBimbinganKu()),
    );
  }
}
