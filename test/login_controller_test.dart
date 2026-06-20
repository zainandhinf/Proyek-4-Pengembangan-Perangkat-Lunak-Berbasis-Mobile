// test/login_controller_test.dart
//
// Unit Test untuk LoginController
// Modul 2 - Authentication
// 031 - Zainandhi Nur Fathurrohman
//
// Catatan:
// - Menguji login berhasil, gagal, dan mekanisme lockout (3x salah)

import 'package:flutter_test/flutter_test.dart';
import 'package:logbook_app_031/features/auth/login_controller.dart';

void main() {
  var actual, expected;

  group('Module 2 - LoginController', () {
    late LoginController controller;

    setUp(() {
      // (1) setup (arrange, build)
      controller = LoginController();
      print('\n[SETUP] Inisialisasi LoginController baru...');
    });

    // TC01 - login: berhasil dengan kredensial yang benar
    test('TC01 - login should return true for valid credentials', () {
      print('--- TC01: Menguji login valid ---');

      // (2) exercise (act, operate)
      actual = controller.login('admin', '123');
      expected = true;

      print('Mencoba login dengan username: admin, password: 123');
      print('Hasil Aktual: $actual | Ekspektasi: $expected');

      // (3) verify (assert, check)
      expect(actual, expected);
      print('TC01: BERHASIL');
    });

    // TC02 - login: gagal dengan password salah
    test('TC02 - login should return false for invalid credentials', () {
      print('--- TC02: Menguji login invalid ---');

      // (2) exercise (act, operate)
      actual = controller.login('admin', 'salah');
      expected = false;

      print('Mencoba login dengan password yang salah...');
      print('Hasil Aktual: $actual | Ekspektasi: $expected');

      // (3) verify (assert, check)
      expect(actual, expected);
      print('TC02: BERHASIL');
    });

    // TC03 - lockout: status isLocked menjadi true setelah 3x gagal
    test('TC03 - isLocked should be true after 3 failed attempts', () {
      print('--- TC03: Menguji mekanisme Lockout ---');

      // (2) exercise (act, operate)
      print('Melakukan percobaan gagal ke-1...');
      controller.login('admin', 'salah1');
      print('Melakukan percobaan gagal ke-2...');
      controller.login('admin', 'salah2');
      print('Melakukan percobaan gagal ke-3...');
      controller.login('admin', 'salah3');

      actual = controller.isLocked;
      expected = true;

      print('Status isLocked: $actual | Ekspektasi: $expected');

      // (3) verify (assert, check)
      expect(actual, expected);
      print('TC03: BERHASIL (Sistem Terkunci)');
    });
  });
}
