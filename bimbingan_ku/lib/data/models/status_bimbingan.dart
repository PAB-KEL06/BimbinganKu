/// Status bimbingan; nama tiap nilai sama dengan string di server (docs/kontrak.md Bagian 2).
enum StatusBimbingan {
  diajukan,
  disetujui,
  ditolak,
  selesai,
  dibatalkan,
  tidakHadir;

  static StatusBimbingan fromJson(Object? nilai) => values.firstWhere(
    (s) => s.name == nilai,
    orElse: () => throw FormatException('Status bimbingan tidak dikenal: $nilai'),
  );

  String toJson() => name;

  /// Teks untuk pengguna, huruf pertama kapital.
  String get label =>
      this == tidakHadir ? 'Tidak hadir' : '${name[0].toUpperCase()}${name.substring(1)}';
}
