import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:timezone/timezone.dart' as tz;

/// Notifikasi yang dimunculkan sistem pada [waktu], walau aplikasi tertutup.
typedef PengingatTerjadwal = ({int id, String judul, String isi, DateTime waktu});

/// Id notifikasi pengingat suatu bimbingan, dipisah dari id langsung yang mulai dari 1.
int idPengingat(int idBimbingan) => 1000000 + idBimbingan;

/// Antarmuka layanan notifikasi lokal.
///
/// [siapkan] menyiapkan plugin tanpa meminta izin. [tampilkan] menampilkan
/// satu notifikasi. Izin Android 13+ diminta secara malas di [tampilkan].
abstract class LayananNotifikasi {
  const LayananNotifikasi();

  Future<void> siapkan();

  Future<void> tampilkan({required String judul, required String isi, int? id});

  /// Mengganti seluruh pengingat terjadwal dengan [daftar]; daftar kosong menghapus semuanya.
  Future<void> aturTerjadwal(List<PengingatTerjadwal> daftar);
}

/// Satu notifikasi yang tercatat pada [NotifikasiCatat].
class NotifikasiTercatat {
  const NotifikasiTercatat({required this.judul, required this.isi, required this.waktu});

  final String judul;
  final String isi;
  final DateTime waktu;

  @override
  String toString() => 'NotifikasiTercatat($judul: $isi)';
}

/// Versi layanan notifikasi untuk pengujian: mencatat judul dan isi.
class NotifikasiCatat extends LayananNotifikasi {
  NotifikasiCatat({DateTime Function()? sekarang}) : _sekarang = sekarang ?? DateTime.now;

  final DateTime Function() _sekarang;
  final List<NotifikasiTercatat> _daftar = <NotifikasiTercatat>[];

  bool _siap = false;
  List<PengingatTerjadwal> _terjadwal = const [];

  /// Pengingat yang masih menunggu waktunya.
  List<PengingatTerjadwal> get terjadwal => _terjadwal;

  /// Daftar notifikasi yang sudah ditampilkan (urutan sesuai pemanggilan).
  List<NotifikasiTercatat> get daftar => List.unmodifiable(_daftar);

  /// Hanya judul notifikasi, sesuai kontrak `NotifikasiCatat`.
  List<String> get judul => <String>[for (final n in _daftar) n.judul];

  int get jumlah => _daftar.length;

  bool get sudahDisiapkan => _siap;

  @override
  Future<void> siapkan() async {
    _siap = true;
  }

  @override
  Future<void> tampilkan({required String judul, required String isi, int? id}) async {
    _daftar.add(NotifikasiTercatat(judul: judul, isi: isi, waktu: _sekarang()));
  }

  @override
  Future<void> aturTerjadwal(List<PengingatTerjadwal> daftar) async {
    _terjadwal = List.unmodifiable(daftar);
  }

  void bersihkan() => _daftar.clear();
}

/// Layanan notifikasi lokal nyata berbasis `flutter_local_notifications`.
///
/// [siapkanPlugin], [mintaIzin], dan [kirim] hanya untuk pengujian agar
/// plugin platform tidak dipanggil.
class NotifikasiLokal extends LayananNotifikasi {
  NotifikasiLokal({
    FlutterLocalNotificationsPlugin? plugin,
    this._siapkanPlugin,
    this._mintaIzin,
    this._kirim,
  }) : _plugin = plugin ?? FlutterLocalNotificationsPlugin();

  static const String saluranId = 'bimbingan_ku_status';
  static const String saluranNama = 'Status Bimbingan';
  static const String saluranDeskripsi = 'Perubahan status dan pengingat jadwal bimbingan.';

  final FlutterLocalNotificationsPlugin _plugin;
  final Future<void> Function()? _siapkanPlugin;
  final Future<void> Function()? _mintaIzin;
  final Future<void> Function(int id, String judul, String isi)? _kirim;

  bool _siap = false;
  bool _izinDiminta = false;
  int _idBerikutnya = 1;

  /// Menyiapkan plugin. Tidak meminta izin notifikasi di sini.
  @override
  Future<void> siapkan() async {
    if (_siap) return;
    final pengganti = _siapkanPlugin;
    if (pengganti != null) {
      await pengganti();
    } else {
      await _siapkanBawaan();
    }
    _siap = true;
  }

  bool get _didukung =>
      !kIsWeb &&
      (defaultTargetPlatform == TargetPlatform.android ||
          defaultTargetPlatform == TargetPlatform.iOS ||
          defaultTargetPlatform == TargetPlatform.macOS);

  Future<void> _siapkanBawaan() async {
    if (!_didukung) return;
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
        iOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
        macOS: DarwinInitializationSettings(
          requestAlertPermission: false,
          requestSoundPermission: false,
          requestBadgePermission: false,
        ),
      ),
    );
  }

  /// Meminta izin hanya saat notifikasi pertama kali dibutuhkan.
  ///
  /// `requestNotificationsPermission()` meminta `POST_NOTIFICATIONS` di
  /// Android 13+ dan tidak melakukan apa pun di versi lebih lama.
  Future<void> _mintaIzinJikaPerlu() async {
    if (_izinDiminta) return;
    _izinDiminta = true;
    final pengganti = _mintaIzin;
    if (pengganti != null) {
      await pengganti();
      return;
    }
    await _plugin
        .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
        ?.requestNotificationsPermission();
    await _plugin
        .resolvePlatformSpecificImplementation<IOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
    await _plugin
        .resolvePlatformSpecificImplementation<MacOSFlutterLocalNotificationsPlugin>()
        ?.requestPermissions(alert: true, badge: true, sound: true);
  }

  @override
  Future<void> tampilkan({required String judul, required String isi, int? id}) async {
    await siapkan();
    await _mintaIzinJikaPerlu();
    final idPakai = id ?? _idBerikutnya++;
    final kirim = _kirim;
    if (kirim != null) {
      await kirim(idPakai, judul, isi);
      return;
    }
    await _plugin.show(id: idPakai, title: judul, body: isi, notificationDetails: _detail(isi));
  }

  NotificationDetails _detail(String isi) => NotificationDetails(
    android: AndroidNotificationDetails(
      saluranId,
      saluranNama,
      channelDescription: saluranDeskripsi,
      importance: Importance.high,
      priority: Priority.high,
      styleInformation: BigTextStyleInformation(isi),
    ),
    iOS: const DarwinNotificationDetails(),
    macOS: const DarwinNotificationDetails(),
  );

  @override
  Future<void> aturTerjadwal(List<PengingatTerjadwal> daftar) async {
    await siapkan();
    if (!_didukung) return;
    await _plugin.cancelAllPendingNotifications();
    if (daftar.isEmpty) return;
    await _mintaIzinJikaPerlu();
    for (final pengingat in daftar) {
      await _plugin.zonedSchedule(
        id: idPengingat(pengingat.id),
        title: pengingat.judul,
        body: pengingat.isi,
        scheduledDate: tz.TZDateTime.from(pengingat.waktu, tz.UTC),
        notificationDetails: _detail(pengingat.isi),
        // Waktu tidak perlu presisi menit, jadi tidak meminta izin alarm tepat.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}
