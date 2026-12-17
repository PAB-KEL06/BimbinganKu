import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Kontrak notifikasi. Aplikasi memakai notifikasi lokal, test memakai versi yang hanya mencatat.
abstract class LayananNotifikasi {
  Future<void> siapkan();
  Future<void> tampilkan({required String judul, required String isi});
}

class NotifikasiLokal implements LayananNotifikasi {
  final _plugin = FlutterLocalNotificationsPlugin();
  bool _izinDiminta = false;
  int _id = 0;

  static const _detail = NotificationDetails(
    android: AndroidNotificationDetails(
      'bimbingan',
      'Bimbingan',
      channelDescription: 'Perubahan status dan pengingat jadwal bimbingan',
      importance: Importance.high,
      priority: Priority.high,
    ),
  );

  /// Dipanggil sekali di main(): menyiapkan plugin, BELUM meminta izin.
  @override
  Future<void> siapkan() async {
    await _plugin.initialize(
      settings: const InitializationSettings(
        android: AndroidInitializationSettings('@mipmap/ic_launcher'),
      ),
    );
  }

  @override
  Future<void> tampilkan({required String judul, required String isi}) async {
    // Android 13+ wajib meminta izin; diminta saat pertama kali dibutuhkan, bukan saat app dibuka.
    if (!_izinDiminta) {
      _izinDiminta = true;
      await _plugin
          .resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>()
          ?.requestNotificationsPermission();
    }
    await _plugin.show(id: _id++, title: judul, body: isi, notificationDetails: _detail);
  }
}

/// Versi untuk test: hanya mencatat judul dan isi yang ditampilkan.
class NotifikasiCatat implements LayananNotifikasi {
  final judul = <String>[];
  final isi = <String>[];

  @override
  Future<void> siapkan() async {}

  @override
  Future<void> tampilkan({required String judul, required String isi}) async {
    this.judul.add(judul);
    this.isi.add(isi);
import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';

/// Antarmuka layanan notifikasi lokal.
///
/// [siapkan] menyiapkan plugin tanpa meminta izin. [tampilkan] menampilkan
/// satu notifikasi. Izin Android 13+ diminta secara malas di [tampilkan].
abstract class LayananNotifikasi {
  const LayananNotifikasi();

  Future<void> siapkan();

  Future<void> tampilkan({required String judul, required String isi});
}

/// Satu notifikasi yang tercatat pada [NotifikasiCatat].
class NotifikasiTercatat {
  const NotifikasiTercatat({
    required this.judul,
    required this.isi,
    required this.waktu,
  });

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
  Future<void> tampilkan({required String judul, required String isi}) async {
    _daftar.add(NotifikasiTercatat(judul: judul, isi: isi, waktu: _sekarang()));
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
  static const String saluranDeskripsi =
      'Perubahan status dan pengingat jadwal bimbingan.';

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

  Future<void> _siapkanBawaan() async {
    if (kIsWeb) return;
    final platform = defaultTargetPlatform;
    final didukung = platform == TargetPlatform.android ||
        platform == TargetPlatform.iOS ||
        platform == TargetPlatform.macOS;
    if (!didukung) return;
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
  Future<void> tampilkan({required String judul, required String isi}) async {
    await siapkan();
    await _mintaIzinJikaPerlu();
    final id = _idBerikutnya++;
    final kirim = _kirim;
    if (kirim != null) {
      await kirim(id, judul, isi);
      return;
    }
    final detail = NotificationDetails(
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
    await _plugin.show(id: id, title: judul, body: isi, notificationDetails: detail);
  }
}
