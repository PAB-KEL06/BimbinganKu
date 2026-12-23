import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/state/aturan_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/detail_permintaan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

// Data contoh: bimbingan 104 berstatus disetujui, jadwal 12 Des 2026 pukul 13.00 WIB (06.00 UTC).
final _sebelumMulai = DateTime.utc(2026, 12, 11);
final _sesudahMulai = DateTime.utc(2026, 12, 12, 8);

Future<BimbinganStore> _store(DateTime sekarang) async {
  final store = BimbinganStore.contoh(sekarang: () => sekarang);
  await store.muatPermintaanDosen();
  return store;
}

Widget _layar(BimbinganStore store) => ChangeNotifierProvider.value(
  value: store,
  child: const MaterialApp(home: LayarDetailPermintaan(id: 104)),
);

void main() {
  test('SCRUM-xxx status tidakHadir cocok dengan nama di server dan berlabel Tidak hadir', () {
    expect(StatusBimbingan.fromJson('tidakHadir'), StatusBimbingan.tidakHadir);
    expect(StatusBimbingan.tidakHadir.toJson(), 'tidakHadir');
    expect(StatusBimbingan.tidakHadir.label, 'Tidak hadir');
    expect(StatusBimbingan.selesai.label, 'Selesai');
  });

  test('SCRUM-xxx aturan: hanya disetujui bisa menjadi tidakHadir dan slot tetap terpakai', () {
    expect(validasiTransisi(StatusBimbingan.disetujui, StatusBimbingan.tidakHadir), isNull);
    for (final asal in [
      StatusBimbingan.diajukan,
      StatusBimbingan.ditolak,
      StatusBimbingan.selesai,
      StatusBimbingan.dibatalkan,
      StatusBimbingan.tidakHadir,
    ]) {
      expect(validasiTransisi(asal, StatusBimbingan.tidakHadir), isNotNull, reason: asal.name);
    }
    expect(menempatiSlot(StatusBimbingan.tidakHadir), isTrue);
  });

  test(
    'SCRUM-xxx mode contoh: tidak hadir ditolak sebelum jam mulai, diterima sesudahnya',
    () async {
      var sekarang = _sebelumMulai;
      final store = BimbinganStore.contoh(sekarang: () => sekarang);
      await store.muat();
      await store.muatPermintaanDosen();
      final slotId = store.permintaanDosen.firstWhere((b) => b.id == 104).slotId;

      final awal = await store.ubahStatus(
        id: 104,
        status: StatusBimbingan.tidakHadir,
        olehDosen: true,
      );
      expect(awal, isFalse);
      expect(store.error, contains('belum dimulai'));

      sekarang = _sesudahMulai;
      final akhir = await store.ubahStatus(
        id: 104,
        status: StatusBimbingan.tidakHadir,
        olehDosen: true,
      );
      expect(akhir, isTrue);
      expect(
        store.permintaanDosen.firstWhere((b) => b.id == 104).status,
        StatusBimbingan.tidakHadir,
      );
      expect(store.slot.firstWhere((s) => s.id == slotId).terisi, isTrue);
    },
  );

  testWidgets('SCRUM-xxx tombol Tandai tidak hadir hanya muncul sesudah jam mulai', (tester) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);

    await tester.pumpWidget(_layar(await _store(_sebelumMulai)));
    await tester.pumpAndSettle();
    expect(find.text('Tandai tidak hadir'), findsNothing);

    await tester.pumpWidget(_layar(await _store(_sesudahMulai)));
    await tester.pumpAndSettle();
    expect(find.widgetWithText(OutlinedButton, 'Tandai tidak hadir'), findsOneWidget);
  });

  testWidgets('SCRUM-xxx menandai tidak hadir meminta konfirmasi lalu mengubah status', (
    tester,
  ) async {
    tester.view.physicalSize = const Size(400, 1200);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.reset);
    final store = await _store(_sesudahMulai);
    await tester.pumpWidget(_layar(store));
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(OutlinedButton, 'Tandai tidak hadir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Kembali'));
    await tester.pumpAndSettle();
    expect(store.permintaanDosen.firstWhere((b) => b.id == 104).status, StatusBimbingan.disetujui);

    await tester.tap(find.widgetWithText(OutlinedButton, 'Tandai tidak hadir'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Ya, tidak hadir'));
    await tester.pumpAndSettle();
    expect(store.permintaanDosen.firstWhere((b) => b.id == 104).status, StatusBimbingan.tidakHadir);
    expect(find.text('Mahasiswa tidak hadir'), findsOneWidget);
  });
}
