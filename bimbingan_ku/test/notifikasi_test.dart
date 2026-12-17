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
  });
}
