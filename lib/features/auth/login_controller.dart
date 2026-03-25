/// Controller untuk proses Authentication (Login)
///
/// Bertanggung jawab untuk:
/// 1. Menyimpan data user sementara (hardcoded)
/// 2. Melakukan validasi username & password
/// 3. Mengatur mekanisme keamanan (lock setelah gagal 3x)
/// 4. Mengelola status login (success / failed)
///
/// Sesuai prinsip SRP:
/// - Hanya menangani logic autentikasi
/// - Tidak mengandung UI (tidak ada Widget / BuildContext)
///
/// Catatan:
/// - Saat ini masih menggunakan hardcoded data

import 'dart:async';

class LoginController {
  /// Simulasi database user (sementara)
  final Map<String, dynamic> _users = {
    "admin": {
      "uid": "user_001",
      "password": "123",
      "role": "Ketua",
      "teamId": "team_001",
    },
    "zainandhi": {
      "uid": "user_002",
      "password": "111",
      "role": "Asisten",
      "teamId": "team_001",
    },
    "andi": {
      "uid": "user_003",
      "password": "222",
      "role": "Anggota",
      "teamId": "team_001",
    },
  };

  /// Menyimpan jumlah percobaan login gagal
  int _failedAttempts = 0;

  /// Status apakah login sedang dikunci
  bool _isLocked = false;

  /// Getter untuk membaca status lock
  bool get isLocked => _isLocked;

  /// Getter jumlah percobaan gagal
  int get failedAttempts => _failedAttempts;

  /// Fungsi utama untuk proses login
  ///
  /// Mengembalikan:
  /// - true  → jika login berhasil
  /// - false → jika gagal
  bool login(String username, String password) {
    /// Validasi input kosong
    if (username.isEmpty || password.isEmpty) return false;

    /// Validasi kredensial
    if (_users.containsKey(username) &&
        _users[username]['password'] == password) {
      _failedAttempts = 0;
      return true;
    } else {
      _failedAttempts++;

      /// Jika gagal 3x → aktifkan lock
      if (_failedAttempts >= 3) {
        _startLockTimer();
      }
      return false;
    }
  }

  /// Mengaktifkan sistem lock selama 10 detik
  void _startLockTimer() {
    _isLocked = true;
    _failedAttempts = 0;

    Timer(const Duration(seconds: 10), () {
      _isLocked = false;
    });
  }

  /// Mengambil data user berdasarkan username
  Map<String, dynamic>? getUser(String username) {
    return _users[username];
  }
}
