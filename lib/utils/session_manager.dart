import 'package:flutter/material.dart';
import 'package:flutter_secure_storage/flutter_secure_storage.dart';
import '../features/auth/pages/login_page.dart';

class SessionManager {
  static const storage = FlutterSecureStorage();

  // 🔥 SESSION TIMEOUT UNTUK APLIKASI FINANSIAL
  // Pilihan waktu yang bisa digunakan:
  // static const int SESSION_TIMEOUT_SECONDS = 5 * 60;  // 5 menit (keamanan maksimal)
  //static const int SESSION_TIMEOUT_SECONDS = 10 * 60; // 10 menit (rekomendasi)
  // static const int SESSION_TIMEOUT_SECONDS = 15 * 60; // 15 menit
  static const int SESSION_TIMEOUT_SECONDS = 24 * 60 * 60;

  // Untuk testing, gunakan waktu lebih pendek:
  // static const int SESSION_TIMEOUT_SECONDS = 30; // 30 detik (testing only)

  /// Simpan timestamp saat login
  static Future<void> saveLoginTimestamp() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await storage.write(key: 'login_timestamp', value: now.toString());
  }

  /// Simpan timestamp aktivitas terakhir (untuk auto-logout karena idle)
  static Future<void> updateLastActivity() async {
    final now = DateTime.now().millisecondsSinceEpoch;
    await storage.write(key: 'last_activity', value: now.toString());
  }

  /// Cek apakah session masih valid
  static Future<bool> isSessionValid() async {
    try {
      final timestampStr = await storage.read(key: 'login_timestamp');
      final token = await storage.read(key: 'token');

      // Tidak ada timestamp atau token = tidak valid
      if (timestampStr == null || token == null || token.isEmpty) {
        return false;
      }

      final loginTime = int.parse(timestampStr);
      final loginDateTime = DateTime.fromMillisecondsSinceEpoch(loginTime);
      final now = DateTime.now();

      final difference = now.difference(loginDateTime);
      final isValid = difference.inSeconds < SESSION_TIMEOUT_SECONDS;

      if (!isValid) {
        // Session expired, hapus data sensitif
        await clearSession();
      }

      return isValid;
    } catch (e) {
      return false;
    }
  }

  /// Cek idle timeout (opsional - 5 menit tidak ada aktivitas)
  static Future<bool> isIdleTimeout() async {
    try {
      final lastActivityStr = await storage.read(key: 'last_activity');
      if (lastActivityStr == null) return false;

      final lastActivity = int.parse(lastActivityStr);
      final lastActivityTime = DateTime.fromMillisecondsSinceEpoch(
        lastActivity,
      );
      final now = DateTime.now();

      // Idle timeout: 5 menit
      const idleTimeoutSeconds = 5 * 60;
      final difference = now.difference(lastActivityTime);

      return difference.inSeconds > idleTimeoutSeconds;
    } catch (e) {
      return false;
    }
  }

  /// Dapatkan sisa waktu session
  static Future<Duration?> getRemainingTime() async {
    try {
      final timestampStr = await storage.read(key: 'login_timestamp');
      if (timestampStr == null) return null;

      final loginTime = int.parse(timestampStr);
      final loginDateTime = DateTime.fromMillisecondsSinceEpoch(loginTime);
      final now = DateTime.now();

      final elapsed = now.difference(loginDateTime);
      final remaining = Duration(seconds: SESSION_TIMEOUT_SECONDS) - elapsed;

      return remaining.isNegative ? Duration.zero : remaining;
    } catch (e) {
      return null;
    }
  }

  /// Format sisa waktu untuk ditampilkan
  static Future<String> getFormattedRemainingTime() async {
    final remaining = await getRemainingTime();
    if (remaining == null) return 'Tidak diketahui';

    if (remaining.inSeconds <= 0) {
      return 'Expired';
    } else if (remaining.inMinutes < 1) {
      return '${remaining.inSeconds} detik';
    } else {
      return '${remaining.inMinutes} menit ${remaining.inSeconds.remainder(60)} detik';
    }
  }

  /// Dapatkan status session untuk UI
  static Future<SessionStatus> getSessionStatus() async {
    final remaining = await getRemainingTime();
    if (remaining == null) return SessionStatus.invalid;

    if (remaining.inSeconds <= 0) {
      return SessionStatus.expired;
    } else if (remaining.inMinutes < 2) {
      return SessionStatus.critical; // < 2 menit
    } else if (remaining.inMinutes < 5) {
      return SessionStatus.warning; // < 5 menit
    } else {
      return SessionStatus.valid;
    }
  }

  /// Hapus session (logout)
  static Future<void> clearSession() async {
    await storage.delete(key: 'login_timestamp');
    await storage.delete(key: 'last_activity');
    await storage.delete(key: 'token');
    await storage.delete(key: 'refresh_token');
    await storage.delete(key: 'name');
    await storage.delete(key: 'email');
    await storage.delete(key: 'account_id');
    // Jangan hapus saved_email, preferensi, dan setting lainnya
  }

  /// Force logout jika session expired
  static Future<void> logoutIfExpired(BuildContext context) async {
    final isValid = await isSessionValid();
    if (!isValid && context.mounted) {
      await clearSession();

      Navigator.pushAndRemoveUntil(
        context,
        MaterialPageRoute(builder: (_) => const LoginPage()),
        (route) => false,
      );

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Sesi telah berakhir. Silakan login kembali.'),
          backgroundColor: Colors.red,
          duration: Duration(seconds: 4),
        ),
      );
    }
  }
}

// Enum untuk status session
enum SessionStatus {
  valid, // > 5 menit
  warning, // 2-5 menit
  critical, // < 2 menit
  expired, // 0 menit
  invalid, // tidak ada session
}
