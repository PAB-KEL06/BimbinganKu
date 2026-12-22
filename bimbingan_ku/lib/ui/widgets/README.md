# bimbingan_ku/lib/ui/widgets

**Pemilik:** Anggota E

Isi:

- `chip_status_bimbingan.dart` - chip status (5 status bimbingan, warna dari tema)
- `kartu_bimbingan.dart` - kartu ringkas bimbingan (judul/topik, jadwal, lokasi, status)
- `kartu_slot.dart` - kartu ringkas slot
- `form_batal_bimbingan.dart` - isian alasan dan tombol batalkan bimbingan disetujui
- `header_layar.dart` - app bar/header layar bersama
- `bottom_nav_bimbingan.dart` - bottom navigation bar (3 tab mahasiswa / 4 tab dosen)
- `tampilan_state.dart` - state `TampilanMemuat`, `TampilanError` (tombol "Coba lagi"), `TampilanKosong`
- `widgets.dart` - barrel export

Catatan:

- Widget yang dipakai lintas file harus publik.
- Layar daftar wajib memakai state memuat/error/kosong dari `tampilan_state.dart`.
