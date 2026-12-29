# Kontrak Antaranggota

Dokumen ini adalah kesepakatan bentuk data dan antarmuka agar kelima anggota dapat bekerja paralel.
**Mengubahnya butuh persetujuan tim** (lihat `CONTRIBUTING.md`).

## 1. Model

**`Slot`**: `id`, `dosen`, `tanggal` (YYYY-MM-DD), `jamMulai` (HH.mm), `jamSelesai`, `lokasi`, `terisi` (bool)

**`Bimbingan`**: `id`, `slotId`, `slot` (objek: tanggal, jam, lokasi; disertakan di respons GET), `dosen` (nama dosen pemilik slot, hanya di respons; tetap ada setelah slot dihapus), `mahasiswa`, `nim`, `topik`,
`tautanDokumen`, `status`, `alasanTolak`, `alasanBatal`, `dibatalkanOleh` (`mahasiswa`, `dosen`, atau `null`), `catatan`, `tindakLanjut` (daftar: `{teks, selesai}`), `dibuat`, `diubah`,
`kesiapan` (hanya di respons, dihitung server, tidak disimpan: `{selesai, total, dariBimbinganId}` atau `null`)

**Batas panjang:** `topik`, `lokasi`, serta tiap butir `tindakLanjut` 200 huruf; `tautanDokumen`, `catatan`, `alasanTolak`, dan `alasanBatal` 2000 huruf. Lebih dari itu dijawab 400.

**Kesiapan:** tindak lanjut dari bimbingan `selesai` terbaru milik mahasiswa (`nim`) yang sama dengan dosen yang sama,
pada slot yang lebih awal dari bimbingan ini (urut tanggal, jam mulai, lalu id). `null` jika belum ada atau tanpa tindak lanjut.
Informatif: pengajuan tetap diterima walau ada butir yang belum selesai.

## 2. Status bimbingan

```text
diajukan --> disetujui --> selesai   (wajib ada catatan)
    |            +----> dibatalkan   (mahasiswa pengaju atau dosen pemilik slot; wajib alasanBatal)
    |-------> ditolak                (wajib ada alasanTolak)
    +-------> dibatalkan             (hanya oleh mahasiswa pengaju)
```

Perpindahan lain ditolak server dengan **400**. Pembatalan memakai `PATCH` status `dibatalkan` (bukan DELETE) agar riwayat
tetap tersimpan. Selama status `diajukan`, hanya mahasiswa pengaju yang dapat membatalkan. Bimbingan `disetujui` dapat dibatalkan mahasiswa pengaju atau dosen pemilik slot sebelum jam mulai (409 `Slot sudah lewat` sesudahnya), dengan `alasanBatal` wajib. Jadwal ulang berarti membatalkan lalu mengajukan slot lain. Hanya dosen pemilik slot yang boleh menyetujui, menolak, dan mencatat.

Mengubah topik atau tautan: `PATCH` dengan `{"nim": "...", "topik": "...", "tautanDokumen": "..." | null}` (salah satu atau keduanya), hanya oleh mahasiswa pengaju dan hanya selama status `diajukan`; status lain dijawab 400. Status, slot, dan field lain tidak berubah.

Menyetujui dan menolak: `PATCH` dengan `{"status": "disetujui" | "ditolak", "dosen": "...", "alasanTolak": "..."}`. Menyetujui slot yang jam mulainya sudah lewat dijawab 409 `Slot sudah lewat`; menolak tetap bisa.
`dosen` wajib dan harus sama dengan dosen pemilik slot (sementara: token belum mengikat identitas, lihat Bagian 4); `alasanTolak` wajib saat menolak.
Menyelesaikan: `{"status": "selesai", "dosen": "...", "catatan": "...", "tindakLanjut": ["teks", ...]}`; `catatan` wajib,
`tindakLanjut` opsional (daftar teks; tiap butir dibuat dengan `selesai` = false). Dosen boleh menyelesaikan sebelum jam mulai slot.
Mencentang: `{"nim": "...", "butir": 0, "selesai": true}` (tanpa `status`); `butir` adalah nomor urut mulai 0, hanya untuk bimbingan
berstatus `selesai`. Pelaku boleh mahasiswa pengaju (`nim`) atau dosen pemilik slot (`dosen`); field yang dikirim harus cocok, jika tidak 403.
Membatalkan: `{"status": "dibatalkan", "nim": "...", "alasanBatal": "..."}` oleh mahasiswa, atau `"dosen"` sebagai pengganti `nim` oleh dosen; `alasanBatal` hanya wajib dan disimpan untuk bimbingan `disetujui`.
Pengajuan yang ditolak atau dibatalkan membuat slotnya terbuka lagi (`terisi` = false); yang selesai tetap terisi.

## 3. Format respons

Sukses: `{"data": ...}` (daftar juga memuat `"total"`). Gagal: `{"error": "pesan", "detail": {"field": "pesan"}}`.

| Kode | Arti |
|---|---|
| 200 / 201 | Berhasil / dibuat |
| 204 | Dihapus, tanpa isi |
| 400 | Data tidak valid atau perpindahan status tidak sah |
| 401 | Login gagal, atau permintaan `/api/...` tanpa token sesi yang berlaku |
| 403 | Bukan dosen pemilik slot atau bukan mahasiswa pengaju |
| 404 | Id tidak ditemukan |
| 409 | Slot bentrok, sudah terisi, atau jam mulainya sudah lewat |

## 4. Endpoint

| Endpoint | Fungsi | Kode khusus |
|---|---|---|
| `POST /api/login` | Masuk dengan `{"username", "password"}` (NIM atau NIP); respons `{token, kedaluwarsa, pengguna: {username, nama, peran}}` | 400 jika kosong; 401 jika salah |
| `POST /api/logout` | Mencabut token sesi pemanggil | 204; 401 tanpa token yang berlaku |
| `GET /api/slot?dosen=&terbuka=true` | Daftar slot | |
| `POST /api/slot` | Buka slot | 409 bentrok dengan slot dosen yang sama atau jam mulainya sudah lewat |
| `PUT /api/slot/{id}` | Ubah slot | 409 jika bentrok, dipindah ke waktu mulai yang sudah lewat, atau slot sudah pernah diajukan, apa pun statusnya (ganti jadwal dengan menghapus lalu membuka slot baru) |
| `DELETE /api/slot/{id}` | Hapus slot | 204; 409 jika slot punya pengajuan aktif |
| `GET /api/bimbingan?mahasiswa=&dosen=&status=` | Daftar bimbingan | |
| `POST /api/bimbingan` | Mahasiswa mengajukan | 409 jika slot terisi atau sudah lewat (mulai slot dihitung WIB, UTC+7) |
| `PATCH /api/bimbingan/{id}` | Setujui, tolak, selesaikan, atau batalkan; ubah topik atau tautan pengajuan; ubah alasan, catatan, centang tindak lanjut | 400 jika status tidak sah, menolak tanpa alasan, membatalkan yang disetujui tanpa `alasanBatal`, atau menyelesaikan tanpa catatan; 403 jika bukan dosen pemilik slot atau bukan mahasiswa pengaju; 409 jika menyetujui atau membatalkan setelah jam mulai |

Semua endpoint `/api/...` selain `POST /api/login` wajib membawa header `Authorization: Bearer <token>` (berlaku 24 jam); tanpa token yang berlaku server menolak dengan **401**.
Identitas pelaku diambil dari token, bukan dari isi permintaan: field `dosen` atau `nim` yang dikirim harus sama dengan pemilik token, dan peran harus sesuai. Selain itu **403**:
- mengajukan bimbingan hanya oleh mahasiswa dengan `nim` miliknya;
- setujui, tolak, dan selesaikan hanya oleh dosen pemilik slot; batalkan oleh mahasiswa pengaju, atau oleh dosen pemilik slot bila sudah `disetujui`;
- membuka, mengubah, dan menghapus slot hanya oleh dosen pemilik slot (dicocokkan lewat NIP pada token; field `dosen` yang dikirim = nama dosen pada token);
- `GET /api/bimbingan` hanya memuat bimbingan milik pemanggil: mahasiswa menurut `nim`, dosen menurut NIP pemilik slot.

`GET /api/slot` hanya memuat slot yang pemiliknya masih punya akun dosen; mengajukan slot lainnya dijawab 404.

`POST /api/login` yang salah 5 kali berturut-turut untuk satu username dalam 15 menit dijawab **429** sampai jendela berakhir (hitungan di memori proses). Hal yang sama berlaku untuk 30 kali gagal dari satu alamat IP.

## 5. Antarmuka Flutter

| Kelas | Pemilik | Anggota publik |
|---|---|---|
| `SlotStore` | B | `daftar`, `memuat`, `error`, `muat()`, `buka()`, `ubah()`, `hapus()` |
| `BimbinganStore` | B | `daftar`, `memuat`, `error`, `muat()`, `ajukan()`, `ubahStatus()`, `batalkan()`, `simpanCatatan()`, `centangTindakLanjut()` |
| `LayananNotifikasi` | E | `siapkan()`, `tampilkan({judul, isi, id})`, `aturTerjadwal(daftar)` |
| `NotifikasiCatat` | E | Versi untuk test: mencatat `judul` yang ditampilkan |
| `Pengaturan` | E | `peran` (mahasiswa atau dosen), `nama`, `notifikasiStatus`, `pengingatH1` |
| `ApiException` | B | `pesan`, `detail`, `statusCode` |

## 6. Urutan kerja awal

1. B menerbitkan model dan store dengan **data contoh** (tanpa server), dan E menerbitkan tema serta komponen bersama, agar C dan D bisa langsung membuat layar.
2. A menerbitkan server dengan data seed sesuai bentuk di atas.
3. E menerbitkan `NotifikasiCatat` dan `Pengaturan` sederhana.
4. Setelah server siap, B mengganti sumber data contoh dengan service HTTP. Layar tidak perlu diubah.
