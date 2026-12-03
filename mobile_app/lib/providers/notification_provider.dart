import 'dart:async';
import 'package:flutter/material.dart';
import '../models/notification_model.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../services/notification_service.dart';

class NotificationProvider extends ChangeNotifier {
  final NotificationService _service = NotificationService();

  String? _userId;
  StreamSubscription<List<NotificationModel>>? _sub;
  StreamSubscription<String>? _cacheSub;
  List<NotificationModel> _notifications = [];
  final Set<String> _shownNotificationIds = {};
  bool _isLoading = false;
  DateTime? _lastEvaluation;

  List<NotificationModel> get notifications => _notifications;
  bool get isLoading => _isLoading;
  int get unreadCount => _notifications.where((n) => !n.read).length;

  void setUser(String? userId) {
    if (_userId == userId) return;
    _userId = userId;

    _sub?.cancel();
    _cacheSub?.cancel();
    if (userId != null && userId.isNotEmpty) {
      _isLoading = true;
      notifyListeners();

      // Ensure the offline daily 7:00 PM schedule is always armed
      unawaited(_service.scheduleDaily7PmNotification());

      // Warm start from offline local cache so old notifications are visible immediately
      _loadWarmCache(userId);

      // Refresh immediately whenever offline/local cache mutates
      _cacheSub = _service.cacheChanges.listen((changedUid) {
        if (changedUid == _userId) {
          _refreshFromCache(changedUid);
        }
      });

      _sub = _service.streamNotifications(userId).listen((items) async {
        final cached = await _service.loadCachedNotifications(userId);
        final merged = _service.mergeNotifications(
          remoteItems: items,
          cachedItems: cached,
        );

        // Pushes newly arrived unread notifications to Android system status bar
        final now = DateTime.now();
        for (final item in merged) {
          if (!item.read &&
              !_shownNotificationIds.contains(item.id) &&
              !_service.consumeRecentlyShown(item.id) &&
              now.difference(item.createdAt).inHours < 24) {
            _shownNotificationIds.add(item.id);
            _service.showSystemNotification(
              title: item.title,
              body: item.message,
              id: item.id.hashCode.abs().remainder(100000),
            );
          }
        }

        _notifications = merged;
        _isLoading = false;
        notifyListeners();
        await _service.saveCachedNotifications(userId, merged);
      }, onError: (err) async {
        // Keep cached offline notifications intact if Firestore fails or is offline
        final cached = await _service.loadCachedNotifications(userId);
        if (_userId == userId) {
          _notifications = cached;
          _isLoading = false;
          notifyListeners();
        }
      });
    } else {
      _notifications = [];
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _loadWarmCache(String userId) async {
    await _service.syncDaily7PmHistoryIfDue(userId);
    final cached = await _service.loadCachedNotifications(userId);
    if (_userId != userId) return;

    // Never re-buzz already-stored notifications across cold starts
    for (final item in cached) {
      _shownNotificationIds.add(item.id);
    }

    if (cached.isNotEmpty) {
      _notifications = cached;
      _isLoading = false;
      notifyListeners();
    }
  }

  Future<void> _refreshFromCache(String userId) async {
    final cached = await _service.loadCachedNotifications(userId);
    if (_userId != userId) return;
    _notifications = cached;
    notifyListeners();
  }

  Future<bool> requestPermission() async {
    return await _service.requestNotificationPermission();
  }

  /// Triggers intelligent notifications check (throttled to once every 15 seconds)
  Future<void> evaluate({
    required List<AccountModel> accounts,
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
  }) async {
    if (_userId == null || _userId!.isEmpty) return;

    final now = DateTime.now();
    if (_lastEvaluation != null &&
        now.difference(_lastEvaluation!).inSeconds < 15) {
      return;
    }
    _lastEvaluation = now;

    await _service.evaluateAndSyncNotifications(
      userId: _userId!,
      accounts: accounts,
      transactions: transactions,
      currencySymbol: currencySymbol,
    );
  }

  Future<void> markAsRead(String notificationId) async {
    if (_userId == null) return;
    _notifications = _notifications
        .map((n) => n.id == notificationId ? n.copyWith(read: true) : n)
        .toList();
    notifyListeners();
    await _service.markAsRead(_userId!, notificationId);
  }

  Future<void> markAllAsRead() async {
    if (_userId == null) return;
    _notifications =
        _notifications.map((n) => n.copyWith(read: true)).toList();
    notifyListeners();
    await _service.markAllAsRead(_userId!);
  }

  Future<void> deleteNotification(String notificationId) async {
    if (_userId == null) return;
    _notifications =
        _notifications.where((n) => n.id != notificationId).toList();
    notifyListeners();
    await _service.deleteNotification(_userId!, notificationId);
  }

  Future<void> clearAll() async {
    if (_userId == null) return;
    _notifications = [];
    notifyListeners();
    await _service.clearAll(_userId!);
  }

  @override
  void dispose() {
    _sub?.cancel();
    _cacheSub?.cancel();
    super.dispose();
  }
}
