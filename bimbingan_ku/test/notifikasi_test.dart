import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/state/pemeriksa_notifikasi.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:flutter_test/flutter_test.dart';

Bimbingan buat(
  int id,
  StatusBimbingan status, {
  String tanggal = '2026-12-30',
  Kesiapan? kesiapan,
}) => Bimbingan(
  id: id,
  slotId: id,
  slot: JadwalBimbingan(
    tanggal: tanggal,
    jamMulai: '09.00',
    jamSelesai: '10.00',
    lokasi: 'Ruang 301',
  ),
  mahasiswa: 'Aulia',
  nim: '1',
  topik: 'Bab 3',
  tautanDokumen: null,
  status: status,
  alasanTolak: status == StatusBimbingan.ditolak ? 'Jadwal bentrok' : null,
  catatan: null,
  tindakLanjut: const [],
  dibuat: '2026-12-01T00:00:00Z',
  diubah: '2026-12-01T00:00:00Z',
  kesiapan: kesiapan,
);

void main() {
  final sekarang = DateTime(2026, 12, 17, 8);
  late NotifikasiCatat catat;
  late Pengaturan pengaturan;
  late PemeriksaNotifikasi pemeriksa;

  setUp(() {
    catat = NotifikasiCatat();
    pengaturan = Pengaturan();
    pemeriksa = PemeriksaNotifikasi(catat, pengaturan, sekarang: () => sekarang);
  });

  test('pemuatan pertama hanya mencatat, perubahan status berikutnya memberi notifikasi', () {
    pemeriksa.periksa([buat(1, StatusBimbingan.diajukan)]);
    expect(catat.judul, isEmpty);

    pemeriksa.periksa([buat(1, StatusBimbingan.disetujui)]);
    expect(catat.judul, ['Bimbingan disetujui']);

    pemeriksa.periksa([buat(1, StatusBimbingan.disetujui)]);
    expect(catat.judul, hasLength(1));
  });

  test('ditolak menyertakan alasan', () {
    pemeriksa.periksa([buat(1, StatusBimbingan.diajukan)]);
    pemeriksa.periksa([buat(1, StatusBimbingan.ditolak)]);
    expect(catat.isi.single, contains('Jadwal bentrok'));
  });

  test('sakelar status mati: data tetap dicatat, tidak ada notifikasi', () {
    pengaturan.aturNotifikasiStatus(false);
    pemeriksa.periksa([buat(1, StatusBimbingan.diajukan)]);
    pemeriksa.periksa([buat(1, StatusBimbingan.disetujui)]);
    expect(catat.judul, isEmpty);

    pengaturan.aturNotifikasiStatus(true);
    pemeriksa.periksa([buat(1, StatusBimbingan.disetujui)]);
    expect(catat.judul, isEmpty);
  });

  test(
    'pengingat H-1 hanya untuk bimbingan disetujui besok, sekali saja, dengan sisa tindak lanjut',
    () {
      final besok = buat(
        1,
        StatusBimbingan.disetujui,
        tanggal: '2026-12-18',
        kesiapan: const Kesiapan(selesai: 1, total: 2, dariBimbinganId: 9),
      );
      final lusa = buat(2, StatusBimbingan.disetujui, tanggal: '2026-12-19');
      final diajukan = buat(3, StatusBimbingan.diajukan, tanggal: '2026-12-18');

      pemeriksa.periksa([besok, lusa, diajukan]);
      pemeriksa.periksa([besok, lusa, diajukan]);

      expect(catat.judul, ['Bimbingan besok']);
      expect(catat.isi.single, contains('1 tindak lanjut belum selesai'));
    },
  );

  test('sakelar pengingat mati: tidak ada pengingat', () {
    pengaturan.aturPengingatH1(false);
    pemeriksa.periksa([buat(1, StatusBimbingan.disetujui, tanggal: '2026-12-18')]);
    expect(catat.judul, isEmpty);
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/notifikasi.dart';
import 'package:bimbingan_ku/data/services/pengawas_notifikasi.dart';
import 'package:bimbingan_ku/main.dart';
import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/pengaturan.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:provider/provider.dart';

Bimbingan _buatBimbingan({
  required int id,
  StatusBimbingan status = StatusBimbingan.diajukan,
  String topik = 'Bimbingan Bab 1',
  String tanggal = '2026-05-10',
  String jamMulai = '09.00',
  String jamSelesai = '09.30',
  String lokasi = 'Ruang Dosen 1',
  List<TindakLanjut> tindakLanjut = const [],
  Kesiapan? kesiapan,
}) {
  return Bimbingan(
    id: id,
    slotId: id,
    slot: JadwalBimbingan(
      tanggal: tanggal,
      jamMulai: jamMulai,
      jamSelesai: jamSelesai,
      lokasi: lokasi,
    ),
    mahasiswa: 'Aulia Rahman',
    nim: '4522210001',
    topik: topik,
    tautanDokumen: null,
    status: status,
    alasanTolak: null,
    catatan: null,
    tindakLanjut: tindakLanjut,
    dibuat: '2026-05-01T08:00:00Z',
    diubah: '2026-05-01T08:00:00Z',
    kesiapan: kesiapan,
  );
}

void main() {
  group('NotifikasiCatat', () {
    test('mencatat judul dan isi saat tampilkan dipanggil', () async {
      final waktu = DateTime(2026, 5, 9, 10, 0);
      final layanan = NotifikasiCatat(sekarang: () => waktu);

      expect(layanan.sudahDisiapkan, isFalse);
      await layanan.siapkan();
      expect(layanan.sudahDisiapkan, isTrue);

      await layanan.tampilkan(judul: 'Judul Uji', isi: 'Isi Uji');

      expect(layanan.jumlah, 1);
      expect(layanan.judul, ['Judul Uji']);
      expect(layanan.daftar.single.isi, 'Isi Uji');
      expect(layanan.daftar.single.waktu, waktu);

      layanan.bersihkan();
      expect(layanan.jumlah, 0);
    });
  });

  group('NotifikasiLokal', () {
    test('siapkan tidak meminta izin; izin diminta malas sekali saat tampilkan', () async {
      var jumlahSiapkan = 0;
      var jumlahIzin = 0;
      final terkirim = <(int, String, String)>[];

      final layanan = NotifikasiLokal(
        siapkanPlugin: () async {
          jumlahSiapkan++;
        },
        mintaIzin: () async {
          jumlahIzin++;
        },
        kirim: (id, judul, isi) async {
          terkirim.add((id, judul, isi));
        },
      );

      await layanan.siapkan();
      expect(jumlahSiapkan, 1);
      expect(jumlahIzin, 0);

      await layanan.tampilkan(judul: 'Pertama', isi: 'Isi 1');
      expect(jumlahSiapkan, 1);
      expect(jumlahIzin, 1);
      expect(terkirim, [(1, 'Pertama', 'Isi 1')]);

      await layanan.tampilkan(judul: 'Kedua', isi: 'Isi 2');
      expect(jumlahIzin, 1);
      expect(terkirim.length, 2);
      expect(terkirim.last, (2, 'Kedua', 'Isi 2'));
    });
  });

  group('PengawasNotifikasiBimbingan', () {
    test('pemuatan pertama hanya mencatat data tanpa mengirim notifikasi', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan();
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 9, 8, 0),
      );

      await pengawas.perbarui([
        _buatBimbingan(id: 1, status: StatusBimbingan.diajukan),
        _buatBimbingan(id: 2, status: StatusBimbingan.disetujui, tanggal: '2026-05-10'),
      ]);

      expect(pengawas.pernahMuat, isTrue);
      expect(pengawas.statusTerakhir, {
        1: StatusBimbingan.diajukan,
        2: StatusBimbingan.disetujui,
      });
      expect(layanan.jumlah, 0);
    });

    test('mengirim notifikasi ketika status bimbingan berubah pada pemuatan ulang', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan();
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 1, 8, 0),
      );

      await pengawas.perbarui([
        _buatBimbingan(id: 1, status: StatusBimbingan.diajukan, topik: 'Bab 1'),
      ]);
      expect(layanan.jumlah, 0);

      await pengawas.perbarui([
        _buatBimbingan(id: 1, status: StatusBimbingan.disetujui, topik: 'Bab 1'),
      ]);

      expect(layanan.jumlah, 1);
      expect(layanan.judul, ['Status bimbingan berubah']);
      expect(layanan.daftar.single.isi, contains('Bab 1'));
      expect(layanan.daftar.single.isi, contains('Disetujui'));
      expect(pengawas.statusTerakhir[1], StatusBimbingan.disetujui);
    });

    test('sakelar notifikasi mati tetap mencatat status tetapi tidak mengirim notifikasi', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan()..aturNotifikasiStatus(false);
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 1, 8, 0),
      );

      await pengawas.perbarui([
        _buatBimbingan(id: 1, status: StatusBimbingan.diajukan),
      ]);
      await pengawas.perbarui([
        _buatBimbingan(id: 1, status: StatusBimbingan.ditolak),
      ]);

      expect(layanan.jumlah, 0);
      expect(pengawas.statusTerakhir[1], StatusBimbingan.ditolak);
    });

    test('pengingat H-1 mencakup jadwal, lokasi, dan ringkasan tindak lanjut belum selesai', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan();
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 9, 9, 0),
      );

      final bimbinganLalu = _buatBimbingan(
        id: 10,
        status: StatusBimbingan.selesai,
        tanggal: '2026-05-02',
        tindakLanjut: const [
          TindakLanjut(teks: 'Perbaiki abstrak', selesai: true),
          TindakLanjut(teks: 'Lengkapi BAB II', selesai: false),
        ],
      );
      final bimbinganBesok = _buatBimbingan(
        id: 11,
        status: StatusBimbingan.disetujui,
        topik: 'Review BAB II',
        tanggal: '2026-05-10',
        jamMulai: '10.00',
        jamSelesai: '10.30',
        lokasi: 'Ruang Rapat A',
        tindakLanjut: const [
          TindakLanjut(teks: 'Bawa draf cetak', selesai: false),
        ],
        kesiapan: const Kesiapan(selesai: 1, total: 2, dariBimbinganId: 10),
      );

      // Pemuatan pertama hanya mencatat
      await pengawas.perbarui([bimbinganLalu, bimbinganBesok]);
      expect(layanan.jumlah, 0);

      // Pemuatan kedua mengirim pengingat H-1 sekali
      await pengawas.perbarui([bimbinganLalu, bimbinganBesok]);
      expect(layanan.jumlah, 1);
      expect(layanan.judul, ['Pengingat bimbingan besok']);
      final isi = layanan.daftar.single.isi;
      expect(isi, contains('Review BAB II'));
      expect(isi, contains('10 Mei 2026'));
      expect(isi, contains('10.00–10.30 WIB'));
      expect(isi, contains('Ruang Rapat A'));
      expect(isi, contains('Bawa draf cetak'));
      expect(isi, contains('Lengkapi BAB II'));
      expect(isi, contains('1/2'));

      // Pemuatan ketiga tidak mengirim ulang pengingat untuk bimbingan & tanggal yang sama
      await pengawas.perbarui([bimbinganLalu, bimbinganBesok]);
      expect(layanan.jumlah, 1);
    });

    test('sakelar pengingat H-1 mati tidak mengirim notifikasi pengingat', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan()..aturPengingatH1(false);
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 9, 9, 0),
      );

      final besok = _buatBimbingan(
        id: 11,
        status: StatusBimbingan.disetujui,
        tanggal: '2026-05-10',
      );

      await pengawas.perbarui([besok]);
      await pengawas.perbarui([besok]);
      expect(layanan.jumlah, 0);
    });

    test('terintegrasi dengan BimbinganStore saatDimuat', () async {
      final layanan = NotifikasiCatat();
      final pengaturan = Pengaturan();
      final pengawas = PengawasNotifikasiBimbingan(
        layanan: layanan,
        pengaturan: pengaturan,
        sekarang: () => DateTime(2026, 5, 1, 8, 0),
      );
      final store = BimbinganStore.contoh(saatDimuat: pengawas.perbarui);

      await store.muat();
      expect(layanan.jumlah, 0);
      expect(pengawas.statusTerakhir.isNotEmpty, isTrue);

      final diajukan = store.daftar.firstWhere((b) => b.status == StatusBimbingan.diajukan);
      await store.ubahStatus(id: diajukan.id, status: StatusBimbingan.disetujui);
      await pengawas.perbarui(store.daftar);

      expect(layanan.jumlah, 1);
      expect(layanan.judul, ['Status bimbingan berubah']);
    });
  });

  group('Sakelar Notifikasi di Profil', () {
    testWidgets('menampilkan dan mengubah sakelar notifikasi status dan pengingat H-1', (tester) async {
      final client = MockClient((_) async => http.Response('{"data": []}', 200));
      await tester.pumpWidget(BimbinganKuApp(client: client));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Profil'));
      await tester.pumpAndSettle();

      expect(find.text('Notifikasi Perubahan Status'), findsOneWidget);
      expect(find.text('Pengingat Bimbingan H-1'), findsOneWidget);

      final elemen = tester.element(find.text('Notifikasi Perubahan Status'));
      final pengaturan = elemen.read<Pengaturan>();
      expect(pengaturan.notifikasiStatus, isTrue);
      expect(pengaturan.pengingatH1, isTrue);

      await tester.tap(find.text('Notifikasi Perubahan Status'));
      await tester.pumpAndSettle();
      expect(pengaturan.notifikasiStatus, isFalse);

      await tester.tap(find.text('Pengingat Bimbingan H-1'));
      await tester.pumpAndSettle();
      expect(pengaturan.pengingatH1, isFalse);
    });
  });
}
