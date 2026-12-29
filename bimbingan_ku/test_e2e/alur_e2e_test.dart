// E2E alur mahasiswa dan dosen: aplikasi Flutter sungguhan lewat HTTP ke server Node.js sungguhan.
// Jalankan: flutter test test_e2e  (butuh `node` di PATH dan `npm install` di server/; port bebas, database sementara).
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'server_e2e.dart';

Future<List<Map<String, dynamic>>> _bimbinganMahasiswa(WidgetTester tester, String token) async {
  final res = await tester.runAsync(
    () => api('GET', '/api/bimbingan?mahasiswa=Mahasiswa+Contoh', token: token),
  );
  return (res!['data'] as List).cast<Map<String, dynamic>>();
}

/// Dosen membuka slot lewat API, lalu mahasiswa mengajukannya; mengembalikan id bimbingan.
Future<int> _siapkanPengajuan(
  WidgetTester tester, {
  required String jam,
  required String topik,
}) async {
  final tokenDosen = (await tester.runAsync(() => masuk(nipDosen)))!;
  final tokenMhs = (await tester.runAsync(() => masuk(nim)))!;
  final slot = (await tester.runAsync(
    () => api(
      'POST',
      '/api/slot',
      token: tokenDosen,
      isi: {
        'dosen': 'Dosen Contoh A',
        'tanggal': '2099-12-18',
        'jamMulai': '$jam.00',
        'jamSelesai': '${int.parse(jam) + 1}.00',
        'lokasi': 'Ruang E2E $jam',
      },
    ),
  ))!;
  final diajukan = (await tester.runAsync(
    () => api(
      'POST',
      '/api/bimbingan',
      token: tokenMhs,
      isi: {
        'slotId': slot['data']['id'],
        'mahasiswa': 'Mahasiswa Contoh',
        'nim': nim,
        'topik': topik,
        'tautanDokumen': null,
      },
    ),
  ))!;
  expect(diajukan['data'], isNotNull, reason: '$diajukan');
  return diajukan['data']['id'] as int;
}

Future<Map<String, dynamic>> _bimbinganById(WidgetTester tester, int id) async {
  final token = (await tester.runAsync(() => masuk(nim)))!;
  final res = await tester.runAsync(
    () => api('GET', '/api/bimbingan?mahasiswa=Mahasiswa+Contoh', token: token),
  );
  return (res!['data'] as List).cast<Map<String, dynamic>>().firstWhere((b) => b['id'] == id);
}

/// Login sebagai dosen lalu membuka layar Permintaan Bimbingan dari Beranda Dosen.
Future<void> _masukSebagaiDosen(WidgetTester tester) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(412, 915);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);

  final sesi = SesiLogin(alamat);
  await tester.pumpWidget(BimbinganKuApp(alamatApi: alamat, sesi: sesi));
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextFormField).first, nipDosen);
  await tester.enterText(find.byType(TextFormField).last, sandi);
  await tester.tap(find.text('Masuk'));
  await tunggu(tester, find.text('Beranda Dosen'));
  await tunggu(tester, find.text('Lihat semua permintaan'));
  await tester.tap(find.text('Lihat semua permintaan'));
  await tester.pump();
}

Future<void> _akhiri(WidgetTester tester) async {
  await tester.pumpWidget(const SizedBox());
  await tester.pump(const Duration(seconds: 15));
}

void main() {
  setUpAll(mulaiServer);
  tearDownAll(hentikanServer);

  setUp(() {
    // ignore: invalid_use_of_visible_for_testing_member
    SharedPreferences.setMockInitialValues({});
    // ignore: invalid_use_of_visible_for_testing_member
    FlutterSecureStorage.setMockInitialValues({});
  });

  test('E2E token wajib: tanpa token 401, login salah 401, login benar 200', () async {
    expect((await api('GET', '/api/bimbingan'))['error'], isNotNull);
    final salah = await api('POST', '/api/login', isi: {'username': nim, 'password': 'salah'});
    expect(salah['error'], isNotNull);
    expect(await masuk(nim), isNotEmpty);
  });

  testWidgets('E2E mahasiswa: login, ajukan bimbingan, lihat di Beranda, batalkan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    // Dosen membuka slot lewat API (seed berisi slot lampau).
    final tokenDosen = (await tester.runAsync(() => masuk(nipDosen)))!;
    final slot = (await tester.runAsync(
      () => api(
        'POST',
        '/api/slot',
        token: tokenDosen,
        isi: {
          'dosen': 'Dosen Contoh A',
          'tanggal': '2099-12-17',
          'jamMulai': '10.00',
          'jamSelesai': '11.00',
          'lokasi': 'Ruang E2E 01',
        },
      ),
    ))!;
    expect(slot['data'], isNotNull, reason: '$slot');

    final sesi = SesiLogin(alamat);
    await tester.pumpWidget(BimbinganKuApp(alamatApi: alamat, sesi: sesi));
    await tester.pumpAndSettle();

    // Login salah menampilkan galat dari server; layar tetap login.
    await tester.enterText(find.byType(TextFormField).first, nim);
    await tester.enterText(find.byType(TextFormField).last, 'salah');
    await tester.tap(find.text('Masuk'));
    await tunggu(tester, find.text('NIM/NIP atau kata sandi salah'));
    expect(sesi.sudahMasuk, isFalse);

    // Login benar: masuk ke Beranda mahasiswa.
    await tester.enterText(find.byType(TextFormField).last, sandi);
    await tester.tap(find.text('Masuk'));
    await tunggu(tester, find.text('Beranda Mahasiswa'));
    expect(sesi.sudahMasuk, isTrue);

    // Ajukan bimbingan pada slot yang dibuka dosen.
    await tunggu(tester, find.text('Ajukan Bimbingan'));
    await tester.tap(find.text('Ajukan Bimbingan'));
    await tester.pump();
    await tunggu(tester, find.text('Ruang E2E 01'));
    await tester.tap(find.text('Ruang E2E 01'));
    await tester.pump();
    await tester.enterText(find.byType(TextFormField).first, 'Topik E2E');
    final kirim = find.text('Kirim Pengajuan');
    await tester.ensureVisible(kirim);
    await tester.tap(kirim);
    await tunggu(tester, find.text('Pengajuan terkirim'));

    // Server mencatat pengajuan berstatus diajukan atas nama mahasiswa.
    final tokenMhs = (await tester.runAsync(() => masuk(nim)))!;
    final daftar = await _bimbinganMahasiswa(tester, tokenMhs);
    final dibuat = daftar.firstWhere((b) => b['topik'] == 'Topik E2E');
    expect(dibuat['status'], 'diajukan');
    expect(dibuat['nim'], nim);

    // Beranda menampilkan jadwal; buka Detail lalu batalkan.
    await tunggu(tester, find.text('Ruang E2E 01'));
    await tester.tap(find.text('Ruang E2E 01').first);
    await tunggu(tester, find.text('Detail Bimbingan'));
    final batalkan = find.text('Batalkan Pengajuan');
    await tunggu(tester, batalkan);
    await tester.ensureVisible(batalkan);
    await tester.tap(batalkan);
    await tunggu(tester, find.text('Ya, batalkan'));
    await tester.tap(find.text('Ya, batalkan'));
    await tunggu(tester, find.text('Dibatalkan'));

    final akhir = await _bimbinganMahasiswa(tester, tokenMhs);
    expect(akhir.firstWhere((b) => b['topik'] == 'Topik E2E')['status'], 'dibatalkan');

    // Lepaskan pohon widget dan habiskan timer (banner, batas waktu HTTP) sebelum tes berakhir.
    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  });

  testWidgets('E2E dosen: login, setujui permintaan, isi catatan dan selesaikan', (tester) async {
    final id = await _siapkanPengajuan(tester, jam: '10', topik: 'Topik Dosen Setuju');
    await _masukSebagaiDosen(tester);

    await tunggu(tester, find.text('Topik Dosen Setuju'));
    await tester.tap(find.text('Topik Dosen Setuju'));
    await tunggu(tester, find.text('Detail Permintaan'));
    await tester.tap(find.widgetWithText(FilledButton, 'Setuju'));
    await tunggu(tester, find.text('Isi Catatan Bimbingan'));
    expect((await _bimbinganById(tester, id))['status'], 'disetujui');

    await tester.tap(find.widgetWithText(FilledButton, 'Isi Catatan Bimbingan'));
    await tunggu(tester, find.text('Input Catatan Bimbingan'));
    await tester.tap(find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan'));
    await tester.pump();
    expect(find.text('Catatan bimbingan wajib diisi.'), findsOneWidget);

    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Bab 3 sudah baik.');
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Revisi diagram alur');
    final simpan = find.widgetWithText(FilledButton, 'Simpan Catatan & Selesaikan');
    await tester.ensureVisible(simpan);
    await tester.tap(simpan);
    await tunggu(tester, find.text('Catatan disimpan'));

    final akhir = await _bimbinganById(tester, id);
    expect(akhir['status'], 'selesai');
    expect(akhir['catatan'], 'Bab 3 sudah baik.');
    expect((akhir['tindakLanjut'] as List).single['teks'], 'Revisi diagram alur');
    await _akhiri(tester);
  });

  testWidgets('E2E dosen: tolak wajib alasan, lalu status ditolak tercatat di server', (
    tester,
  ) async {
    final id = await _siapkanPengajuan(tester, jam: '13', topik: 'Topik Dosen Tolak');
    await _masukSebagaiDosen(tester);

    await tunggu(tester, find.text('Topik Dosen Tolak'));
    await tester.tap(find.text('Topik Dosen Tolak'));
    await tunggu(tester, find.text('Detail Permintaan'));
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tester.pump();
    expect(find.text('Alasan penolakan wajib diisi.'), findsOneWidget);
    expect((await _bimbinganById(tester, id))['status'], 'diajukan');

    await tester.enterText(
      find.widgetWithText(TextField, 'Alasan penolakan (wajib saat Tolak)'),
      'Lengkapi dokumen dulu.',
    );
    await tester.tap(find.widgetWithText(OutlinedButton, 'Tolak'));
    await tunggu(tester, find.text('Pengajuan ditolak'));

    final akhir = await _bimbinganById(tester, id);
    expect(akhir['status'], 'ditolak');
    expect(akhir['alasanTolak'], 'Lengkapi dokumen dulu.');
    await _akhiri(tester);
  });
}
