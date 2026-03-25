/// Service untuk mengatur Role-Based Access Control (RBAC).
///
/// Bertanggung jawab untuk:
/// 1. Menyediakan daftar role dari konfigurasi (.env)
/// 2. Mendefinisikan aksi (CRUD) yang tersedia dalam sistem
/// 3. Mengatur matrix permission berdasarkan role
/// 4. Menentukan apakah user boleh melakukan aksi tertentu
/// 5. Menggabungkan Role-based dan Ownership-based access control
///
/// Konsep yang digunakan:
/// - RBAC (Role-Based Access Control)
/// - Ownership-based Access (khusus untuk data milik sendiri)
///
/// Prinsip:
/// - Tidak mengandung UI
/// - Tidak bergantung pada database
/// - Digunakan sebagai validator keamanan di Controller/UI
///
import 'package:flutter_dotenv/flutter_dotenv.dart';

class AccessControlService {
  /// Mengambil daftar role dari file .env
  /// Format: APP_ROLES=Ketua,Anggota,Asisten
  ///
  /// Default: ['Anggota'] jika tidak ditemukan
  static List<String> get availableRoles =>
      dotenv.env['APP_ROLES']?.split(',') ?? ['Anggota'];

  /// Definisi aksi standar (CRUD)
  static const String actionCreate = 'create';
  static const String actionRead = 'read';
  static const String actionUpdate = 'update';
  static const String actionDelete = 'delete';

  /// Matrix permission berdasarkan role
  ///
  /// Struktur:
  /// Role → daftar aksi yang diperbolehkan
  static final Map<String, List<String>> _rolePermissions = {
    'Ketua': [actionCreate, actionRead],
    'Anggota': [actionCreate, actionRead],
    'Asisten': [actionRead, actionUpdate],
  };

  /// Fungsi utama untuk validasi akses user
  ///
  /// Parameter:
  /// - role: role user saat ini
  /// - action: aksi yang ingin dilakukan (create/read/update/delete)
  /// - isOwner: apakah data milik user tersebut
  ///
  /// Mekanisme:
  /// 1. Cek apakah role memiliki permission dasar
  /// 2. Jika role "Anggota":
  ///    - Update & Delete hanya boleh jika dia pemilik data
  /// 3. Return true jika diizinkan, false jika tidak
  ///
  /// Contoh:
  /// - Anggota edit data sendiri → true
  /// - Anggota edit data orang lain → false
  /// - Asisten update → true (tanpa cek owner)
  static bool canPerform(String role, String action, {bool isOwner = false}) {
    final permissions = _rolePermissions[role] ?? [];
    bool hasBasicPermission = permissions.contains(action);

    /// Logic khusus untuk Anggota (Owner-based restriction)
    if (role == 'Anggota' &&
        (action == actionUpdate || action == actionDelete)) {
      return isOwner;
    }

    return hasBasicPermission;
  }
}
