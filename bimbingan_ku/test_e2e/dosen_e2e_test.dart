// E2E alur dosen: aplikasi Flutter sungguhan lewat HTTP ke server Node.js sungguhan.
// Jalankan: flutter test test_e2e  (butuh `node` di PATH dan `npm install` di server/; port bebas, database sementara).
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/sesi_login.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'server_e2e.dart';

Future<Map<String, dynamic>> _buatSlot(String token, String tanggal, String lokasi) => api(
  'POST',
  '/api/slot',
  token: token,
  isi: {
    'dosen': 'Dosen Contoh A',
    'tanggal': tanggal,
    'jamMulai': '10.00',
    'jamSelesai': '11.00',
    'lokasi': lokasi,
  },
);

Future<Map<String, dynamic>> _ajukan(
  String token,
  int slotId,
  String topik, {
  String pemilik = nim,
}) => api(
  'POST',
  '/api/bimbingan',
  token: token,
  isi: {'slotId': slotId, 'mahasiswa': 'Mahasiswa Contoh', 'nim': pemilik, 'topik': topik},
);

Future<Map<String, dynamic>> _status(String token, int id) async {
  final res = await api('GET', '/api/bimbingan', token: token);
  return (res['data'] as List).cast<Map<String, dynamic>>().firstWhere((b) => b['id'] == id);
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

  testWidgets('E2E dosen: login, setujui lalu selesaikan, tolak dengan alasan', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 915);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.view.resetPhysicalSize);

    // Mahasiswa mengajukan dua bimbingan lewat API (alur UI mahasiswa diuji di berkas lain).
    final tokenDosen = (await tester.runAsync(() => masuk(nipDosen)))!;
    final tokenMhs = (await tester.runAsync(() => masuk(nim)))!;
    final tokenMhsDua = (await tester.runAsync(() => masuk(nimDua)))!;
    final slotSetuju = (await tester.runAsync(
      () => _buatSlot(tokenDosen, '2099-12-17', 'Ruang E2E Setuju'),
    ))!;
    final slotTolak = (await tester.runAsync(
      () => _buatSlot(tokenDosen, '2099-12-18', 'Ruang E2E Tolak'),
    ))!;
    final idSetuju =
        ((await tester.runAsync(
              () => _ajukan(tokenMhs, slotSetuju['data']['id'] as int, 'Topik Setuju'),
            ))!['data']['id'])
            as int;
    final idTolak =
        ((await tester.runAsync(
              () => _ajukan(
                tokenMhsDua,
                slotTolak['data']['id'] as int,
                'Topik Tolak',
                pemilik: nimDua,
              ),
            ))!['data']['id'])
            as int;

    final sesi = SesiLogin(alamat);
    await tester.pumpWidget(BimbinganKuApp(alamatApi: alamat, sesi: sesi));
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(TextFormField).first, nipDosen);
    await tester.enterText(find.byType(TextFormField).last, sandi);
    await tester.tap(find.text('Masuk'));
    await tunggu(tester, find.text('Beranda Dosen'));
    expect(sesi.peran.name, 'dosen');

    // Setujui pengajuan pertama dari Detail Permintaan.
    await tunggu(tester, find.text('Lihat semua permintaan'));
    await tester.ensureVisible(find.text('Lihat semua permintaan'));
    await tester.tap(find.text('Lihat semua permintaan'));
    await tunggu(tester, find.text('Permintaan Bimbingan'));
    await tunggu(tester, find.textContaining('Topik Setuju'));
    await tester.tap(find.textContaining('Topik Setuju').last);
    await tunggu(tester, find.text('Detail Permintaan'));
    await tester.tap(find.text('Setuju'));
    await tunggu(tester, find.text('Bimbingan disetujui'));
    expect((await tester.runAsync(() => _status(tokenMhs, idSetuju)))!['status'], 'disetujui');

    // Isi catatan: bimbingan menjadi selesai dengan tindak lanjut tersimpan.
    await tester.tap(find.text('Isi Catatan Bimbingan'));
    await tunggu(tester, find.text('Input Catatan Bimbingan'));
    await tester.enterText(find.byKey(const Key('isian-catatan')), 'Bab 3 perlu revisi');
    await tester.ensureVisible(find.text('+ Tambah tindak lanjut'));
    await tester.tap(find.text('+ Tambah tindak lanjut'));
    await tester.pump();
    await tester.enterText(find.byKey(const Key('tindak-lanjut-0')), 'Perbaiki metodologi');
    await tester.ensureVisible(find.text('Simpan Catatan & Selesaikan'));
    await tester.tap(find.text('Simpan Catatan & Selesaikan'));
    await tunggu(tester, find.text('Bimbingan selesai'));
    final selesai = (await tester.runAsync(() => _status(tokenMhs, idSetuju)))!;
    expect(selesai['status'], 'selesai');
    expect(selesai['catatan'], 'Bab 3 perlu revisi');

    // Tolak tanpa alasan ditahan di layar; dengan alasan tersimpan di server.
    await tester.tap(find.byTooltip('Kembali').last);
    await tester.pumpAndSettle();
    await tunggu(tester, find.textContaining('Topik Tolak'));
    await tester.tap(find.textContaining('Topik Tolak').last);
    await tester.pumpAndSettle();
    await tunggu(tester, find.text('Tolak'));
    await tester.ensureVisible(find.text('Tolak'));
    await tester.tap(find.text('Tolak'));
    await tester.pump();
    expect(find.text('Alasan penolakan wajib diisi.'), findsOneWidget);
    expect((await tester.runAsync(() => _status(tokenMhsDua, idTolak)))!['status'], 'diajukan');
    await tester.enterText(find.byType(TextField).first, 'Jadwal bentrok');
    await tester.tap(find.text('Tolak'));
    await tunggu(tester, find.text('Pengajuan ditolak'));
    final ditolak = (await tester.runAsync(() => _status(tokenMhsDua, idTolak)))!;
    expect(ditolak['status'], 'ditolak');
    expect(ditolak['alasanTolak'], 'Jadwal bentrok');

    await tester.pumpWidget(const SizedBox());
    await tester.pump(const Duration(seconds: 15));
  });

  test('E2E peran: mahasiswa dan dosen lain tidak bisa memutuskan pengajuan dosen A', () async {
    final tokenDosen = await masuk(nipDosen);
    final tokenMhs = await masuk(nim);
    final slot = await _buatSlot(tokenDosen, '2099-12-19', 'Ruang E2E Peran');
    final id =
        (await _ajukan(tokenMhs, slot['data']['id'] as int, 'Topik Peran'))['data']['id'] as int;
    final putus = {'status': 'disetujui', 'dosen': 'Dosen Contoh A'};

    expect((await api('PATCH', '/api/bimbingan/$id', token: tokenMhs, isi: putus))['status'], 403);
    final tokenB = await masuk(nipDosenB);
    expect((await api('PATCH', '/api/bimbingan/$id', token: tokenB, isi: putus))['status'], 403);
    expect((await _status(tokenMhs, id))['status'], 'diajukan');
    expect(
      (await api('PATCH', '/api/bimbingan/$id', token: tokenDosen, isi: putus))['status'],
      200,
    );

    // Logout mencabut token di server.
    expect((await api('POST', '/api/logout', token: tokenDosen))['status'], 204);
    expect((await api('GET', '/api/bimbingan', token: tokenDosen))['status'], 401);
  });
}
