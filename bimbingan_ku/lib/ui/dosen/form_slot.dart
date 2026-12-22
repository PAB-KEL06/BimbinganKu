import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/app/tema.dart';
import 'package:bimbingan_ku/ui/dosen/kartu_slot_dosen.dart';
import 'package:bimbingan_ku/ui/form/bidang_ajukan.dart';
import 'package:material_ui/material_ui.dart';

/// Isian buka atau ubah slot; state dan aksinya dipegang [KelolaSlotBimbingan].
class FormSlot extends StatelessWidget {
  const FormSlot({
    super.key,
    required this.jamMulai,
    required this.jamSelesai,
    required this.lokasi,
    required this.tanggal,
    required this.salah,
    required this.galat,
    required this.sedangMengubah,
    required this.menyimpan,
    required this.memuat,
    required this.onPilihTanggal,
    required this.onSimpan,
    required this.onBatalUbah,
  });

  final TextEditingController jamMulai;
  final TextEditingController jamSelesai;
  final TextEditingController lokasi;
  final String? tanggal;
  final Map<String, String> salah;
  final String? galat;
  final bool sedangMengubah;
  final bool menyimpan;
  final bool memuat;
  final VoidCallback onPilihTanggal;
  final VoidCallback onSimpan;
  final VoidCallback onBatalUbah;

  @override
  Widget build(BuildContext context) {
    final tema = Theme.of(context);
    InputDecoration dekorasi(String kunci, {String? petunjuk}) =>
        dekorasiAjukan(tema, petunjuk: petunjuk, error: salah[kunci]);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: Ruang.l,
      children: [
        BidangAjukan(
          label: 'Tanggal',
          input: InkWell(
            key: const Key('tanggal'),
            onTap: onPilihTanggal,
            child: InputDecorator(
              isEmpty: tanggal == null,
              decoration: dekorasi('tanggal', petunjuk: 'Pilih tanggal'),
              child: tanggal == null ? null : Text(formatTanggal(tanggal!)),
            ),
          ),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: Ruang.xl,
          children: [
            Expanded(
              child: BidangAjukan(
                label: 'Jam mulai',
                input: TextField(
                  key: const Key('jamMulai'),
                  enabled: !menyimpan,
                  controller: jamMulai,
                  keyboardType: TextInputType.datetime,
                  decoration: dekorasi('jamMulai', petunjuk: '10.00'),
                ),
              ),
            ),
            Expanded(
              child: BidangAjukan(
                label: 'Jam selesai',
                input: TextField(
                  key: const Key('jamSelesai'),
                  enabled: !menyimpan,
                  controller: jamSelesai,
                  keyboardType: TextInputType.datetime,
                  decoration: dekorasi('jamSelesai', petunjuk: '11.00'),
                ),
              ),
            ),
          ],
        ),
        BidangAjukan(
          label: 'Lokasi',
          input: TextField(
            key: const Key('lokasi'),
            enabled: !menyimpan,
            controller: lokasi,
            decoration: dekorasi('lokasi', petunjuk: 'Ruang dosen atau tautan rapat'),
          ),
        ),
        if (galat case final pesan?)
          PesanSlot(
            judul: 'Permintaan gagal',
            isi: pesan,
            teks: Warna.ditolakTeks,
            latar: Warna.ditolakLatar,
          )
        else
          const PesanSlot(
            judul: 'Periksa jadwal sebelum menyimpan',
            isi: 'Slot yang bentrok dengan slot Anda yang lain akan ditolak.',
            teks: Warna.diajukanTeks,
            latar: Warna.diajukanLatar,
          ),
        SizedBox(
          height: Ruang.tinggiTombol,
          child: FilledButton(
            onPressed: menyimpan || memuat ? null : onSimpan,
            child: const Text('Simpan Slot'),
          ),
        ),
        if (sedangMengubah)
          TextButton(onPressed: menyimpan ? null : onBatalUbah, child: const Text('Batal ubah')),
      ],
    );
  }
}
