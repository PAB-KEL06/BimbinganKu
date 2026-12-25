import 'dart:convert';

import 'package:bimbingan_ku/data/services/api_bimbingan.dart';
import 'package:bimbingan_ku/state/bimbingan_contoh.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/ui/dosen/cari_mahasiswa.dart';
import 'package:bimbingan_ku/ui/dosen/permintaan_bimbingan.dart';
import 'package:bimbingan_ku/ui/dosen/riwayat_bimbingan_dosen.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

Future<BimbinganStore> _store() async {
  final data = jsonEncode({
    'data': [for (final b in buatBimbinganContoh()) b.toJson()],
  });
  final store = BimbinganStore(
    ApiBimbingan(
      Uri.parse('http://uji:8080'),
      client: MockClient((_) async => http.Response(data, 200)),
    ),
  );
  await store.muatPermintaanDosen();
  return store;
}

Future<void> _pasang(WidgetTester tester, BimbinganStore store, Widget layar) async {
  tester.view.physicalSize = const Size(400, 900);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.reset);
  await tester.pumpWidget(
    ChangeNotifierProvider.value(
      value: store,
      child: MaterialApp(home: layar),
    ),
  );
  await tester.pumpAndSettle();
}

void main() {
  test('SCRUM-xxx pencarian cocok dengan nama, NIM, atau topik tanpa peduli huruf besar', () {
    final b = buatBimbinganContoh().first;
    expect(cocokCariMahasiswa(b, ''), isTrue);
    expect(cocokCariMahasiswa(b, '  ${b.mahasiswa.toUpperCase()} '), isTrue);
    expect(cocokCariMahasiswa(b, b.nim), isTrue);
    expect(cocokCariMahasiswa(b, b.topik.toLowerCase()), isTrue);
    expect(cocokCariMahasiswa(b, 'zzz-tidak-ada'), isFalse);
  });

  testWidgets('SCRUM-xxx riwayat dosen bisa dicari, hasil kosong disebut, lalu dihapus', (
    tester,
  ) async {
    final store = await _store();
    await _pasang(tester, store, const LayarRiwayatBimbinganDosen());

    expect(find.widgetWithText(TextField, 'Cari mahasiswa'), findsOneWidget);
    await tester.enterText(find.byType(TextField), 'zzz-tidak-ada');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada hasil untuk "zzz-tidak-ada".'), findsOneWidget);

    await tester.tap(find.byTooltip('Hapus pencarian'));
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada hasil untuk "zzz-tidak-ada".'), findsNothing);
  });

  testWidgets('SCRUM-xxx permintaan dosen hanya menampilkan mahasiswa yang dicari', (tester) async {
    final store = await _store();
    await _pasang(tester, store, LayarPermintaanBimbingan(onKelolaSlot: () {}));

    await tester.enterText(find.byType(TextField), 'zzz-tidak-ada');
    await tester.pumpAndSettle();
    expect(find.text('Tidak ada hasil untuk "zzz-tidak-ada".'), findsOneWidget);
    expect(find.text('Permintaan terbaru'), findsNothing);
  });
}
