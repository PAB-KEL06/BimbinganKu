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
  }
}
