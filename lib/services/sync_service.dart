/// Service untuk menangani sinkronisasi data antara Local (Hive) dan Cloud.
///
/// Bertanggung jawab untuk:
/// 1. Mendeteksi perubahan koneksi internet
/// 2. Menjalankan sinkronisasi otomatis saat online
/// 3. Mengirim data yang tersimpan di lokal ke MongoDB
/// 4. Menangani retry sederhana untuk data yang gagal sync
///
/// Konsep yang digunakan:
/// - Offline-First Synchronization
/// - Background Sync (berbasis event koneksi)
/// - Singleton Pattern
///
/// Prinsip:
/// - Tidak mengandung UI
/// - Tidak mengelola state UI
/// - Fokus pada proses sinkronisasi data
///
import 'dart:async';
import 'package:connectivity_plus/connectivity_plus.dart';
import 'package:hive/hive.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:logbook_app_031/services/mongo_service.dart';
import 'package:logbook_app_031/helpers/log_helper.dart';

class SyncService {
  /// Singleton instance
  static final SyncService _instance = SyncService._internal();

  factory SyncService() {
    return _instance;
  }

  SyncService._internal();

  StreamSubscription? _subscription;

  /// Mulai mendengarkan perubahan koneksi internet
  ///
  /// Mekanisme:
  /// 1. Listen perubahan koneksi (WiFi/Mobile/Offline)
  /// 2. Jika kembali online → jalankan sinkronisasi
  void startListening() {
    _subscription = Connectivity().onConnectivityChanged.listen((result) async {
      if (result != ConnectivityResult.none) {
        await LogHelper.writeLog(
          "SYNC: Internet kembali aktif",
          source: "sync_service.dart",
        );

        await _syncPendingLogs();
      }
    });
  }

  /// Sinkronisasi data lokal ke Cloud
  ///
  /// Mekanisme:
  /// 1. Ambil semua data dari Hive
  /// 2. Kirim satu per satu ke MongoDB
  /// 3. Jika sukses → log success
  /// 4. Jika gagal → tetap disimpan untuk retry berikutnya
  ///
  /// Catatan:
  /// - Tidak menghapus data lokal
  /// - Tidak ada flag pending (bisa ditingkatkan di versi lanjut)
  Future<void> _syncPendingLogs() async {
    final box = Hive.box<LogModel>('offline_logs');

    for (var log in box.values) {
      try {
        await MongoService().insertLog(log);

        await LogHelper.writeLog(
          "SYNC SUCCESS: ${log.title}",
          source: "sync_service.dart",
        );
      } catch (e) {
        await LogHelper.writeLog("SYNC FAILED: ${log.title}", level: 1);
      }
    }
  }

  /// Menghentikan listener (cleanup)
  void dispose() {
    _subscription?.cancel();
  }
}
