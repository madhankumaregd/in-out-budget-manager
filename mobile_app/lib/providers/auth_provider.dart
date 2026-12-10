import 'dart:async';
import 'package:flutter/material.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../services/auth_service.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../services/session_security_service.dart';
import '../models/user_profile_model.dart';
import '../core/constants/app_constants.dart';
import 'theme_provider.dart';

class AuthProvider extends ChangeNotifier {
  final AuthService _authService = AuthService();
  final FirestoreService _firestoreService = FirestoreService();
  final SessionSecurityService _securityService = SessionSecurityService.instance;
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  User? _currentUser;
  UserProfileModel? _userProfile;
  StreamSubscription<User?>? _authSub;
  StreamSubscription<UserProfileModel?>? _profileSub;
  StreamSubscription<DocumentSnapshot>? _adminConfigSub;
  Timer? _inactivityTimer;
  List<String> _authorizedAdmins = [AppConstants.defaultPrimaryAdmin.toLowerCase()];

  bool _isBootstrapping = true;
  bool _isLoading = false;
  bool _authOperationInProgress = false;
  bool _checkingInactivity = false;
  String? _errorMessage;
  bool _accountDisabledNotice = false;
  bool _sessionExpiredNotice = false;
  DateTime? _lastActivityWriteAt;

  User? get currentUser => _currentUser;
  UserProfileModel? get userProfile => _userProfile;
  bool get isInitializing => _isBootstrapping;
  bool get isLoading => _isBootstrapping || _isLoading;
  bool get isAuthenticated => _currentUser != null;
  String? get errorMessage => _errorMessage;
  bool get accountDisabledNotice => _accountDisabledNotice;
  bool get sessionExpiredNotice => _sessionExpiredNotice;
  List<String> get authorizedAdmins => _authorizedAdmins;

  String get currencySymbol =>
      _userProfile?.currencySymbol ??
      AppConstants.getCurrencySymbol(_userProfile?.currency ?? 'INR');

  String _primaryAdmin = AppConstants.defaultPrimaryAdmin.toLowerCase();
  String? _adminConfigUid;
  int _adminConfigGeneration = 0;

  static bool isVerifiedAdminEmail({
    required String? email,
    String? uid,
    required bool emailVerified,
    String primaryAdmin = AppConstants.defaultPrimaryAdmin,
    required List<String> authorizedAdmins,
  }) {
    if (!emailVerified) return false;
    final cleanEmail = email?.toLowerCase().trim() ?? '';
    final cleanUid = uid?.toLowerCase().trim() ?? '';
    if (cleanEmail.isEmpty && cleanUid.isEmpty) return false;
    if (cleanEmail.isNotEmpty &&
        cleanEmail == AppConstants.defaultPrimaryAdmin.toLowerCase()) {
      return true;
    }
    final cleanPrimary = primaryAdmin.toLowerCase().trim();
    if (cleanPrimary.isNotEmpty &&
        ((cleanEmail.isNotEmpty && cleanEmail == cleanPrimary) ||
            (cleanUid.isNotEmpty && cleanUid == cleanPrimary))) {
      return true;
    }
    return authorizedAdmins.any((e) {
      final cleanEntry = e.toLowerCase().trim();
      if (cleanEntry.isEmpty) return false;
      return (cleanEmail.isNotEmpty && cleanEntry == cleanEmail) ||
          (cleanUid.isNotEmpty && cleanEntry == cleanUid);
    });
  }

  bool get isUserAdmin {
    final user = _currentUser;
    if (user == null) return false;
    return isVerifiedAdminEmail(
      email: user.email,
      uid: user.uid,
      emailVerified: user.emailVerified,
      primaryAdmin: _primaryAdmin,
      authorizedAdmins: _authorizedAdmins,
    );
  }

  bool _isProfileDisabled(UserProfileModel? profile) =>
      profile != null && (profile.disabled || profile.status == 'disabled');

  bool get isUserDisabled =>
      _accountDisabledNotice || _isProfileDisabled(_userProfile);

  bool get needsOnboarding {
    if (_currentUser == null) return false;
    if (!_currentUser!.emailVerified) return true;
    if (_userProfile == null) return true;
    if (_userProfile!.phone == null || _userProfile!.phone!.isEmpty) return true;
    if (_userProfile!.displayName.isEmpty) return true;
    return false;
  }

  AuthProvider() {
    _init();
  }

  void _applyAdminConfigData(Map<String, dynamic>? data) {
    final rootDefault = AppConstants.defaultPrimaryAdmin.toLowerCase().trim();
    var resolvedPrimary = rootDefault;
    final emails = <String>{rootDefault};

    if (data != null) {
      if (data['primaryAdmin'] is String) {
        final p = (data['primaryAdmin'] as String).toLowerCase().trim();
        if (p.isNotEmpty) {
          resolvedPrimary = p;
          emails.add(p);
        }
      }
      if (data['adminEmails'] is List) {
        for (final e in (data['adminEmails'] as List)) {
          if (e is String && e.trim().isNotEmpty) {
            emails.add(e.toLowerCase().trim());
          }
        }
      }
    }

    final nextList = emails.toList()..sort();
    final currentSorted = List<String>.from(_authorizedAdmins)..sort();
    final changed = resolvedPrimary != _primaryAdmin ||
        nextList.length != currentSorted.length ||
        !List.generate(
          nextList.length,
          (i) => nextList[i] == currentSorted[i],
        ).every((same) => same);

    _primaryAdmin = resolvedPrimary;
    _authorizedAdmins = nextList;
    if (changed) {
      notifyListeners();
    }
  }

  void _resetAdminConfig({bool notify = true}) {
    _adminConfigGeneration++;
    _adminConfigUid = null;
    _adminConfigSub?.cancel();
    _adminConfigSub = null;
    final rootDefault = AppConstants.defaultPrimaryAdmin.toLowerCase().trim();
    final changed = _primaryAdmin != rootDefault ||
        _authorizedAdmins.length != 1 ||
        _authorizedAdmins.first != rootDefault;
    _primaryAdmin = rootDefault;
    _authorizedAdmins = [rootDefault];
    if (notify && changed) {
      notifyListeners();
    }
  }

  void _attachAdminConfigStream(User user) {
    if (_adminConfigUid == user.uid && _adminConfigSub != null) {
      return;
    }
    _resetAdminConfig(notify: false);
    _adminConfigUid = user.uid;
    final generation = _adminConfigGeneration;

    // Force an authoritative server check so stale offline persistence never
    // preserves admin privileges after revocation.
    unawaited(refreshAdminConfig(expectedUid: user.uid, generation: generation));

    _adminConfigSub = _firestore
        .collection('adminConfig')
        .doc('settings')
        .snapshots(includeMetadataChanges: true)
        .listen(
      (snap) {
        if (_currentUser?.uid != user.uid ||
            _adminConfigGeneration != generation) {
          return;
        }
        // Ignore stale local cache emissions; only trust server-confirmed state
        // so revoked admins never see cached elevated access.
        if (snap.metadata.isFromCache) return;
        _applyAdminConfigData(snap.exists ? snap.data() : null);
      },
      onError: (_) {
        if (_currentUser?.uid != user.uid ||
            _adminConfigGeneration != generation) {
          return;
        }
        _applyAdminConfigData(null);
      },
    );
  }

  Future<void> refreshAdminConfig({
    String? expectedUid,
    int? generation,
  }) async {
    final uid = expectedUid ?? _currentUser?.uid;
    if (uid == null) return;
    final expectedGen = generation ?? _adminConfigGeneration;
    try {
      final serverSnap = await _firestore
          .collection('adminConfig')
          .doc('settings')
          .get(const GetOptions(source: Source.server));
      if (_currentUser?.uid != uid || _adminConfigGeneration != expectedGen) {
        return;
      }
      _applyAdminConfigData(serverSnap.exists ? serverSnap.data() : null);
    } catch (_) {
      // Offline: keep fail-closed defaults for non-root users; live snapshot
      // listener will update as soon as connectivity resumes.
    }
  }

  void _init() {
    unawaited(_restoreSessionExpiredFlag());

    _authSub = _authService.authStateChanges.listen((user) async {
      _currentUser = user;
      if (_authOperationInProgress) {
        return;
      }
      _profileSub?.cancel();

      if (user != null) {
        final expired = await _checkAndHandleInactivity(user);
        if (expired || _currentUser?.uid != user.uid) {
          return;
        }
        _attachAdminConfigStream(user);
        _attachProfileStream(user);
        _startInactivityMonitor();
      } else {
        _inactivityTimer?.cancel();
        _inactivityTimer = null;
        _resetAdminConfig(notify: false);
        _userProfile = null;
        _isBootstrapping = false;
        _isLoading = false;
        notifyListeners();
      }
    });
  }

  Future<void> _restoreSessionExpiredFlag() async {
    final flagged = await _securityService.getSessionExpiredFlag();
    if (flagged && _currentUser == null) {
      _sessionExpiredNotice = true;
      notifyListeners();
    }
  }

  void _startInactivityMonitor() {
    _inactivityTimer?.cancel();
    _inactivityTimer = Timer.periodic(
      const Duration(minutes: 5),
      (_) => unawaited(checkInactivityAndExpireIfNeeded()),
    );
  }

  Future<bool> _checkAndHandleInactivity(User user) async {
    final now = DateTime.now();
    final lastActive = await _securityService.getLastActiveAt(user.uid);
    if (lastActive != null &&
        SessionSecurityService.isInactiveSessionExpired(
          lastActiveAt: lastActive,
          now: now,
        )) {
      await _expireInactiveSession(user.uid);
      return true;
    }

    await _markActivityRecorded(user.uid, now: now, force: true);
    return false;
  }

  Future<bool> checkInactivityAndExpireIfNeeded() async {
    final user = _currentUser;
    if (user == null || _authOperationInProgress || _checkingInactivity) {
      return false;
    }
    _checkingInactivity = true;
    try {
      final lastActive = await _securityService.getLastActiveAt(user.uid);
      if (lastActive != null &&
          SessionSecurityService.isInactiveSessionExpired(
            lastActiveAt: lastActive,
            now: DateTime.now(),
          )) {
        await _expireInactiveSession(user.uid);
        return true;
      }
      return false;
    } finally {
      _checkingInactivity = false;
    }
  }

  void touchUserActivity({bool force = false}) {
    final user = _currentUser;
    if (user == null || _authOperationInProgress) return;
    final now = DateTime.now();
    if (!force &&
        _lastActivityWriteAt != null &&
        now.difference(_lastActivityWriteAt!) < const Duration(seconds: 30)) {
      return;
    }
    unawaited(_markActivityRecorded(user.uid, now: now, force: force));
  }

  Future<void> _markActivityRecorded(
    String userId, {
    DateTime? now,
    bool force = false,
  }) async {
    final ts = now ?? DateTime.now();
    if (!force &&
        _lastActivityWriteAt != null &&
        ts.difference(_lastActivityWriteAt!) < const Duration(seconds: 30)) {
      return;
    }
    _lastActivityWriteAt = ts;
    await _securityService.recordActivity(userId, now: ts);
  }

  Future<void> _expireInactiveSession(String userId) async {
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _lastActivityWriteAt = null;
    _sessionExpiredNotice = true;
    await _securityService.setSessionExpiredFlag(true);
    await _securityService.clearActivity(userId);
    await NotificationService.instance.notifySessionExpired(userId);
    await _safeForceSignOut();
  }

  Future<void> dismissSessionExpiredNotice() async {
    _sessionExpiredNotice = false;
    await _securityService.setSessionExpiredFlag(false);
    notifyListeners();
  }

  void _attachProfileStream(User user) {
    _attachAdminConfigStream(user);
    _profileSub?.cancel();
    _profileSub = _firestoreService.getUserProfileStream(user.uid).listen(
      (profile) async {
        // Ignore late events if user already changed or signed out.
        if (_currentUser?.uid != user.uid) return;

        if (_isProfileDisabled(profile)) {
          // Confirm against Firestore server before locking out so stale cached
          // snapshots from before an admin reactivation never block login.
          try {
            final serverProfile =
                await _firestoreService.getUserProfileFromServer(user.uid);
            if (_currentUser?.uid != user.uid) return;
            if (serverProfile != null && !_isProfileDisabled(serverProfile)) {
              _accountDisabledNotice = false;
              _userProfile = serverProfile;
              _isBootstrapping = false;
              _isLoading = false;
              notifyListeners();
              return;
            }
          } catch (_) {
            // Offline or unreadable: fall through to fail closed.
          }

          await _forceDisabledSignOut();
          return;
        }

        if (profile != null) {
          _accountDisabledNotice = false;
        }
        _userProfile = profile;
        _isBootstrapping = false;
        _isLoading = false;
        notifyListeners();
      },
      onError: (_) {
        _isBootstrapping = false;
        _isLoading = false;
        notifyListeners();
      },
    );
  }

  Future<void> _forceDisabledSignOut() async {
    _accountDisabledNotice = true;
    await _safeForceSignOut();
  }

  Future<void> _safeForceSignOut() async {
    _resetAdminConfig(notify: false);
    await _profileSub?.cancel();
    _profileSub = null;
    try {
      await _authService.signOut();
    } catch (_) {}
    _currentUser = null;
    _userProfile = null;
    _isBootstrapping = false;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> reloadUser() async {
    if (_currentUser != null) {
      await _currentUser!.reload();
      _currentUser = _authService.currentUser;
      notifyListeners();
    }
  }

  Future<void> addCustomCategory(String category, String type) async {
    if (_currentUser == null) return;
    await _firestoreService.addCustomCategory(_currentUser!.uid, category, type);
    notifyListeners();
  }

  Future<int> renameCategory({
    required String type,
    required String oldCategory,
    required String newCategory,
  }) async {
    if (_currentUser == null) return 0;
    final updatedCount = await _firestoreService.renameCategory(
      userId: _currentUser!.uid,
      type: type,
      oldCategory: oldCategory,
      newCategory: newCategory,
    );
    notifyListeners();
    return updatedCount;
  }

  void clearDisabledNotice() {
    _accountDisabledNotice = false;
    notifyListeners();
  }

  Future<void> dismissDisabledNotice() async {
    _accountDisabledNotice = false;
    if (_currentUser != null || _authService.currentUser != null) {
      await signOut();
      return;
    }
    notifyListeners();
  }

  Future<bool> checkEmailVerified() async {
    if (_currentUser == null) return false;
    await _currentUser!.reload();
    _currentUser = _authService.currentUser;
    notifyListeners();
    return _currentUser?.emailVerified ?? false;
  }

  Future<bool> updatePhone(String fullPhone) async {
    if (_currentUser == null) return false;
    try {
      await _firestoreService.updateUserProfile(_currentUser!.uid, {'phone': fullPhone});
      return true;
    } catch (e) {
      _errorMessage = _formatUnexpectedAuthError(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> _verifyServerProfileAndAttach(User user) async {
    UserProfileModel? serverProfile;
    try {
      serverProfile = await _firestoreService.getUserProfileFromServer(user.uid);
    } catch (_) {
      await _safeForceSignOut();
      rethrow;
    }

    if (_isProfileDisabled(serverProfile)) {
      _accountDisabledNotice = true;
      await _safeForceSignOut();
      throw Exception(
        'Your account has been deactivated by the system administrator. Please reach out to ${AppConstants.defaultPrimaryAdmin} for assistance.',
      );
    }

    _accountDisabledNotice = false;
    _sessionExpiredNotice = false;
    unawaited(_securityService.setSessionExpiredFlag(false));
    _currentUser = user;
    _userProfile = serverProfile;
    await _markActivityRecorded(user.uid, force: true);
    _startInactivityMonitor();
    _attachProfileStream(user);
    _isBootstrapping = false;
    _isLoading = false;
    notifyListeners();
  }

  Future<void> signIn(String email, String password) async {
    _authOperationInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _accountDisabledNotice = false;
    _sessionExpiredNotice = false;
    notifyListeners();

    try {
      final credential =
          await _authService.signInWithEmailAndPassword(email, password);
      final user = credential.user ?? _authService.currentUser;
      if (user == null) {
        throw Exception('Authentication failed. Please try again.');
      }
      await _verifyServerProfileAndAttach(user);
    } on FirebaseAuthException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyAuthError(e.code);
      notifyListeners();
      throw Exception(_errorMessage);
    } on FirebaseException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyFirestoreError(e);
      notifyListeners();
      throw Exception(_errorMessage);
    } catch (e) {
      await _safeForceSignOut();
      _errorMessage = _formatUnexpectedAuthError(e);
      notifyListeners();
      rethrow;
    } finally {
      _authOperationInProgress = false;
    }
  }

  Future<bool> signInWithGoogle() async {
    _authOperationInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _accountDisabledNotice = false;
    _sessionExpiredNotice = false;
    notifyListeners();

    try {
      final credential = await _authService.signInWithGoogle();
      if (credential == null) {
        _isLoading = false;
        notifyListeners();
        return false;
      }
      final user = credential.user ?? _authService.currentUser;
      if (user == null) {
        throw Exception('Google sign-in did not return an authenticated account.');
      }
      if (_authService.lastSignInCreatedNewAccount) {
        await ThemeProvider.markPendingNewAccountDefaults();
      }
      await _verifyServerProfileAndAttach(user);
      return true;
    } on FirebaseAuthException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyAuthError(e.code);
      notifyListeners();
      throw Exception(_errorMessage);
    } on FirebaseException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyFirestoreError(e);
      notifyListeners();
      throw Exception(_errorMessage);
    } catch (e) {
      await _safeForceSignOut();
      _errorMessage = _formatUnexpectedAuthError(e);
      notifyListeners();
      rethrow;
    } finally {
      _authOperationInProgress = false;
    }
  }

  Future<void> signUp({
    required String email,
    required String password,
    String? displayName,
  }) async {
    _authOperationInProgress = true;
    _isLoading = true;
    _errorMessage = null;
    _accountDisabledNotice = false;
    _sessionExpiredNotice = false;
    notifyListeners();

    try {
      final credential = await _authService.createUserWithEmailAndPassword(
        email: email,
        password: password,
        displayName: displayName,
      );
      final user = credential.user ?? _authService.currentUser;
      if (user != null) {
        await ThemeProvider.markPendingNewAccountDefaults();
        _currentUser = user;
        await _securityService.setSessionExpiredFlag(false);
        await _markActivityRecorded(user.uid, force: true);
        _startInactivityMonitor();
        _attachProfileStream(user);
      }
      _isLoading = false;
      notifyListeners();
    } on FirebaseAuthException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyAuthError(e.code);
      notifyListeners();
      throw Exception(_errorMessage);
    } on FirebaseException catch (e) {
      await _safeForceSignOut();
      _errorMessage = _getFriendlyFirestoreError(e);
      notifyListeners();
      throw Exception(_errorMessage);
    } catch (e) {
      await _safeForceSignOut();
      _errorMessage = _formatUnexpectedAuthError(e);
      notifyListeners();
      rethrow;
    } finally {
      _authOperationInProgress = false;
    }
  }

  Future<void> resetPassword(String email) async {
    try {
      await _authService.sendPasswordResetEmail(email);
    } on FirebaseAuthException catch (e) {
      throw Exception(_getFriendlyAuthError(e.code));
    }
  }

  Future<bool> updateProfile({
    String? displayName,
    String? phone,
    String? currency,
  }) async {
    if (_currentUser == null) return false;
    try {
      final updates = <String, dynamic>{};
      if (displayName != null) updates['displayName'] = displayName.trim();
      if (phone != null) updates['phone'] = phone.trim();
      if (currency != null) {
        updates['currency'] = currency;
        updates['currencySymbol'] = AppConstants.getCurrencySymbol(currency);
      }

      await _firestoreService.updateUserProfile(_currentUser!.uid, updates);
      return true;
    } catch (e) {
      _errorMessage = _formatUnexpectedAuthError(e);
      notifyListeners();
      return false;
    }
  }

  Future<void> signOut() async {
    final uid = _currentUser?.uid;
    _inactivityTimer?.cancel();
    _inactivityTimer = null;
    _lastActivityWriteAt = null;
    _accountDisabledNotice = false;
    _sessionExpiredNotice = false;
    await _securityService.setSessionExpiredFlag(false);
    if (uid != null && uid.isNotEmpty) {
      await _securityService.clearActivity(uid);
    }
    await NotificationService.instance.cancelSessionExpiryNotification();
    await _safeForceSignOut();
  }

  String _getFriendlyFirestoreError(FirebaseException e) {
    if (e.code == 'permission-denied') {
      return 'Unable to verify your account session right now. Please try signing in again.';
    }
    if (e.code == 'unavailable') {
      return 'Network unavailable: Please check your internet connection and try again.';
    }
    return e.message ?? 'Unable to reach your account profile. Please try again.';
  }

  String _formatUnexpectedAuthError(Object e) {
    return e.toString().replaceFirst('Exception: ', '');
  }

  String _getFriendlyAuthError(String code) {
    switch (code) {
      case 'user-not-found':
        return 'User ID not found: No account is registered with this email address.';
      case 'wrong-password':
        return 'Password mismatch: Incorrect password for this User ID.';
      case 'invalid-credential':
      case 'INVALID_LOGIN_CREDENTIALS':
        return 'Invalid credentials: User ID (email) not found or password mismatch. Verify both fields or reset password.';
      case 'user-disabled':
        return 'This account has been deactivated by the administrator.';
      case 'email-already-in-use':
        return 'An account already exists with this User ID (email). Sign in instead.';
      case 'weak-password':
        return 'Password must be at least 6 characters long.';
      case 'invalid-email':
        return 'Invalid User ID: Please enter a valid email address.';
      case 'too-many-requests':
        return 'Too many failed sign-in attempts. Please wait a moment or reset your password.';
      case 'network-request-failed':
        return 'Network error: Please check your internet connection and try again.';
      default:
        return 'Authentication failed ($code). Please check your credentials and try again.';
    }
  }

  @override
  void dispose() {
    _inactivityTimer?.cancel();
    _adminConfigSub?.cancel();
    _authSub?.cancel();
    _profileSub?.cancel();
    super.dispose();
  }
}
