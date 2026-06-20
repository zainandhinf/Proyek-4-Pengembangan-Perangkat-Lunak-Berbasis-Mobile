// test/log_controller_disk_test.dart
//
// Unit Test untuk LogController - fungsi saveToDisk()
// Modul 6 - Unit Testing (Homework - Modul 3: Save Data to Disk)
// 031 - Zainandhi Nur Fathurrohman
//
// Fungsi yang diuji : saveToDisk()
// Test Case         : TC01 - TC03
//
// Catatan penting tentang LogController.saveToDisk() yang diuji:
// - saveToDisk() meng-encode logsNotifier.value ke JSON String
// - Disimpan ke SharedPreferences dengan key 'user_logs_data'
// - Jika terjadi error → ditangkap di catch, aplikasi tidak crash
// - LogController bergantung pada Hive (Box), sehingga Hive diinisialisasi
//   menggunakan direktori sementara (tanpa path_provider) agar bisa berjalan
//   di environment test tanpa error MissingPluginException

import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logbook_app_031/features/logbook/log_controller.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() {
  var actual, expected;

  group('Module 3 - LogController: saveToDisk()', () {
    late LogController controller;
    late Directory tempDir;

    setUpAll(() async {
      print('\n[GLOBAL SETUP] Menyiapkan environment testing...');
      await dotenv.load(fileName: ".env");

      // Gunakan direktori sementara OS agar tidak memanggil path_provider
      // path_provider menyebabkan MissingPluginException di environment test
      tempDir = await Directory.systemTemp.createTemp('hive_test_modul3_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(LogModelAdapter());
      }
      await Hive.openBox<LogModel>('offline_logs');
      print('[GLOBAL SETUP] Dotenv, Hive, dan Adapter siap.');
    });

    setUp(() async {
      print('\n[LOCAL SETUP] Inisialisasi controller dan mock storage...');
      // (1) setup (arrange, build)
      SharedPreferences.setMockInitialValues({});
      controller = LogController();
    });

    tearDownAll(() async {
      print('\n[CLEANUP] Menghapus direktori sementara dan menutup Hive...');
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
      print('[CLEANUP] Selesai.');
    });

    // ---------------------------------------------------------------
    // TC01 - saveToDisk: data berhasil di-encode menjadi JSON String
    // ---------------------------------------------------------------
    test('TC01 - saveToDisk should serialize logs to JSON string', () async {
      print('\n--- TC01: Menguji Serialisasi JSON ---');

      // (1) setup (arrange, build)
      final sampleLog = LogModel(
        id: '507f1f77bcf86cd799439011',
        title: 'Test Log',
        description: 'Deskripsi test',
        category: 'Software',
        date: '2026-01-01',
        authorId: 'user_001',
        teamId: 'team_001',
        isPublic: false,
      );
      controller.logsNotifier.value = [sampleLog];
      print('Setup: Data log contoh telah dimasukkan ke notifier.');

      // (2) exercise (act, operate)
      print('Exercise: Memanggil saveToDisk()...');
      await controller.saveToDisk();

      // Ambil data dari SharedPreferences dan cek tidak null
      final prefs = await SharedPreferences.getInstance();
      final String? rawJson = prefs.getString('user_logs_data');
      actual = rawJson != null;
      expected = true;

      // (3) verify (assert, check)
      print(
        'Verify: Memeriksa apakah data JSON tersimpan di SharedPreferences...',
      );
      print('Hasil Aktual: rawJson exists = $actual | Ekspektasi: $expected');

      expect(
        actual,
        expected,
        reason: 'Expected data JSON tersimpan di SharedPreferences',
      );
      print('TC01: PASSED');
    });

    // ---------------------------------------------------------------
    // TC02 - saveToDisk: data yang tersimpan sesuai dengan data asli
    // ---------------------------------------------------------------
    test(
      'TC02 - saveToDisk should persist correct data to SharedPreferences',
      () async {
        print('\n--- TC02: Menguji Integritas Data Persistence ---');
        // (1) setup (arrange, build)
        final sampleLog = LogModel(
          id: '507f1f77bcf86cd799439021',
          title: 'Catatan Coding',
          description: 'Belajar Flutter',
          category: 'Software',
          date: '2026-01-02',
          authorId: 'user_001',
          teamId: 'team_001',
          isPublic: true,
        );
        controller.logsNotifier.value = [sampleLog];
        print('Setup: Log "Catatan Coding" disiapkan.');

        // (2) exercise (act, operate)
        print('Exercise: Memanggil saveToDisk()...');
        await controller.saveToDisk();

        // Ambil dan decode dari SharedPreferences
        final prefs = await SharedPreferences.getInstance();
        final String? rawJson = prefs.getString('user_logs_data');
        final List decoded = jsonDecode(rawJson!);
        final Map<String, dynamic> restoredLog = decoded.first;

        actual = restoredLog['title'];
        expected = 'Catatan Coding';

        // (3) verify (assert, check)
        print('Verify: Mencocokkan judul log yang dipulihkan...');
        print('Judul Aktual: "$actual" | Ekspektasi: "$expected"');

        expect(actual, expected, reason: 'Expected $expected but got $actual');
        print('TC02: PASSED');
      },
    );

    // ---------------------------------------------------------------
    // TC03 - saveToDisk: tidak crash ketika logsNotifier kosong
    // ---------------------------------------------------------------
    test(
      'TC03 - saveToDisk should not crash when logs list is empty',
      () async {
        print('\n--- TC03: Menguji Kondisi List Kosong (Edge Case) ---');
        // (1) setup (arrange, build)
        // logsNotifier dikosongkan — simulasi kondisi tidak ada data
        controller.logsNotifier.value = [];
        print('Setup: logsNotifier dikosongkan.');

        // (2) exercise (act, operate)
        print('Exercise: Menjalankan saveToDisk() pada list kosong...');
        // Tidak boleh throw exception
        bool didThrow = false;
        try {
          await controller.saveToDisk();
        } catch (e) {
          print('Error terdeteksi: $e');
          didThrow = true;
        }
        actual = didThrow;
        expected = false;

        // (3) verify (assert, check)
        print('Verify: Memastikan tidak ada exception yang dilempar...');
        print('didThrow: $actual | Ekspektasi: $expected');

        expect(
          actual,
          expected,
          reason: 'Expected aplikasi tidak crash saat logs kosong',
        );
        print('TC03: PASSED');
      },
    );
  });
}
