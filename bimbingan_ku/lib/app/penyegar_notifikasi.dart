import 'dart:async';

import 'package:bimbingan_ku/state/bimbingan_store.dart';
import 'package:bimbingan_ku/state/slot_store.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

/// Memeriksa server secara berkala dan saat aplikasi dibuka lagi, agar notifikasi muncul tanpa tarik-segarkan.
// shortcut: hanya selama proses aplikasi hidup; pakai push (FCM) bila harus sampai saat aplikasi ditutup.
class PenyegarNotifikasi extends StatefulWidget {
  const PenyegarNotifikasi({super.key, required this.child});

  static const jeda = Duration(minutes: 1);

  final Widget child;

  @override
  State<PenyegarNotifikasi> createState() => _PenyegarNotifikasiState();
}

class _PenyegarNotifikasiState extends State<PenyegarNotifikasi> {
  late final Timer _berkala;
  late final AppLifecycleListener _siklus;

  @override
  void initState() {
    super.initState();
    _berkala = Timer.periodic(PenyegarNotifikasi.jeda, (_) => _periksa());
    _siklus = AppLifecycleListener(onResume: _periksa);
  }

  void _periksa() {
    final store = context.read<BimbinganStore>();
    store.periksaNotifikasi();
    // Pengajuan baru mengisi slot dosen, jadi kartunya ikut disegarkan.
    if (store.akunDosen) context.read<SlotStore>().periksa();
  }

  @override
  void dispose() {
    _berkala.cancel();
    _siklus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
