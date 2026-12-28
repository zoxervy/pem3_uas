import 'package:flutter/foundation.dart';

/// Pengaturan pengisian otomatis password akun demo pada halaman login.
///
/// Secara bawaan fitur ini NONAKTIF pada build biasa dan SELALU dinonaktifkan
/// pada build rilis (`kReleaseMode`), sehingga password fixture dari
/// `backend/seed.sql` tidak ikut terkompilasi ke build produksi.
///
/// Untuk mengaktifkan pada pengembangan lokal:
/// `flutter run -d chrome --dart-define=DEMO_AUTOFILL_PASSWORD=true`
class DemoLoginConfig {
  /// Opt-in compile-time: hanya aktif di build non-rilis dengan flag eksplisit.
  static const bool compileTimeEnabled =
      !kReleaseMode && bool.fromEnvironment('DEMO_AUTOFILL_PASSWORD');

  /// Mengembalikan `true` hanya jika opt-in compile-time aktif, dan pada build
  /// web host berasal dari localhost/loopback.
  static bool isPasswordAutofillEnabled({
    @visibleForTesting bool? compileTimeOverride,
    @visibleForTesting bool? isWebOverride,
    @visibleForTesting Uri? baseUriOverride,
  }) {
    final optIn = compileTimeOverride ?? compileTimeEnabled;
    if (!optIn) return false;
    final web = isWebOverride ?? kIsWeb;
    if (!web) return true;
    final uri = baseUriOverride ?? Uri.base;
    return isLoopbackHost(uri.host);
  }

  /// Memeriksa apakah [host] merupakan alamat loopback lokal.
  static bool isLoopbackHost(String host) {
    final normalized = host.trim().toLowerCase();
    return normalized == 'localhost' ||
        normalized == '127.0.0.1' ||
        normalized == '::1' ||
        normalized == '[::1]' ||
        normalized.endsWith('.localhost');
  }

  /// Password fixture akun demo sesuai `backend/seed.sql`.
  ///
  /// Dijaga konstanta compile-time [compileTimeEnabled] agar seluruh string
  /// password tereliminasi oleh compiler pada build biasa maupun build rilis.
  static String? demoPasswordFor(String username) {
    if (!compileTimeEnabled) return null;
    return switch (username) {
      'admin' => 'admin123',
      'sari' => 'kasir123',
      'rina' || 'budi' => 'waitress123',
      _ => null,
    };
  }
}
