/// Controller utama untuk mengelola data LogBook.
///
/// Bertanggung jawab untuk:
/// 1. Mengelola state data log menggunakan ValueNotifier (Reactive UI)
/// 2. Mengimplementasikan konsep Offline-First (Hive → MongoDB)
/// 3. Sinkronisasi data antara Local (Hive) dan Cloud (MongoDB Atlas)
/// 4. Menyediakan operasi CRUD (Create, Read, Update, Delete)
/// 5. Menerapkan Role-Based Access Control (RBAC) untuk keamanan
///
/// Sesuai prinsip SRP:
/// - Hanya menangani logic bisnis (business logic)
/// - Tidak mengandung UI
/// - Tidak menangani koneksi secara langsung (delegasi ke MongoService)

import 'dart:convert';
import 'package:flutter/foundation.dart';
import 'package:hive/hive.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mongo_dart/mongo_dart.dart' show ObjectId;
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:logbook_app_031/services/mongo_service.dart';
import 'package:logbook_app_031/helpers/log_helper.dart';
import 'package:logbook_app_031/services/access_control_service.dart';

class LogController {
  /// State utama: seluruh data log
  /// Digunakan oleh UI untuk render daftar log
  final ValueNotifier<List<LogModel>> logsNotifier = ValueNotifier([]);

  /// State hasil filter (search)
  final ValueNotifier<List<LogModel>> filteredLogs = ValueNotifier([]);

  static const String _storageKey = 'user_logs_data';

  /// Akses ke database lokal (Hive)
  /// Box sudah dibuka di main.dart
  final Box<LogModel> _myBox = Hive.box<LogModel>('offline_logs');

  Future<void> saveToDisk() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      // Serialization: Object -> Map -> JSON String
      final String encodedData = jsonEncode(
        logsNotifier.value.map((log) => log.toMap()).toList(),
      );
      await prefs.setString(_storageKey, encodedData);

      await LogHelper.writeLog(
        "DISK: Backup JSON berhasil disimpan ke SharedPreferences",
      );
    } catch (e) {
      await LogHelper.writeLog("DISK ERROR: Gagal saveToDisk - $e", level: 1);
    }
  }

  /// Mengambil data log berdasarkan teamId
  ///
  /// Mekanisme:
  /// 1. Ambil data lokal dari Hive (instan, untuk offline)
  /// 2. Sinkronisasi ke MongoDB (background)
  /// 3. Jika sukses → update Hive + UI
  /// 4. Jika gagal → tetap pakai data lokal
  ///
  /// Ini adalah implementasi utama Offline-First Strategy
  Future<void> loadLogs(String teamId) async {
    /// Ambil data lokal (cepat & offline-ready)
    final localData = _myBox.values
        .where((log) => log.teamId == teamId)
        .toList();

    logsNotifier.value = localData;
    filteredLogs.value = localData;

    try {
      /// Ambil data dari Cloud
      final cloudData = await MongoService().getLogs(teamId);

      /// Update cache lokal
      await _myBox.clear();
      await _myBox.addAll(cloudData);

      /// Update UI
      logsNotifier.value = cloudData;
      filteredLogs.value = cloudData;

      await LogHelper.writeLog("SYNC SUCCESS: Data updated from Cloud");
    } catch (e) {
      /// Jika offline → tetap gunakan data lokal
      await LogHelper.writeLog(
        "OFFLINE MODE: Displaying local cache only",
        level: 3,
      );
    }
  }

  /// Menambahkan log baru
  ///
  /// Alur:
  /// 1. Simpan ke Hive (instan)
  /// 2. Update UI
  /// 3. Kirim ke MongoDB (background)
  ///
  /// Jika gagal → data tetap aman di lokal (pending sync)
  Future<void> addLog(
    String title,
    String desc,
    String category,
    String authorId,
    String teamId,
    bool isPublic,
  ) async {
    final newLog = LogModel(
      id: ObjectId().oid,
      title: title,
      description: desc,
      category: category,
      date: DateTime.now().toString(),
      authorId: authorId,
      teamId: teamId,
      isPublic: isPublic,
    );

    /// Simpan ke Hive (offline-first)
    await _myBox.add(newLog);

    logsNotifier.value = [...logsNotifier.value, newLog];
    filteredLogs.value = logsNotifier.value;

    try {
      /// Sync ke Cloud
      await MongoService().insertLog(newLog);

      await LogHelper.writeLog(
        "SUCCESS: Data tersinkron ke Cloud",
        source: "log_controller.dart",
      );
    } catch (e) {
      /// Jika gagal → tetap tersimpan lokal
      await LogHelper.writeLog(
        "WARNING: Data tersimpan lokal, akan sinkron saat online",
        level: 1,
      );
    }
  }

  /// Update log
  ///
  /// Catatan penting:
  /// - authorId & teamId HARUS dipertahankan (data integrity)
  /// - Update dilakukan ke Cloud dan Local
  Future<void> updateLog(
    int index,
    String newTitle,
    String newDesc,
    String newCategory,
    bool isPublic,
  ) async {
    final currentLogs = List<LogModel>.from(logsNotifier.value);
    final oldLog = currentLogs[index];

    final updatedLog = LogModel(
      id: oldLog.id,
      title: newTitle,
      description: newDesc,
      category: newCategory,
      date: DateTime.now().toString(),
      authorId: oldLog.authorId,
      teamId: oldLog.teamId,
      isPublic: isPublic,
    );

    try {
      await MongoService().updateLog(updatedLog);

      currentLogs[index] = updatedLog;
      logsNotifier.value = currentLogs;
      filteredLogs.value = currentLogs;

      /// Update Hive
      await _myBox.putAt(index, updatedLog);

      await LogHelper.writeLog(
        "SUCCESS: Update '${oldLog.title}' Berhasil",
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog("ERROR: Gagal Update - $e", level: 1);
    }
  }

  /// Menghapus log
  ///
  /// Menggunakan RBAC:
  /// - Hanya user tertentu yang boleh delete
  /// - Validasi dilakukan oleh AccessControlService
  Future<void> removeLog(int index, String userRole, String userId) async {
    final target = logsNotifier.value[index];

    /// Validasi akses (RBAC)
    if (!AccessControlService.canPerform(
      userRole,
      'delete',
      isOwner: target.authorId == userId,
    )) {
      await LogHelper.writeLog(
        "SECURITY BREACH: Unauthorized delete attempt",
        level: 1,
      );
      return;
    }

    try {
      /// Hapus di Cloud
      await MongoService().deleteLog(ObjectId.fromHexString(target.id!));

      /// Hapus di lokal
      await _myBox.deleteAt(index);

      final currentLogs = List<LogModel>.from(logsNotifier.value);
      currentLogs.removeAt(index);

      logsNotifier.value = currentLogs;
      filteredLogs.value = currentLogs;
    } catch (e) {
      await LogHelper.writeLog("Error removeLog: $e", level: 1);
    }
  }

  /// Fitur pencarian log berdasarkan judul
  ///
  /// Menggunakan filter sederhana (case-insensitive)
  void searchLogs(String query) {
    if (query.isEmpty) {
      filteredLogs.value = logsNotifier.value;
    } else {
      filteredLogs.value = logsNotifier.value
          .where((log) => log.title.toLowerCase().contains(query.toLowerCase()))
          .toList();
    }
  }
}
