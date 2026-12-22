import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/slot.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/ui/form/slot_tersedia.dart';
import 'package:flutter_test/flutter_test.dart';

Slot _slot(int id, String tanggal, {String jam = '10.00', String dosen = 'Dosen A'}) => Slot(
  id: id,
  dosen: dosen,
  tanggal: tanggal,
  jamMulai: jam,
  jamSelesai: '11.00',
  lokasi: 'Ruang 1',
  terisi: false,
);

Bimbingan _bimbingan(int slotId, StatusBimbingan status) => Bimbingan(
  id: slotId,
  slotId: slotId,
  slot: const JadwalBimbingan(
    tanggal: '2026-12-20',
    jamMulai: '10.00',
    jamSelesai: '11.00',
    lokasi: 'Ruang 1',
  ),
  mahasiswa: 'Mahasiswa Contoh',
  nim: '0000000000',
  topik: 'Bab $slotId',
  tautanDokumen: null,
  status: status,
  alasanTolak: null,
  catatan: null,
  tindakLanjut: const [],
  dibuat: '2026-01-01T00:00:00Z',
  diubah: '2026-01-01T00:00:00Z',
  kesiapan: null,
);

void main() {
  final sekarang = DateTime.parse('2026-12-10T08:00:00+07:00');

  test('SCRUM-26 slot tersedia membuang slot lewat dan slot yang dipakai pengajuan aktif', () {
    final hasil = slotTersedia(
      daftar: [
        _bimbingan(1, StatusBimbingan.diajukan),
        _bimbingan(2, StatusBimbingan.ditolak),
        _bimbingan(3, StatusBimbingan.selesai),
      ],
      terbuka: [
        _slot(1, '2026-12-20'),
        _slot(2, '2026-12-21'),
        _slot(3, '2026-12-22'),
        _slot(4, '2026-12-05'),
        _slot(5, '2026-12-10', jam: '07.00'),
        _slot(6, '2026-12-10', jam: '09.00'),
      ],
      sekarang: sekarang,
    );
    expect([for (final s in hasil) s.id], [2, 6]);
  });

  test('SCRUM-26 jadwal dosen mengurutkan menurut tanggal lalu jam mulai', () {
    final hasil = jadwalDosen([
      _slot(1, '2026-12-21', jam: '13.00'),
      _slot(2, '2026-12-20'),
      _slot(3, '2026-12-21', jam: '09.00'),
      _slot(4, '2026-12-19', dosen: 'Dosen B'),
    ], 'Dosen A');
    expect([for (final s in hasil) s.id], [2, 3, 1]);
  });
}
