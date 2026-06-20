// test/counter_controller_test.dart
//
// Unit Test untuk CounterController
// Modul 6 - Unit Testing
// 031 - Zainandhi Nur Fathurrohman
//
// Catatan penting tentang CounterController yang diuji:
// - Getter  : counter (bukan 'value'), step, log (bukan 'history')
// - Storage : key 'last_counter{username}' (tanpa underscore setelah 'counter')
// - setStep : TIDAK ada validasi negatif → step bisa di-set negatif
// - increment/decrement/reset : sinkron tapi memanggil saveLastValue (async, tanpa await)
// - log     : max 5 item, insert di index 0 (item terbaru di depan)

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:logbook_app_031/features/logbook/counter_controller.dart';

void main() {
  var actual, expected;

  group('Module 1 - CounterController', () {
    late CounterController controller;
    const username = 'admin';

    setUp(() async {
      // (1) setup (arrange, build)
      // Mock storage agar tidak menyentuh SharedPreferences asli
      SharedPreferences.setMockInitialValues({});
      controller = CounterController();
      await controller.loadLastValue(username); // load initial value
    });

    // ---------------------------------------------------------------
    // TC01 - loadLastValue: nilai awal harus 0
    // ---------------------------------------------------------------
    test('TC01 - initial value should be 0', () {
      // (2) exercise (act, operate)
      actual = controller.counter;
      expected = 0;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC02 - setStep: berhasil mengubah step ke nilai positif
    // ---------------------------------------------------------------
    test('TC02 - setStep should change step value', () {
      // (2) exercise (act, operate)
      controller.setStep(5);
      actual = controller.step;
      expected = 5;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC03 - setStep: negative value harus diabaikan
    // ---------------------------------------------------------------
    test('TC03 - setStep should ignore negative value', () {
      // (1) setup (arrange, build)
      controller.setStep(3);

      // (2) exercise (act, operate)
      controller.setStep(-1);
      actual = controller.step;
      expected = 3;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC04 - increment: counter bertambah sesuai step
    // ---------------------------------------------------------------
    test('TC04 - increment should increase counter based on step', () {
      // (1) setup (arrange, build)
      controller.setStep(2);

      // (2) exercise (act, operate)
      controller.increment(username);
      actual = controller.counter;
      expected = 2;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC05 - decrement: counter berkurang sesuai step
    // ---------------------------------------------------------------
    test('TC05 - decrement should decrease counter based on step', () {
      // (1) setup (arrange, build)
      controller.setStep(2);
      controller.increment(username); // counter = 2

      // (2) exercise (act, operate)
      controller.decrement(username);
      actual = controller.counter;
      expected = 0;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC06 - decrement: counter tidak boleh kurang dari 0
    // ---------------------------------------------------------------
    test('TC06 - decrement should not go below zero', () {
      // (1) setup (arrange, build)
      controller.setStep(5);

      // (2) exercise (act, operate)
      controller.decrement(username);
      actual = controller.counter;
      expected = 0;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC07 - reset: counter kembali menjadi 0
    // ---------------------------------------------------------------
    test('TC07 - reset should set counter to zero', () {
      // (1) setup (arrange, build)
      controller.increment(username);

      // (2) exercise (act, operate)
      controller.reset(username);
      actual = controller.counter;
      expected = 0;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC08 - log: mencatat aksi setelah increment
    // ---------------------------------------------------------------
    test('TC08 - history should record actions', () {
      // (1) setup (arrange, build)
      controller.setStep(1);

      // (2) exercise (act, operate)
      controller.increment(username);

      var actual1 = controller.log.isNotEmpty;
      var expected1 = true;

      var actual2 = controller.log.first.contains('Incremented');
      var expected2 = true;

      // (3) verify (assert, check)
      expect(
        actual1,
        expected1,
        reason: 'Expected $expected1 but got $actual1',
      );
      expect(
        actual2,
        expected2,
        reason: 'Expected $expected2 but got $actual2',
      );
    });

    // ---------------------------------------------------------------
    // TC09 - log: maksimal hanya 5 item
    // ---------------------------------------------------------------
    test('TC09 - history should not exceed 5 items', () {
      // (1) setup (arrange, build)
      controller.setStep(1);

      // (2) exercise (act, operate)
      for (int i = 0; i < 6; i++) {
        controller.increment(username);
      }

      actual = controller.log.length;
      expected = 5;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });

    // ---------------------------------------------------------------
    // TC10 - SharedPreferences: counter tersimpan setelah reload controller
    // ---------------------------------------------------------------
    test('TC10 - counter should persist using SharedPreferences', () async {
      // (1) setup (arrange, build)
      controller.setStep(3);
      controller.increment(username); // counter = 3

      // buat instance baru (simulasi app restart)
      final newController = CounterController();

      // tunggu proses save async selesai
      await Future.delayed(const Duration(milliseconds: 100));

      // (2) exercise (act, operate)
      await newController.loadLastValue(username);
      actual = newController.counter;
      expected = 3;

      // (3) verify (assert, check)
      expect(actual, expected, reason: 'Expected $expected but got $actual');
    });
  });
}
