// test/log_controller_cloud_test.dart
//
// Unit Test untuk LogController - fungsi addLog() (Cloud Sync)
// Modul 6 - Unit Testing (Homework - Modul 4: Save Data to Cloud Service)
// 031 - Zainandhi Nur Fathurrohman
//
// Fungsi yang diuji : addLog(title, desc, category, authorId, teamId, isPublic)
// Test Case         : TC01 - TC03
//
// Catatan penting tentang LogController.addLog() yang diuji:
// - addLog() menyimpan data ke Hive (lokal) terlebih dahulu secara instan
// - Setelah simpan lokal, mencoba sync ke MongoDB Atlas (background)
// - Jika koneksi gagal → data tetap di Hive (offline-first)
// - logsNotifier & filteredLogs diupdate setelah data ditambahkan ke Hive
// - teamId digunakan untuk isolasi data antar tim
//
// Strategi test:
// - TC01 & TC03: cek perilaku lokal (Hive + logsNotifier) karena
//   koneksi cloud tidak tersedia di environment test
// - TC02: cek perilaku offline-first — data tetap masuk ke logsNotifier
//   meski cloud tidak tersedia (simulasi timeout/koneksi gagal)
//
// Fix: Hive.init() dengan direktori sementara menggantikan Hive.initFlutter()
//      untuk menghindari MissingPluginException dari path_provider

import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logbook_app_031/features/logbook/log_controller.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

void main() {
  var actual, expected;

  group('Module 4 - LogController: addLog() Cloud Sync', () {
    late LogController controller;
    late Directory tempDir;

    setUpAll(() async {
      // Gunakan direktori sementara OS agar tidak memanggil path_provider
      print('\n[GLOBAL SETUP] Menyiapkan environment testing Cloud & Hive...');
      await dotenv.load(fileName: ".env");
      tempDir = await Directory.systemTemp.createTemp('hive_test_modul4_');
      Hive.init(tempDir.path);
      if (!Hive.isAdapterRegistered(0)) {
        Hive.registerAdapter(LogModelAdapter());
      }
      await Hive.openBox<LogModel>('offline_logs');
      print('[GLOBAL SETUP] Hive initialized di direktori sementara.');
    });

    setUp(() async {
      print('\n[LOCAL SETUP] Resetting state untuk test baru...');
      // (1) setup (arrange, build)
      SharedPreferences.setMockInitialValues({});
      controller = LogController();
      // Bersihkan state setiap test agar tidak saling mempengaruhi
      controller.logsNotifier.value = [];
      controller.filteredLogs.value = [];
      await Hive.box<LogModel>('offline_logs').clear();
    });

    tearDownAll(() async {
      print('\n[CLEANUP] Menutup koneksi database dan menghapus data temp...');
      await Hive.close();
      if (await tempDir.exists()) {
        await tempDir.delete(recursive: true);
      }
      print('[CLEANUP] Selesai.');
    });

    // ---------------------------------------------------------------
    // TC01 - addLog: data berhasil masuk ke logsNotifier (lokal)
    //        (cloud sync akan gagal di environment test — normal)
    // ---------------------------------------------------------------
    test(
      'TC01 - addLog should add log to logsNotifier immediately (offline-first)',
      () async {
        print('\n--- TC01: Menguji Penambahan Data (Offline-First) ---');

        // (1) setup (arrange, build)
        const title = 'Test Sync ke Cloud';
        print('Setup: Menyiapkan data log baru: "$title"');

        // (2) exercise (act, operate)
        // addLog simpan lokal dulu, lalu coba sync cloud (boleh gagal di test)
        print('Exercise: Menjalankan addLog()...');
        print('Info: Sistem akan menyimpan ke Hive terlebih dahulu.');
        await controller.addLog(
          title,
          'Mencoba sinkronisasi data',
          'Software',
          'user_001',
          'team_001',
          true,
        );

        actual = controller.logsNotifier.value.length;
        expected = 1;

        // (3) verify (assert, check)
        print('Verify: Memeriksa jumlah data di logsNotifier...');
        print('Hasil Aktual: $actual | Ekspektasi: $expected');

        expect(
          actual,
          expected,
          reason: 'Expected $expected log di logsNotifier but got $actual',
        );
        print('TC01: PASSED (Lokal Update Sukses)');
      },
    );

    // ---------------------------------------------------------------
    // TC02 - addLog: data tetap tersimpan lokal meski cloud tidak tersedia
    //        (simulasi kondisi offline / koneksi gagal)
    // ---------------------------------------------------------------
    test(
      'TC02 - addLog should save locally even when cloud is unavailable',
      () async {
        print('\n--- TC02: Menguji Ketahanan Offline (Cloud Unavailable) ---');

        // (1) setup (arrange, build)
        // Kondisi: tidak ada koneksi ke MongoDB (timeout di environment test)
        const title = 'Log Saat Offline';
        print('Setup: Mensimulasikan kondisi tanpa koneksi ke MongoDB Atlas.');

        // (2) exercise (act, operate)
        // Meski cloud gagal, logsNotifier harus tetap terupdate
        await controller.addLog(
          title,
          'Data harus tetap tersimpan lokal',
          'Electronic',
          'user_002',
          'team_001',
          false,
        );

        var actual1 = controller.logsNotifier.value.isNotEmpty;
        var expected1 = true;

        var actual2 = controller.logsNotifier.value.first.title;
        var expected2 = title;

        // (3) verify (assert, check)
        print('Verify: Memastikan data tetap aman di cache lokal (Hive)...');
        print('Judul di Notifier: "$actual2" | Ekspektasi: "$title"');

        expect(
          actual1,
          expected1,
          reason: 'Expected logsNotifier tidak kosong meski offline',
        );
        expect(
          actual2,
          expected2,
          reason: 'Expected title "$expected2" but got "$actual2"',
        );
        print(
          'TC02: PASSED (Offline-First Berhasil Menangani Kegagalan Cloud)',
        );
      },
    );

    // ---------------------------------------------------------------
    // TC03 - addLog: teamId pada data yang tersimpan sesuai dengan input
    // ---------------------------------------------------------------
    test('TC03 - addLog should store log with correct teamId', () async {
      print('\n--- TC03: Menguji Integritas teamId (Isolasi Data) ---');

      // (1) setup (arrange, build)
      const teamId = 'T031';
      print('Setup: Menyiapkan log khusus untuk Tim: $teamId');

      // (2) exercise (act, operate)
      print('Exercise: Menambahkan log ke dalam sistem...');
      await controller.addLog(
        'Log Tim T031',
        'Data untuk tim T031',
        'Mechanical',
        'user_001',
        teamId,
        false,
      );

      actual = controller.logsNotifier.value.first.teamId;
      expected = teamId;

      // (3) verify (assert, check)
      print('Verify: Memastikan teamId tidak berubah atau salah simpan...');
      print('TeamId Aktual: "$actual" | Ekspektasi: "$expected"');

      expect(
        actual,
        expected,
        reason:
            'Expected teamId "$expected" but got "$actual" — '
            'data tidak boleh tertukar dengan teamId lain',
      );
      print('TC03: PASSED (Data Integrity Sukses)');
    });
  });
}
