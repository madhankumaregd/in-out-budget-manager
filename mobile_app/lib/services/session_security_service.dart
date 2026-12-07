import 'package:flutter/foundation.dart' show kIsWeb, visibleForTesting;
import 'package:flutter/services.dart';
import 'package:local_auth/local_auth.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'notification_service.dart';

/// Manages 7-day continuous inactivity session expiry and optional device App Lock
/// (biometrics / pattern / PIN / password with a 1-minute away grace period).
class SessionSecurityService {
  static final SessionSecurityService instance =
      SessionSecurityService._internal();
  factory SessionSecurityService() => instance;
  SessionSecurityService._internal();

  @visibleForTesting
  SessionSecurityService.forTesting();

  static const Duration inactivityTimeout = Duration(days: 7);
  static const Duration appLockGracePeriod = Duration(minutes: 1);

  static const String _appLockKey = 'app_lock_enabled';
  static const String _sessionExpiredKey = 'session_expired_notice';
  static String _lastActiveKey(String userId) => 'last_active_at_ms_$userId';

  final LocalAuthentication _localAuth = LocalAuthentication();

  /// Returns `true` when [lastActiveAt] exists and [now] is at least [limit]
  /// (default 7 days) past the user's most recent recorded activity.
  static bool isInactiveSessionExpired({
    required DateTime? lastActiveAt,
    required DateTime now,
    Duration limit = inactivityTimeout,
  }) {
    if (lastActiveAt == null) return false;
    final elapsed = now.difference(lastActiveAt);
    return elapsed >= limit;
  }

  /// Returns `true` when [backgroundedAt] is non-null and the user has been
  /// away for at least [gracePeriod] (default 1 minute) — or if the system
  /// clock jumped backward.
  static bool shouldRequireAppLockAfterBackground({
    required DateTime? backgroundedAt,
    required DateTime now,
    Duration gracePeriod = appLockGracePeriod,
  }) {
    if (backgroundedAt == null) return false;
    final elapsed = now.difference(backgroundedAt);
    return elapsed.isNegative || elapsed >= gracePeriod;
  }

  // ── 7-Day Continuous Inactivity Tracking ─────────────────────────────────

  Future<DateTime?> getLastActiveAt(String userId) async {
    if (userId.isEmpty) return null;
    try {
      final prefs = await SharedPreferences.getInstance();
      final ms = prefs.getInt(_lastActiveKey(userId));
      if (ms == null || ms <= 0) return null;
      return DateTime.fromMillisecondsSinceEpoch(ms);
    } catch (_) {
      return null;
    }
  }

  Future<void> recordActivity(
    String userId, {
    DateTime? now,
    bool scheduleReminder = true,
  }) async {
    if (userId.isEmpty) return;
    final timestamp = now ?? DateTime.now();
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setInt(
        _lastActiveKey(userId),
        timestamp.millisecondsSinceEpoch,
      );
    } catch (_) {}

    if (scheduleReminder) {
      await NotificationService.instance.scheduleSessionExpiryNotification(
        expiresAt: timestamp.add(inactivityTimeout),
      );
    }
  }

  Future<void> clearActivity(String userId) async {
    if (userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.remove(_lastActiveKey(userId));
    } catch (_) {}
  }

  Future<bool> getSessionExpiredFlag() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_sessionExpiredKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setSessionExpiredFlag(bool value) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      if (value) {
        await prefs.setBool(_sessionExpiredKey, true);
      } else {
        await prefs.remove(_sessionExpiredKey);
      }
    } catch (_) {}
  }

  // ── Device App Lock (Biometrics / Pattern / PIN / Password) ──────────────

  Future<bool> isAppLockEnabled() async {
    try {
      final prefs = await SharedPreferences.getInstance();
      return prefs.getBool(_appLockKey) ?? false;
    } catch (_) {
      return false;
    }
  }

  Future<void> setAppLockEnabled(bool enabled) async {
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setBool(_appLockKey, enabled);
    } catch (_) {}
  }

  Future<bool> canAuthenticateWithDevice() async {
    if (kIsWeb) return false;
    try {
      return await _localAuth.isDeviceSupported();
    } catch (_) {
      return false;
    }
  }

  Future<({bool authenticated, String? error})> authenticateWithDevice({
    required String reason,
  }) async {
    if (kIsWeb) {
      return (
        authenticated: false,
        error: 'Device lock is only supported on mobile devices.',
      );
    }
    try {
      final supported = await _localAuth.isDeviceSupported();
      if (!supported) {
        return (
          authenticated: false,
          error:
              'Please set up a device PIN, pattern, password, or biometrics in phone settings first.',
        );
      }

      // biometricOnly: false allows fingerprint/face AND pattern/PIN/password fallback
      final success = await _localAuth.authenticate(
        localizedReason: reason,
        biometricOnly: false,
        persistAcrossBackgrounding: true,
        sensitiveTransaction: true,
      );

      if (success) {
        return (authenticated: true, error: null);
      }
      return (
        authenticated: false,
        error: 'Authentication cancelled. Tap Unlock to try again.',
      );
    } on LocalAuthException catch (e) {
      switch (e.code) {
        case LocalAuthExceptionCode.noCredentialsSet:
        case LocalAuthExceptionCode.noBiometricsEnrolled:
        case LocalAuthExceptionCode.noBiometricHardware:
          return (
            authenticated: false,
            error:
                'No device PIN, pattern, password, or biometrics enrolled on this phone.',
          );
        case LocalAuthExceptionCode.temporaryLockout:
        case LocalAuthExceptionCode.biometricLockout:
          return (
            authenticated: false,
            error: 'Too many failed attempts. Wait a moment and try again.',
          );
        case LocalAuthExceptionCode.userCanceled:
        case LocalAuthExceptionCode.systemCanceled:
        case LocalAuthExceptionCode.timeout:
          return (
            authenticated: false,
            error: 'Authentication cancelled. Tap Unlock to continue.',
          );
        default:
          return (
            authenticated: false,
            error: e.description ?? 'Device authentication failed.',
          );
      }
    } on PlatformException catch (e) {
      return (
        authenticated: false,
        error: e.message ?? 'Unable to verify device credentials.',
      );
    } catch (_) {
      return (
        authenticated: false,
        error: 'Unable to verify device credentials.',
      );
    }
  }
}
