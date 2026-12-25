import 'dart:async';
import 'dart:convert';

import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:bimbingan_ku/ui/dosen/kartu_slot_dosen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

const _dosen = 'Dr. Rina Amelia';
const _jadwal = {
  'tanggal': '2099-01-05',
  'jamMulai': '10.00',
  'jamSelesai': '11.00',
  'lokasi': 'Ruang A',
};

Map<String, Object?> _bimbingan(String status) => {
  'id': 1,
  'slotId': 1,
  'slot': _jadwal,
  'mahasiswa': 'Mahasiswa Contoh',
  'nim': '0000000000',
  'topik': 'Bab 1',
  'tautanDokumen': null,
  'status': status,
  'alasanTolak': status == 'ditolak' ? 'Lengkapi dulu' : null,
  'alasanBatal': status == 'dibatalkan' ? 'Sakit' : null,
  'dibatalkanOleh': status == 'dibatalkan' ? 'mahasiswa' : null,
  'catatan': null,
  'tindakLanjut': <Object>[],
  'dibuat': '2026-12-09T09:00:00Z',
  'diubah': '2026-12-09T09:00:00Z',
};

/// Server tiruan berisi paling banyak satu bimbingan pada satu slot.
class _Server {
  _Server([this.status]);

  String? status;

  /// Bila diisi, GET bimbingan membaca data dulu lalu menahan responsnya.
  Completer<void>? tahan;
  Completer<void>? tahanSlot;
  Completer<void>? tahanSimpan;
  bool gagalMuat = false;

  bool get terisi => status == 'diajukan' || status == 'disetujui';

  MockClient get klien => MockClient((r) async {
    if (r.url.path == '/api/slot') {
      await tahanSlot?.future;
      return _ok([
        {'id': 1, 'dosen': _dosen, ..._jadwal, 'terisi': terisi},
      ]);
    }
    if (r.method == 'GET') {
      if (gagalMuat) return http.Response(jsonEncode({'error': 'Kesalahan server'}), 500);
      final isi = [if (status case final s?) _bimbingan(s)];
      await tahan?.future;
      return _ok(isi);
    }
    await tahanSimpan?.future;
    status = r.method == 'POST'
        ? 'diajukan'
        : (jsonDecode(r.body) as Map<String, dynamic>)['status'] as String;
    return _ok(_bimbingan(status!));
  });

  static http.Response _ok(Object data) => http.Response(jsonEncode({'data': data}), 200);
}

BimbinganStore _store(_Server server, {NotifikasiCatat? layanan, bool akunDosen = false}) =>
    BimbinganStore(
      ApiBimbingan(Uri.parse('http://server.uji'), client: server.klien),
      mahasiswa: 'Mahasiswa Contoh',
      nim: '0000000000',
      dosen: _dosen,
      akunDosen: akunDosen,
      saatDimuat: layanan == null
          ? null
          : PengawasNotifikasiBimbingan(layanan: layanan, untukDosen: akunDosen).perbarui,
    );

Future<void> _bukaSebagaiDosen(WidgetTester tester, _Server server) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(390, 1400);
  addTearDown(tester.view.resetDevicePixelRatio);
  addTearDown(tester.view.resetPhysicalSize);
  await tester.pumpWidget(BimbinganKuApp(client: server.klien, peranAwal: PeranPengguna.dosen));
  await tester.pumpAndSettle();
}

void main() {
  test('SCRUM-37 persetujuan sebelum penyegaran berikutnya tetap diberitahukan', () async {
    final server = _Server();
    final layanan = NotifikasiCatat();
    final store = _store(server, layanan: layanan);
    await store.muat();
    await store.ajukan(slotId: 1, topik: 'Bab 1');
    server.status = 'disetujui';
    await store.periksaNotifikasi();
    expect(layanan.judul, ['Status bimbingan berubah']);
  });

  test('SCRUM-37 pengingat dihapus begitu mahasiswa membatalkan', () async {
    final layanan = NotifikasiCatat();
    final store = _store(_Server('disetujui'), layanan: layanan);
    await store.muat();
    expect(layanan.terjadwal, hasLength(1));
    expect(await store.batalkan(1, alasan: 'Sakit'), isTrue);
    await pumpEventQueue();
    expect(layanan.terjadwal, isEmpty);
    expect(layanan.judul, isEmpty);
  });

  testWidgets('SCRUM-37 menyalakan sakelar H-1 langsung menjadwalkan, walau offline', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(412, 2000);
    addTearDown(tester.view.reset);
    SharedPreferences.setMockInitialValues({});
    final layanan = NotifikasiCatat();
    final server = _Server('disetujui');
    await tester.pumpWidget(
      BimbinganKuApp(
        client: server.klien,
        layananNotifikasi: layanan,
        pengaturanAwal: Pengaturan(pengingatH1: false),
      ),
    );
    await tester.pumpAndSettle();
    expect(layanan.terjadwal, isEmpty);

    server.gagalMuat = true;
    await tester.tap(find.text('Profil'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Pengingat Bimbingan H-1'));
    await tester.pumpAndSettle();
    expect(layanan.terjadwal, hasLength(1));
  });

  test(
    'SCRUM-37 dosen yang menyetujui dijadwalkan pengingat tanpa kabar ke diri sendiri',
    () async {
      final layanan = NotifikasiCatat();
      final store = _store(_Server('diajukan'), layanan: layanan, akunDosen: true);
      await store.muatPermintaanDosen();
      expect(await store.ubahStatus(id: 1, status: StatusBimbingan.disetujui), isTrue);
      await pumpEventQueue();
      expect(layanan.terjadwal, hasLength(1));
      expect(layanan.judul, isEmpty);
    },
  );

  test('SCRUM-37 simpan sebelum daftar pernah termuat tidak menjadi acuan notifikasi', () async {
    final server = _Server()..gagalMuat = true;
    final diterima = <int>[];
    final store = BimbinganStore(
      ApiBimbingan(Uri.parse('http://server.uji'), client: server.klien),
      mahasiswa: 'Mahasiswa Contoh',
      nim: '0000000000',
      saatDimuat: (daftar) async => diterima.add(daftar.length),
    );
    await store.muat();
    await store.ajukan(slotId: 1, topik: 'Bab 1');
    await pumpEventQueue();
    expect(diterima, isEmpty);
  });

  test('SCRUM-32 daftar yang dimuat sebelum keputusan tidak menimpa keputusan dosen', () async {
    final server = _Server('diajukan');
    final store = _store(server, akunDosen: true);
    await store.muatPermintaanDosen();
    final tahan = server.tahan = Completer<void>();
    final muat = store.muatPermintaanDosen();
    expect(await store.ubahStatus(id: 1, status: StatusBimbingan.disetujui), isTrue);
    tahan.complete();
    await muat;
    expect(store.permintaanDosen.single.status, StatusBimbingan.disetujui);
    expect(store.memuatPermintaanDosen, isFalse);
  });

  testWidgets('SCRUM-30 Slot Saya memuat ulang status slot saat dibuka', (tester) async {
    final server = _Server('diajukan');
    await _bukaSebagaiDosen(tester, server);
    server.status = 'dibatalkan';
    await tester.tap(find.text('Slot Saya').last);
    await tester.pumpAndSettle();
    expect(find.descendant(of: find.byType(BarisSlot), matching: find.text('Tersedia')), findsOne);
  });

  testWidgets('SCRUM-30 Ubah dan Hapus nonaktif selama slot dimuat', (tester) async {
    final server = _Server();
    await _bukaSebagaiDosen(tester, server);
    final tahan = server.tahanSlot = Completer<void>();
    await tester.tap(find.text('Slot Saya').last);
    await tester.pump();
    await tester.pump();
    TextButton hapus() => tester.widget(find.widgetWithText(TextButton, 'Hapus'));
    expect(hapus().onPressed, isNull);
    tahan.complete();
    await tester.pumpAndSettle();
    expect(hapus().onPressed, isNotNull);
  });

  testWidgets('SCRUM-32 layar detail tidak bisa ditinggalkan selama keputusan disimpan', (
    tester,
  ) async {
    final server = _Server('diajukan');
    await _bukaSebagaiDosen(tester, server);
    await tester.tap(find.textContaining('Bab 1'));
    await tester.pumpAndSettle();
    final tahan = server.tahanSimpan = Completer<void>();
    await tester.tap(find.text('Setuju'));
    await tester.pump();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Detail Permintaan'), findsOne);
    tahan.complete();
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.text('Detail Permintaan'), findsNothing);
  });

  testWidgets('SCRUM-32 slot tersedia di Beranda bertambah setelah dosen menolak', (tester) async {
    await _bukaSebagaiDosen(tester, _Server('diajukan'));
    expect(find.bySemanticsLabel('Slot tersedia, 0'), findsOne);
    await tester.tap(find.textContaining('Bab 1'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Lengkapi dulu');
    await tester.tap(find.text('Tolak'));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    expect(find.bySemanticsLabel('Slot tersedia, 1'), findsOne);
  });
}
