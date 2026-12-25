import 'dart:convert';

import 'package:bimbingan_ku/app/penyegar_notifikasi.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/data/services/slot_service.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

Map<String, Object?> _json(int id, String status, {String? oleh}) => {
  'id': id,
  'slotId': id,
  'slot': {'tanggal': '2099-01-05', 'jamMulai': '10.00', 'jamSelesai': '11.00', 'lokasi': 'R1'},
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Bab $id',
  'tautanDokumen': null,
  'status': status,
  'alasanTolak': null,
  'dibatalkanOleh': oleh,
  'catatan': null,
  'tindakLanjut': <Object>[],
  'dibuat': '2026-12-09T09:00:00Z',
  'diubah': '2026-12-09T09:00:00Z',
};

Bimbingan _b(int id, String status, {String? oleh}) =>
    Bimbingan.fromJson(_json(id, status, oleh: oleh));

PengawasNotifikasiBimbingan _pengawas(
  NotifikasiCatat layanan, {
  bool dosen = false,
  String? kunci,
}) => PengawasNotifikasiBimbingan(
  layanan: layanan,
  pengaturan: Pengaturan(),
  untukDosen: dosen,
  kunciSimpan: kunci,
);

void main() {
  testWidgets('SCRUM-37 pemeriksaan berkala akun dosen ikut menyegarkan slot', (tester) async {
    var terisi = false;
    final client = MockClient(
      (request) async => http.Response(
        jsonEncode({
          'data': [
            if (request.url.path == '/api/slot')
              {
                'id': 1,
                'dosen': 'Dr. Rina Amelia',
                'tanggal': '2099-01-05',
                'jamMulai': '10.00',
                'jamSelesai': '11.00',
                'lokasi': 'R1',
                'terisi': terisi,
              },
          ],
        }),
        200,
      ),
    );
    final uri = Uri.parse('http://127.0.0.1:8080');
    final slot = SlotStore(SlotService(uri, client: client));
    await slot.muat();
    await tester.pumpWidget(
      MultiProvider(
        providers: [
          ChangeNotifierProvider.value(value: slot),
          ChangeNotifierProvider(
            create: (_) => BimbinganStore(ApiBimbingan(uri, client: client), akunDosen: true),
          ),
        ],
        child: const PenyegarNotifikasi(child: SizedBox()),
      ),
    );
    expect(slot.daftar.single.terisi, isFalse);
    terisi = true;
    await tester.pump(PenyegarNotifikasi.jeda);
    await tester.pump();
    expect(slot.daftar.single.terisi, isTrue);
    await tester.pumpWidget(const SizedBox());
  });

  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('SCRUM-37 dosen diberi tahu pengajuan baru, bukan keputusannya sendiri', () async {
    final layanan = NotifikasiCatat();
    final pengawas = _pengawas(layanan, dosen: true);
    await pengawas.perbarui([_b(1, 'diajukan')]);
    await pengawas.perbarui([_b(1, 'disetujui'), _b(2, 'diajukan')]);
    expect(layanan.judul, ['Pengajuan bimbingan baru']);
    expect(layanan.daftar.single.isi, contains('Mahasiswa Contoh'));
    expect(layanan.daftar.single.isi, contains('Bab 2'));
  });

  test('SCRUM-37 pembatalan hanya diberitahukan kepada pihak lain', () async {
    for (final (dosen, oleh, jumlah) in [
      (true, 'mahasiswa', 1),
      (true, 'dosen', 0),
      (false, 'dosen', 1),
      (false, 'mahasiswa', 0),
    ]) {
      final layanan = NotifikasiCatat();
      final pengawas = _pengawas(layanan, dosen: dosen);
      await pengawas.perbarui([_b(1, 'disetujui')]);
      await pengawas.perbarui([_b(1, 'dibatalkan', oleh: oleh)]);
      expect(
        layanan.judul.where((j) => j == 'Status bimbingan berubah').length,
        jumlah,
        reason: 'dosen=$dosen oleh=$oleh',
      );
    }
  });

  test('SCRUM-37 perubahan saat aplikasi tertutup tetap diberitahukan setelah dibuka', () async {
    final layanan = NotifikasiCatat();
    await _pengawas(layanan, dosen: true, kunci: 'nip').perbarui([_b(1, 'diajukan')]);
    await _pengawas(
      layanan,
      dosen: true,
      kunci: 'nip',
    ).perbarui([_b(1, 'diajukan'), _b(2, 'diajukan')]);
    expect(layanan.judul, ['Pengajuan bimbingan baru']);
  });

  test('SCRUM-37 penyegaran bertumpuk hanya sekali, dan diam setelah store ditutup', () async {
    var panggilan = 0;
    final diterima = <int>[];
    final client = MockClient((r) async {
      panggilan++;
      return http.Response(
        jsonEncode({
          'data': [_json(1, 'diajukan')],
        }),
        200,
      );
    });
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://server.uji'), client: client),
      mahasiswa: 'Dosen Contoh A',
      nim: '1980',
      akunDosen: true,
      saatDimuat: (b) async => diterima.add(b.length),
    );
    await Future.wait([store.periksaNotifikasi(), store.periksaNotifikasi()]);
    expect((panggilan, diterima.length), (1, 1));

    final muat = store.muatPermintaanDosen();
    store.dispose();
    await muat;
    expect(diterima.length, 1);
  });

  test('SCRUM-37 akun dosen: permintaan masuk ke pengawas tanpa mengganggu status muat', () async {
    var daftar = [_json(1, 'diajukan')];
    final client = MockClient(
      (r) async =>
          http.Response(jsonEncode({'data': r.url.path == '/api/slot' ? <Object>[] : daftar}), 200),
    );
    final diterima = <List<int>>[];
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://server.uji'), client: client),
      mahasiswa: 'Dosen Contoh A',
      nim: '1980',
      dosen: 'Dosen Contoh A',
      akunDosen: true,
      saatDimuat: (b) async => diterima.add([for (final x in b) x.id]),
    );

    await store.muat();
    expect(diterima, isEmpty);
    await store.muatPermintaanDosen();
    daftar = [_json(1, 'diajukan'), _json(2, 'diajukan')];
    final berubah = <bool>[];
    store.addListener(() => berubah.add(store.memuat || store.memuatPermintaanDosen));
    await store.periksaNotifikasi();

    expect(diterima, [
      [1],
      [1, 2],
    ]);
    expect(store.permintaanDosen.length, 2);
    expect(berubah, [false]);
  });
}
