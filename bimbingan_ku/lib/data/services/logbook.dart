import 'dart:math';

import 'package:bimbingan_ku/app/format_jadwal.dart';
import 'package:bimbingan_ku/data/models/bimbingan.dart';
import 'package:bimbingan_ku/data/models/status_bimbingan.dart';
import 'package:bimbingan_ku/data/models/tindak_lanjut.dart';
import 'package:bimbingan_ku/data/services/teks_pdf.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;

/// Sesi yang masuk logbook: selesai, milik [nim], urut dari yang terlama.
List<Bimbingan> sesiLogbook(Iterable<Bimbingan> daftar, {required String nim}) =>
    [
      for (final b in daftar)
        if (b.status == StatusBimbingan.selesai && b.nim == nim) b,
    ]..sort(
      (a, b) =>
          '${a.slot.tanggal} ${a.slot.jamMulai}'.compareTo('${b.slot.tanggal} ${b.slot.jamMulai}'),
    );

String barisTindakLanjut(TindakLanjut t) => '- ${t.teks} (${t.selesai ? 'selesai' : 'belum'})';

// Lebar kolom dalam poin, total 786 = A4 mendatar dikurangi margin.
const _kolom = [
  ('No', 24.0),
  ('Tanggal dan jam', 96.0),
  ('Dosen dan lokasi', 84.0),
  ('Topik', 130.0),
  ('Catatan dosen', 226.0),
  ('Tindak lanjut', 160.0),
  ('Paraf dosen', 66.0),
];

/// Baris identitas di atas tabel logbook, termasuk total sesi selesai.
List<String> identitasLogbook({
  required String nama,
  required String nim,
  required List<Bimbingan> sesi,
  required Map<int, String> dosenPerSlot,
  required DateTime dicetak,
}) {
  final dosen = {for (final b in sesi) ?dosenPerSlot[b.slotId]};
  return [
    for (final (label, isi) in [
      ('Nama', nama),
      ('NIM', nim),
      ('Dosen pembimbing', dosen.isEmpty ? '-' : dosen.join(', ')),
      ('Total bimbingan', '${sesi.length} kali'),
      ('Dicetak', formatTanggal(dicetak.toIso8601String().substring(0, 10))),
    ])
      '$label: $isi',
  ];
}

/// Logbook PDF: identitas, lalu tabel sesi dengan kepala tabel di tiap halaman.
pw.Document susunLogbook({
  required String nama,
  required String nim,
  required List<Bimbingan> sesi,
  required Map<int, String> dosenPerSlot,
  required DateTime dicetak,
}) {
  final dokumen = pw.Document(title: 'Logbook Bimbingan $nim');
  final fon = PdfFont.helvetica(dokumen.document);
  double ukur(String teks) => teks.isEmpty ? 0 : fon.stringMetrics(teks).advanceWidth * 9;
  final gaya = pw.TextStyle(fontSize: 9);
  final tebal = gaya.copyWith(fontWeight: pw.FontWeight.bold);
  pw.Widget sel(String teks, [pw.TextStyle? g]) => pw.Padding(
    padding: const pw.EdgeInsets.all(4),
    child: pw.Text(teks, style: g ?? gaya),
  );

  List<pw.TableRow> baris(int no, Bimbingan b) {
    final jadwal = b.slot;
    final isi = [
      '$no',
      formatJadwal(jadwal.tanggal, jadwal.jamMulai, jadwal.jamSelesai),
      [?dosenPerSlot[b.slotId], jadwal.lokasi].join('\n'),
      b.topik,
      b.catatan ?? '-',
      b.tindakLanjut.isEmpty
          ? '-'
          : [for (final t in b.tindakLanjut) barisTindakLanjut(t)].join('\n'),
      '',
    ];
    final potongan = [
      for (final (i, teks) in isi.indexed)
        // Dikurangi padding sel kiri dan kanan.
        potongTeks(teksPdf(teks), lebar: _kolom[i].$2 - 8, ukur: ukur),
    ];
    final jumlah = potongan.map((p) => p.length).reduce(max);
    return [
      for (var r = 0; r < jumlah; r++)
        pw.TableRow(children: [for (final p in potongan) sel(r < p.length ? p[r] : '')]),
    ];
  }

  return dokumen..addPage(
    pw.MultiPage(
      pageFormat: PdfPageFormat.a4.landscape,
      margin: const pw.EdgeInsets.all(28),
      // Bawaan 20 halaman membuat logbook panjang gagal di build debug.
      maxPages: 1000,
      footer: (konteks) => pw.Align(
        alignment: pw.Alignment.centerRight,
        child: pw.Text('Halaman ${konteks.pageNumber} dari ${konteks.pagesCount}', style: gaya),
      ),
      build: (_) => [
        pw.Text(
          'Logbook Bimbingan',
          style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
        ),
        pw.SizedBox(height: 6),
        for (final teks in identitasLogbook(
          nama: nama,
          nim: nim,
          sesi: sesi,
          dosenPerSlot: dosenPerSlot,
          dicetak: dicetak,
        ))
          pw.Text(teksPdf(teks), style: gaya),
        pw.SizedBox(height: 10),
        pw.Table(
          border: pw.TableBorder.all(width: 0.5),
          columnWidths: {for (final (i, k) in _kolom.indexed) i: pw.FixedColumnWidth(k.$2)},
          children: [
            pw.TableRow(
              repeat: true,
              decoration: const pw.BoxDecoration(color: PdfColors.grey200),
              children: [for (final k in _kolom) sel(k.$1, tebal)],
            ),
            for (final (i, b) in sesi.indexed) ...baris(i + 1, b),
          ],
        ),
      ],
    ),
  );
}
