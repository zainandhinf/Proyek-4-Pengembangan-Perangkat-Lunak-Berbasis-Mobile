/// Entry point utama aplikasi LogBook App.
///
/// File ini bertanggung jawab untuk:
/// 1. Inisialisasi environment (.env) → keamanan kredensial (Modul 4)
/// 2. Setup database lokal (Hive) → Offline-First (Modul 5)
/// 3. Registrasi adapter → agar Hive mengenali LogModel
/// 4. Menjalankan SyncService → sinkronisasi otomatis ke Cloud
/// 5. Menjalankan root widget (MyApp)
///
/// Sesuai prinsip SRP:
/// - File ini hanya menangani konfigurasi awal sistem (bootstrap)
/// - Tidak mengandung logic bisnis maupun UI kompleks

import 'package:flutter/material.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:hive_flutter/hive_flutter.dart';
import 'package:logbook_app_031/features/onboarding/onboarding_view.dart';
import 'features/logbook/models/log_model.dart';
import 'package:logbook_app_031/services/sync_service.dart';

void main() async {
  /// Wajib untuk menjalankan proses async sebelum runApp
  WidgetsFlutterBinding.ensureInitialized();

  try {
    /// Memuat environment variable (.env)
    /// Digunakan untuk menyimpan kredensial sensitif (MongoDB, API Key)
    await dotenv.load(fileName: ".env");

    /// Inisialisasi Hive (Local Database)
    await Hive.initFlutter();

    /// Registrasi adapter agar Hive mengenali tipe LogModel
    /// typeId harus unik (sesuai Modul 5)
    if (!Hive.isAdapterRegistered(0)) {
      Hive.registerAdapter(LogModelAdapter());
    }

    /// Membuka box untuk penyimpanan offline
    /// Box ini akan digunakan untuk strategi Offline-First
    await Hive.openBox<LogModel>('offline_logs');

    /// Menjalankan listener sinkronisasi otomatis
    /// Akan mendeteksi koneksi dan sync ke MongoDB
    SyncService().startListening();

    runApp(const MyApp());
  } catch (e) {
    /// Jika terjadi error saat inisialisasi
    /// Aplikasi tetap dijalankan agar tidak crash total
    debugPrint("Inisialisasi sistem gagal: $e");
    runApp(const MyApp());
  }
}

/// Root widget aplikasi
/// Bertanggung jawab hanya untuk konfigurasi UI global (Theme & Routing)
class MyApp extends StatelessWidget {
  const MyApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      title: 'LogBook App',

      /// Menghilangkan banner debug
      debugShowCheckedModeBanner: false,

      /// Theme global aplikasi
      /// Sudah sesuai: menggunakan blueGrey (bukan ungu)
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.blueGrey),
        useMaterial3: true,
      ),

      /// Halaman pertama (Onboarding)
      /// Sesuai Modul 2: Navigation Entry Point
      home: const OnBoardingView(),
    );
  }
}
