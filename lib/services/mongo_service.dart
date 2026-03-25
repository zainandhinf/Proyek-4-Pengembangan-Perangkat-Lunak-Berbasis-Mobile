/// Service untuk mengelola koneksi dan operasi database MongoDB Atlas.
///
/// Bertanggung jawab untuk:
/// 1. Menginisialisasi koneksi ke MongoDB Atlas
/// 2. Menyediakan akses aman ke collection (anti error koneksi)
/// 3. Menjalankan operasi CRUD ke database
/// 4. Menangani error koneksi dan logging
/// 5. Mendukung filtering data berdasarkan teamId
///
/// Konsep yang digunakan:
/// - Singleton Pattern (satu instance global)
/// - Lazy Connection (koneksi hanya saat dibutuhkan)
/// - Safe Collection Access (mencegah null/koneksi putus)
///
/// Prinsip:
/// - Tidak mengandung UI
/// - Tidak mengandung business logic
/// - Fokus hanya pada data access layer (DAL)
///
import 'package:mongo_dart/mongo_dart.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';
import 'package:logbook_app_031/features/logbook/models/log_model.dart';
import 'package:logbook_app_031/helpers/log_helper.dart';

class MongoService {
  /// Singleton instance
  static final MongoService _instance = MongoService._internal();

  Db? _db;
  DbCollection? _collection;

  final String _source = "mongo_service.dart";

  factory MongoService() => _instance;

  MongoService._internal();

  /// Fungsi internal untuk memastikan collection selalu siap digunakan
  ///
  /// Mekanisme:
  /// 1. Jika koneksi belum ada / terputus → reconnect
  /// 2. Menghindari LateInitializationError
  /// 3. Digunakan oleh semua operasi CRUD
  Future<DbCollection> _getSafeCollection() async {
    if (_db == null || !_db!.isConnected || _collection == null) {
      await LogHelper.writeLog(
        "INFO: Koleksi belum siap, mencoba rekoneksi...",
        source: _source,
        level: 3,
      );
      await connect();
    }
    return _collection!;
  }

  /// Inisialisasi koneksi ke MongoDB Atlas
  ///
  /// Mekanisme:
  /// 1. Ambil URI dari .env
  /// 2. Buat instance database
  /// 3. Buka koneksi dengan timeout (15 detik)
  /// 4. Ambil collection 'logs'
  ///
  /// Jika gagal:
  /// - Akan throw error (ditangani oleh caller)
  Future<void> connect() async {
    try {
      final dbUri = dotenv.env['MONGODB_URI'];
      if (dbUri == null) {
        throw Exception("MONGODB_URI tidak ditemukan di .env");
      }

      _db = await Db.create(dbUri);

      await _db!.open().timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          throw Exception("Koneksi Timeout. Cek IP Whitelist atau jaringan.");
        },
      );

      _collection = _db!.collection('logs');

      await LogHelper.writeLog(
        "DATABASE: Terhubung & Koleksi Siap",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "DATABASE: Gagal Koneksi - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// READ: Mengambil data log berdasarkan teamId
  ///
  /// Hanya mengambil data milik tim tertentu
  Future<List<LogModel>> getLogs(String teamId) async {
    try {
      final collection = await _getSafeCollection();

      await LogHelper.writeLog(
        "INFO: Fetching data for Team: $teamId",
        source: _source,
        level: 3,
      );

      final List<Map<String, dynamic>> data = await collection
          .find(where.eq('teamId', teamId))
          .toList();

      return data.map((json) => LogModel.fromMap(json)).toList();
    } catch (e) {
      await LogHelper.writeLog(
        "ERROR: Fetch Failed - $e",
        source: _source,
        level: 1,
      );
      return [];
    }
  }

  /// CREATE: Menambahkan data log ke database
  Future<void> insertLog(LogModel log) async {
    try {
      final collection = await _getSafeCollection();
      await collection.insertOne(log.toMap());

      await LogHelper.writeLog(
        "SUCCESS: Data '${log.title}' Saved to Cloud",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "ERROR: Insert Failed - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// UPDATE: Memperbarui data log berdasarkan ID
  ///
  /// Catatan:
  /// - ID wajib ada (tidak boleh null)
  Future<void> updateLog(LogModel log) async {
    try {
      final collection = await _getSafeCollection();

      if (log.id == null) {
        throw Exception("ID Log tidak ditemukan untuk update");
      }

      await collection.replaceOne(
        where.id(ObjectId.fromHexString(log.id!)),
        log.toMap(),
      );

      await LogHelper.writeLog(
        "DATABASE: Update '${log.title}' Berhasil",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "DATABASE: Update Gagal - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// DELETE: Menghapus data berdasarkan ID
  Future<void> deleteLog(ObjectId id) async {
    try {
      final collection = await _getSafeCollection();
      await collection.remove(where.id(id));

      await LogHelper.writeLog(
        "DATABASE: Hapus ID $id Berhasil",
        source: _source,
        level: 2,
      );
    } catch (e) {
      await LogHelper.writeLog(
        "DATABASE: Hapus Gagal - $e",
        source: _source,
        level: 1,
      );
      rethrow;
    }
  }

  /// Menutup koneksi database
  Future<void> close() async {
    if (_db != null) {
      await _db!.close();

      await LogHelper.writeLog(
        "DATABASE: Koneksi ditutup",
        source: _source,
        level: 2,
      );
    }
  }
}
