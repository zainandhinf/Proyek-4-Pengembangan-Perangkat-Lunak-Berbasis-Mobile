import 'dart:developer' as dev;
import 'package:intl/intl.dart';
import 'package:flutter_dotenv/flutter_dotenv.dart';

/// Helper untuk logging aplikasi
///
/// Fitur:
/// 1. Logging berbasis level (ERROR, INFO, VERBOSE)
/// 2. Bisa dikontrol via .env (LOG_LEVEL, LOG_MUTE)
/// 3. Aman digunakan di unit test (tidak crash jika dotenv belum di-load)
///
/// Level:
/// - 1 = ERROR
/// - 2 = INFO
/// - 3 = VERBOSE
class LogHelper {
  static Future<void> writeLog(
    String message, {
    String source = "Unknown",
    int level = 2,
  }) async {
    int configLevel = 2;
    String muteList = '';

    /// ✅ SAFE ACCESS dotenv (ANTI CRASH)
    try {
      configLevel = int.tryParse(dotenv.env['LOG_LEVEL'] ?? '2') ?? 2;
      muteList = dotenv.env['LOG_MUTE'] ?? '';
    } catch (_) {
      /// Jika dotenv belum di-load (unit test), gunakan default
      configLevel = 2;
      muteList = '';
    }

    /// Filter berdasarkan level
    if (level > configLevel) return;

    /// Filter berdasarkan source
    if (muteList.split(',').contains(source)) return;

    try {
      String timestamp = DateFormat('HH:mm:ss').format(DateTime.now());
      String label = _getLabel(level);
      String color = _getColor(level);

      /// Logging ke DevTools
      dev.log(message, name: source, time: DateTime.now(), level: level * 100);

      /// Logging ke console
      print('$color[$timestamp][$label][$source] -> $message\x1B[0m');
    } catch (e) {
      dev.log("Logging failed: $e", name: "SYSTEM", level: 1000);
    }
  }

  /// Konversi level ke label
  static String _getLabel(int level) {
    switch (level) {
      case 1:
        return "ERROR";
      case 2:
        return "INFO";
      case 3:
        return "VERBOSE";
      default:
        return "LOG";
    }
  }

  /// Warna console (ANSI)
  static String _getColor(int level) {
    switch (level) {
      case 1:
        return '\x1B[31m'; // Merah
      case 2:
        return '\x1B[32m'; // Hijau
      case 3:
        return '\x1B[34m'; // Biru
      default:
        return '\x1B[0m';
    }
  }
}
