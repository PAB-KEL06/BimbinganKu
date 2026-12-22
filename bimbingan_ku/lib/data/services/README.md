# bimbingan_ku/lib/data/services

**Pemilik:** B (API), E (notifikasi)

**Isi yang diharapkan:**

- `api_exception.dart`: `ApiException` (pesan, detail, statusCode)
- `slot_service.dart` dan `bimbingan_service.dart`: HTTP client dengan fungsi `_minta` seperti Temuin
- `logbook.dart` dan `teks_pdf.dart`: susunan PDF logbook bimbingan (SCRUM-41)
- `notifikasi.dart` (E): `LayananNotifikasi`, `NotifikasiLokal`, `NotifikasiCatat`

**Catatan:**

- Sebelum server siap, sediakan sumber data contoh dengan antarmuka yang sama.
