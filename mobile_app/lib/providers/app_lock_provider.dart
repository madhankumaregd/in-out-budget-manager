import 'dart:async';
import 'package:flutter/foundation.dart';
import '../services/session_security_service.dart';

/// Manages optional device-credential/biometric App Lock with a 1-minute
/// background grace period and cold-start protection.
class AppLockProvider extends ChangeNotifier {
  final SessionSecurityService _securityService;
  final DateTime Function() _clock;

  bool _isInitialized = false;
  bool _isEnabled = false;
  bool _isLocked = false;
  bool _isAuthenticating = false;
  DateTime? _backgroundedAt;
  DateTime? _suppressPauseUntil;
  String? _statusMessage;

  AppLockProvider({
    SessionSecurityService? securityService,
    DateTime Function()? clock,
    bool autoInit = true,
  })  : _securityService = securityService ?? SessionSecurityService.instance,
        _clock = clock ?? DateTime.now {
    if (autoInit) {
      unawaited(_init());
    } else {
      _isInitialized = true;
    }
  }

  bool get isInitialized => _isInitialized;
  bool get isEnabled => _isEnabled;
  bool get isLocked => _isLocked;
  bool get isAuthenticating => _isAuthenticating;
  String? get statusMessage => _statusMessage;

  /// True whenever app content should stay covered (while loading lock state
  /// on cold start or while actively locked).
  bool get shouldBlockScreen => !_isInitialized || (_isEnabled && _isLocked);

  Future<void> _init() async {
    final enabled = await _securityService.isAppLockEnabled();
    _isEnabled = enabled;
    _isLocked = enabled;
    _isInitialized = true;
    notifyListeners();

    if (_isEnabled && _isLocked) {
      await unlock();
    }
  }

  /// Enables or disables App Lock after verifying the device's default
  /// biometrics, pattern, PIN, or password.
  Future<({bool enabled, String? error})> setEnabled(bool enable) async {
    if (_isAuthenticating) {
      return (enabled: _isEnabled, error: null);
    }

    if (enable) {
      final supported = await _securityService.canAuthenticateWithDevice();
      if (!supported) {
        return (
          enabled: _isEnabled,
          error:
              'Please set up a device PIN, pattern, password, or biometrics in phone settings first.',
        );
      }
    }

    _isAuthenticating = true;
    notifyListeners();
    try {
      final res = await _securityService.authenticateWithDevice(
        reason: enable
            ? 'Verify device lock to enable IN & OUT App Lock'
            : 'Verify device lock to disable IN & OUT App Lock',
      );
      if (!res.authenticated) {
        return (
          enabled: _isEnabled,
          error: res.error ?? 'Device verification failed.',
        );
      }

      _isEnabled = enable;
      _isLocked = false;
      _backgroundedAt = null;
      _statusMessage = null;
      await _securityService.setAppLockEnabled(enable);
      return (enabled: _isEnabled, error: null);
    } finally {
      _suppressPauseUntil = _clock().add(const Duration(milliseconds: 600));
      _isAuthenticating = false;
      notifyListeners();
    }
  }

  /// Records the exact timestamp when the user leaves the app.
  void onAppPaused({DateTime? now}) {
    if (!_isEnabled || _isLocked || _isAuthenticating) return;
    final current = now ?? _clock();
    if (_suppressPauseUntil != null && current.isBefore(_suppressPauseUntil!)) {
      return;
    }
    _backgroundedAt ??= current;
  }

  /// Evaluates elapsed away time upon returning; locks immediately and prompts
  /// device authentication when away >= 1 minute, otherwise keeps session open.
  Future<void> onAppResumed({DateTime? now}) async {
    if (!_isEnabled) {
      _backgroundedAt = null;
      return;
    }
    if (_isAuthenticating) return;

    if (_isLocked) {
      return;
    }

    final pausedAt = _backgroundedAt;
    _backgroundedAt = null;

    if (SessionSecurityService.shouldRequireAppLockAfterBackground(
      backgroundedAt: pausedAt,
      now: now ?? _clock(),
    )) {
      _isLocked = true;
      _statusMessage = null;
      notifyListeners();
      await unlock();
    }
  }

  /// Prompts the OS default biometric / pattern / PIN / password lock screen.
  Future<bool> unlock() async {
    if (!_isEnabled || !_isLocked) return true;
    if (_isAuthenticating) return false;

    _isAuthenticating = true;
    _statusMessage = null;
    notifyListeners();

    try {
      final res = await _securityService.authenticateWithDevice(
        reason: 'Unlock IN & OUT using biometrics, pattern, PIN, or password',
      );
      if (res.authenticated) {
        _isLocked = false;
        _backgroundedAt = null;
        _statusMessage = null;
        return true;
      } else {
        _isLocked = true;
        _statusMessage =
            res.error ?? 'Authentication required to open IN & OUT.';
        return false;
      }
    } finally {
      _suppressPauseUntil = _clock().add(const Duration(milliseconds: 600));
      _isAuthenticating = false;
      notifyListeners();
    }
  }
}
