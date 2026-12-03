import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/notification_model.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../providers/budget_provider.dart';

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  factory NotificationService() => instance;
  NotificationService._internal();

  static const int daily7PmNotificationId = 70019;
  static const int _maxCachedNotifications = 200;

  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _cacheChangeController =
      StreamController<String>.broadcast();
  final Set<String> _recentlyShownIds = {};

  bool _isLocalInitialized = false;
  bool _isTimeZoneInitialized = false;

  /// Emits `userId` whenever the local notification cache changes (e.g. offline writes).
  Stream<String> get cacheChanges => _cacheChangeController.stream;

  /// Returns true once if [id] already triggered a heads-up banner directly.
  bool consumeRecentlyShown(String id) => _recentlyShownIds.remove(id);

  String _cacheKey(String userId) => 'cached_notifs_$userId';

  void _initLocalTimeZone() {
    if (_isTimeZoneInitialized) return;
    try {
      tz_data.initializeTimeZones();
      final now = DateTime.now();
      final targetOffsetMs = now.timeZoneOffset.inMilliseconds;
      final tzName = now.timeZoneName;

      tz.Location? matched;
      if (tz.timeZoneDatabase.locations.containsKey(tzName)) {
        matched = tz.timeZoneDatabase.locations[tzName];
      }

      if (matched == null) {
        final nowMs = now.millisecondsSinceEpoch;
        for (final loc in tz.timeZoneDatabase.locations.values) {
          final zone = loc.timeZone(nowMs);
          if (zone.offset.inMilliseconds == targetOffsetMs &&
              zone.abbreviation == tzName) {
            matched = loc;
            break;
          }
        }
        if (matched == null) {
          for (final loc in tz.timeZoneDatabase.locations.values) {
            if (loc.timeZone(nowMs).offset.inMilliseconds == targetOffsetMs) {
              matched = loc;
              break;
            }
          }
        }
      }

      if (matched != null) {
        tz.setLocalLocation(matched);
      }
      _isTimeZoneInitialized = true;
    } catch (_) {
      // Safe fallback
    }
  }

  /// Initialize local notification channels, timezones, and daily 7 PM schedule.
  Future<void> initLocalNotifications() async {
    _initLocalTimeZone();
    if (_isLocalInitialized) return;

    try {
      const androidSettings =
          AndroidInitializationSettings('@drawable/ic_notification');
      const iosSettings = DarwinInitializationSettings(
        requestAlertPermission: false,
        requestBadgePermission: false,
        requestSoundPermission: false,
      );

      const initSettings = InitializationSettings(
        android: androidSettings,
        iOS: iosSettings,
      );

      await _localNotifications.initialize(
        settings: initSettings,
        onDidReceiveNotificationResponse: (response) {
          // Reserved for notification tap navigation
        },
      );

      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        const alertsChannel = AndroidNotificationChannel(
          'in_out_alerts',
          'Financial Alerts & Security',
          description:
              'Low balance alerts, transaction updates, and security notifications',
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
        );
        await androidImplementation.createNotificationChannel(alertsChannel);

        const dailyChannel = AndroidNotificationChannel(
          'in_out_daily_reminder',
          'Daily 7 PM Financial Reminder',
          description:
              'Daily 7:00 PM check-in notification that works even offline',
          importance: Importance.max,
          enableVibration: true,
          playSound: true,
        );
        await androidImplementation.createNotificationChannel(dailyChannel);
      }

      _isLocalInitialized = true;
      await scheduleDaily7PmNotification();
    } catch (_) {
      // Safe fallback in environments without notification channels (e.g. tests)
    }
  }

  /// Schedules a repeating daily notification at sharply 7:00 PM local time.
  /// Runs natively via Android AlarmManager so it fires even offline and closed.
  Future<void> scheduleDaily7PmNotification() async {
    try {
      if (!_isLocalInitialized) {
        await initLocalNotifications();
        if (!_isLocalInitialized) return;
      }
      _initLocalTimeZone();

      final now = DateTime.now();
      var next7PmLocal = DateTime(now.year, now.month, now.day, 19, 0, 0);
      if (!next7PmLocal.isAfter(now)) {
        next7PmLocal = next7PmLocal.add(const Duration(days: 1));
      }
      final scheduledTz = tz.TZDateTime.from(next7PmLocal, tz.local);

      const androidDetails = AndroidNotificationDetails(
        'in_out_daily_reminder',
        'Daily 7 PM Financial Reminder',
        channelDescription:
            'Daily 7:00 PM check-in notification that works even offline',
        importance: Importance.max,
        priority: Priority.high,
        enableVibration: true,
        playSound: true,
        showWhen: true,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFF6366F1),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      const title = 'Daily Check-In · 7:00 PM';
      const body =
          'Review your daily budget and log today\'s income or expenses in IN & OUT.';

      try {
        await _localNotifications.zonedSchedule(
          id: daily7PmNotificationId,
          title: title,
          body: body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: 'daily_7pm_reminder',
        );
      } catch (_) {
        // Fallback if device policy temporarily revokes exact alarms
        await _localNotifications.zonedSchedule(
          id: daily7PmNotificationId,
          title: title,
          body: body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: DateTimeComponents.time,
          payload: 'daily_7pm_reminder',
        );
      }
    } catch (_) {
      // Safe fallback
    }
  }

  /// Explicitly prompt user for Android 13+ / iOS permissions and re-arm daily alarm.
  Future<bool> requestNotificationPermission() async {
    try {
      if (!_isLocalInitialized) {
        await initLocalNotifications();
      }

      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();
      if (androidImplementation != null) {
        final granted =
            await androidImplementation.requestNotificationsPermission();
        final canExact =
            await androidImplementation.canScheduleExactNotifications();
        if (canExact == false) {
          await androidImplementation.requestExactAlarmsPermission();
        }
        await scheduleDaily7PmNotification();
        return granted ?? false;
      }

      final iosImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<
              IOSFlutterLocalNotificationsPlugin>();
      if (iosImplementation != null) {
        final granted = await iosImplementation.requestPermissions(
          alert: true,
          badge: true,
          sound: true,
        );
        await scheduleDaily7PmNotification();
        return granted ?? false;
      }

      return false;
    } catch (_) {
      return false;
    }
  }

  /// Fire a heads-up system notification into the phone's notification shade.
  Future<void> showSystemNotification({
    required String title,
    required String body,
    int? id,
    String? payload,
  }) async {
    try {
      if (!_isLocalInitialized) {
        await initLocalNotifications();
      }

      const androidDetails = AndroidNotificationDetails(
        'in_out_alerts',
        'Financial Alerts & Security',
        channelDescription:
            'Low balance alerts, transaction updates, and security notifications',
        importance: Importance.max,
        priority: Priority.high,
        enableVibration: true,
        playSound: true,
        showWhen: true,
        icon: '@drawable/ic_notification',
        largeIcon: DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: Color(0xFF6366F1),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBadge: true,
        presentSound: true,
      );

      const details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      final notifId =
          id ?? DateTime.now().millisecondsSinceEpoch.remainder(100000);
      await _localNotifications.show(
        id: notifId,
        title: title,
        body: body,
        notificationDetails: details,
        payload: payload,
      );
    } catch (_) {
      // Safe fallback
    }
  }

  // ── Local Offline Persistence (SharedPreferences) ──

  Future<List<NotificationModel>> loadCachedNotifications(String userId) async {
    if (userId.isEmpty) return [];
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(_cacheKey(userId));
      if (raw == null || raw.isEmpty) return [];

      final decoded = jsonDecode(raw) as List<dynamic>;
      final list = decoded
          .whereType<Map>()
          .map((e) => NotificationModel.fromJson(Map<String, dynamic>.from(e)))
          .where((n) => n.id.isNotEmpty)
          .toList()
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      return list;
    } catch (_) {
      return [];
    }
  }

  Future<void> saveCachedNotifications(
    String userId,
    List<NotificationModel> items,
  ) async {
    if (userId.isEmpty) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final sorted = List<NotificationModel>.from(items)
        ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
      final capped = sorted.take(_maxCachedNotifications).toList();
      final encoded = jsonEncode(capped.map((n) => n.toJson()).toList());
      await prefs.setString(_cacheKey(userId), encoded);
    } catch (_) {
      // Safe fallback
    }
  }

  Future<void> _upsertLocalCache(
    String userId,
    NotificationModel item,
  ) async {
    final cached = await loadCachedNotifications(userId);
    final idx = cached.indexWhere((n) => n.id == item.id);
    if (idx >= 0) {
      cached[idx] = item;
    } else {
      cached.insert(0, item);
    }
    await saveCachedNotifications(userId, cached);
    if (!_cacheChangeController.isClosed) {
      _cacheChangeController.add(userId);
    }
  }

  /// Merges remote Firestore notifications with locally persisted entries so
  /// offline notifications never disappear while keeping deletions authoritative.
  List<NotificationModel> mergeNotifications({
    required List<NotificationModel> remoteItems,
    required List<NotificationModel> cachedItems,
  }) {
    final Map<String, NotificationModel> byId = {
      for (final item in remoteItems) item.id: item,
    };

    // Preserve any locally created items not yet synced up to Firestore
    for (final cached in cachedItems) {
      if (!byId.containsKey(cached.id) &&
          (cached.metadata?['pendingSync'] == true ||
              remoteItems.length >= _maxCachedNotifications)) {
        byId[cached.id] = cached;
      }
    }

    final merged = byId.values.toList()
      ..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    return merged.take(_maxCachedNotifications).toList();
  }

  CollectionReference<Map<String, dynamic>> _userNotificationsRef(
      String userId) {
    return _firestore
        .collection('users')
        .doc(userId)
        .collection('notifications');
  }

  Future<bool> _docExistsFast(
    DocumentReference<Map<String, dynamic>> docRef,
  ) async {
    try {
      final snap = await docRef.get().timeout(const Duration(seconds: 3));
      return snap.exists;
    } catch (_) {
      try {
        final cached = await docRef.get(const GetOptions(source: Source.cache));
        return cached.exists;
      } catch (_) {
        return false;
      }
    }
  }

  /// Stream notifications for a user, newest first (up to 200 items).
  Stream<List<NotificationModel>> streamNotifications(String userId) {
    return _userNotificationsRef(userId)
        .orderBy('createdAt', descending: true)
        .limit(_maxCachedNotifications)
        .snapshots()
        .map((snapshot) => snapshot.docs
            .map((doc) => NotificationModel.fromFirestore(doc))
            .toList());
  }

  /// Persist a transaction notification (Income / Expense / Transfer) both
  /// locally and in Firestore so it stays visible in notification history.
  Future<void> recordTransactionNotification({
    required String userId,
    required String title,
    required String message,
    required String txType,
    required double amount,
    required String category,
  }) async {
    if (userId.isEmpty) return;

    final now = DateTime.now();
    final docId = 'tx_${now.microsecondsSinceEpoch}';
    final severity = txType == 'income'
        ? 'success'
        : (txType == 'expense' ? 'warning' : 'info');

    _recentlyShownIds.add(docId);

    final model = NotificationModel(
      id: docId,
      title: title,
      message: message,
      type: txType,
      severity: severity,
      read: false,
      createdAt: now,
      metadata: {
        'amount': amount,
        'category': category,
        'txType': txType,
        'pendingSync': true,
      },
    );

    await _upsertLocalCache(userId, model);

    // Fire native heads-up banner immediately
    await showSystemNotification(
      title: title,
      body: message,
      id: docId.hashCode.abs().remainder(100000),
    );

    // Queue Firestore write without blocking if offline
    final payload = {
      'title': title,
      'message': message,
      'type': txType,
      'severity': severity,
      'read': false,
      'createdAt': Timestamp.fromDate(now),
      'metadata': {
        'amount': amount,
        'category': category,
        'txType': txType,
      },
    };
    try {
      unawaited(_userNotificationsRef(userId).doc(docId).set(payload));
    } catch (_) {
      // Offline persistence / retry handled via local cache
    }
  }

  /// Records today's 7:00 PM check-in into the in-app notification sheet once
  /// 7:00 PM has arrived so missed/dismissed tray reminders still stay in history.
  Future<void> syncDaily7PmHistoryIfDue(String userId) async {
    if (userId.isEmpty) return;

    final now = DateTime.now();
    if (now.hour < 19) return;

    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final docId = 'daily_7pm_$todayStr';
    final cached = await loadCachedNotifications(userId);
    if (cached.any((n) => n.id == docId)) return;

    final docRef = _userNotificationsRef(userId).doc(docId);
    if (await _docExistsFast(docRef)) return;

    final scheduledAt = DateTime(now.year, now.month, now.day, 19, 0, 0);
    const title = 'Daily Check-In · 7:00 PM';
    const message =
        'Review your daily budget and log today\'s income or expenses in IN & OUT.';

    _recentlyShownIds.add(docId);
    final model = NotificationModel(
      id: docId,
      title: title,
      message: message,
      type: 'daily_7pm',
      severity: 'info',
      read: false,
      createdAt: scheduledAt,
      metadata: {'date': todayStr, 'pendingSync': true},
    );
    await _upsertLocalCache(userId, model);

    try {
      unawaited(docRef.set({
        'title': title,
        'message': message,
        'type': 'daily_7pm',
        'severity': 'info',
        'read': false,
        'createdAt': Timestamp.fromDate(scheduledAt),
        'metadata': {'date': todayStr},
      }));
    } catch (_) {
      // Safe offline fallback
    }
  }

  /// Mark single notification as read (offline + Firestore)
  Future<void> markAsRead(String userId, String notificationId) async {
    final cached = await loadCachedNotifications(userId);
    final updated = cached
        .map((n) => n.id == notificationId ? n.copyWith(read: true) : n)
        .toList();
    await saveCachedNotifications(userId, updated);
    if (!_cacheChangeController.isClosed) {
      _cacheChangeController.add(userId);
    }

    try {
      unawaited(
        _userNotificationsRef(userId)
            .doc(notificationId)
            .update({'read': true}),
      );
    } catch (_) {
      // Silent error
    }
  }

  /// Mark all notifications as read (offline + Firestore)
  Future<void> markAllAsRead(String userId) async {
    final cached = await loadCachedNotifications(userId);
    final updated = cached.map((n) => n.copyWith(read: true)).toList();
    await saveCachedNotifications(userId, updated);
    if (!_cacheChangeController.isClosed) {
      _cacheChangeController.add(userId);
    }

    try {
      final unreadDocs = await _userNotificationsRef(userId)
          .where('read', isEqualTo: false)
          .get();
      if (unreadDocs.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final doc in unreadDocs.docs) {
        batch.update(doc.reference, {'read': true});
      }
      unawaited(batch.commit());
    } catch (_) {
      // Silent error
    }
  }

  /// Delete a single notification (offline + Firestore)
  Future<void> deleteNotification(String userId, String notificationId) async {
    final cached = await loadCachedNotifications(userId);
    cached.removeWhere((n) => n.id == notificationId);
    await saveCachedNotifications(userId, cached);
    if (!_cacheChangeController.isClosed) {
      _cacheChangeController.add(userId);
    }

    try {
      unawaited(_userNotificationsRef(userId).doc(notificationId).delete());
    } catch (_) {
      // Silent error
    }
  }

  /// Clear all notifications for user (offline + Firestore)
  Future<void> clearAll(String userId) async {
    await saveCachedNotifications(userId, []);
    if (!_cacheChangeController.isClosed) {
      _cacheChangeController.add(userId);
    }

    try {
      final allDocs =
          await _userNotificationsRef(userId).limit(_maxCachedNotifications).get();
      if (allDocs.docs.isEmpty) return;

      final batch = _firestore.batch();
      for (final doc in allDocs.docs) {
        batch.delete(doc.reference);
      }
      unawaited(batch.commit());
    } catch (_) {
      // Silent error
    }
  }

  /// Evaluate accounts and transactions and create system / security notifications
  Future<void> evaluateAndSyncNotifications({
    required String userId,
    required List<AccountModel> accounts,
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
  }) async {
    if (userId.isEmpty) return;

    await syncDaily7PmHistoryIfDue(userId);

    final now = DateTime.now();
    final todayStr = DateFormat('yyyy-MM-dd').format(now);
    final batch = _firestore.batch();
    bool hasWrites = false;
    final cached = await loadCachedNotifications(userId);

    // 1. SECURITY ALERT: Low balance in bank/wallet accounts (< 1k) or overdrawn
    Future<void> queueAlertIfNew({
      required String docId,
      required String title,
      required String message,
      required String type,
      required String severity,
      required int notifId,
      required Map<String, dynamic> metadata,
    }) async {
      final docRef = _userNotificationsRef(userId).doc(docId);
      if (cached.any((n) => n.id == docId) || await _docExistsFast(docRef)) {
        return;
      }

      final createdAt = DateTime.now();
      batch.set(docRef, {
        'title': title,
        'message': message,
        'type': type,
        'severity': severity,
        'read': false,
        'createdAt': Timestamp.fromDate(createdAt),
        'metadata': metadata,
      });
      hasWrites = true;
      _recentlyShownIds.add(docId);

      await _upsertLocalCache(
        userId,
        NotificationModel(
          id: docId,
          title: title,
          message: message,
          type: type,
          severity: severity,
          createdAt: createdAt,
          metadata: {...metadata, 'pendingSync': true},
        ),
      );

      await showSystemNotification(
        title: title,
        body: message,
        id: notifId,
      );
    }

    for (final acc in accounts) {
      final isBankOrWallet = acc.type == 'bank' || acc.type == 'wallet';
      if (isBankOrWallet && acc.balance < 1000 && acc.balance >= 0) {
        await queueAlertIfNew(
          docId: 'low_bal_${acc.id}_$todayStr',
          title: 'Security Alert: Low Bank Balance',
          message:
              'Account "${acc.name}" balance has dropped to $currencySymbol${acc.balance.toStringAsFixed(2)}, which is below the safe threshold of $currencySymbol 1,000.',
          type: 'security_low_balance',
          severity: 'warning',
          notifId: acc.id.hashCode.abs().remainder(100000),
          metadata: {
            'accountId': acc.id,
            'accountName': acc.name,
            'balance': acc.balance,
            'threshold': 1000,
          },
        );
      } else if (acc.balance < 0) {
        await queueAlertIfNew(
          docId: 'overdrawn_${acc.id}_$todayStr',
          title: 'Critical: Overdrawn Account',
          message:
              'Account "${acc.name}" has an overdraft balance of -$currencySymbol${acc.balance.abs().toStringAsFixed(2)}. Immediate action required.',
          type: 'overdraft',
          severity: 'danger',
          notifId: acc.id.hashCode.abs().remainder(100000),
          metadata: {
            'accountId': acc.id,
            'accountName': acc.name,
            'balance': acc.balance,
          },
        );
      }
    }

    // 2. DAILY FINANCIAL SUMMARY
    final todayTxs = transactions.where((t) {
      return t.date.year == now.year &&
          t.date.month == now.month &&
          t.date.day == now.day;
    }).toList();

    if (todayTxs.isNotEmpty) {
      final todayExpense = todayTxs
          .where((t) => t.type == 'expense')
          .fold(0.0, (acc, t) => acc + t.amount);
      final todayIncome = todayTxs
          .where((t) =>
              t.type == 'income' && !BudgetProvider.isInitialBalanceTx(t))
          .fold(0.0, (acc, t) => acc + t.amount);
      final txCount = todayTxs.length;

      final summaryDocId = 'daily_summary_$todayStr';
      final summaryDocRef = _userNotificationsRef(userId).doc(summaryDocId);

      final summaryMsg = StringBuffer();
      summaryMsg.write('Today: $txCount transaction${txCount > 1 ? 's' : ''}. ');
      if (todayExpense > 0) {
        summaryMsg
            .write('Spent $currencySymbol${todayExpense.toStringAsFixed(2)}');
      } else {
        summaryMsg.write('No expenses yet');
      }
      if (todayIncome > 0) {
        summaryMsg.write(
            ' · Earned +$currencySymbol${todayIncome.toStringAsFixed(2)}');
      }

      const title = 'Daily Financial Summary';
      final message = summaryMsg.toString();

      final exists = cached.any((n) => n.id == summaryDocId) ||
          await _docExistsFast(summaryDocRef);
      if (!exists) {
        final createdAt = DateTime.now();
        batch.set(summaryDocRef, {
          'title': title,
          'message': message,
          'type': 'daily_summary',
          'severity': 'info',
          'read': false,
          'createdAt': Timestamp.fromDate(createdAt),
          'metadata': {
            'date': todayStr,
            'txCount': txCount,
            'expense': todayExpense,
            'income': todayIncome,
          },
        });
        hasWrites = true;
        _recentlyShownIds.add(summaryDocId);

        await _upsertLocalCache(
          userId,
          NotificationModel(
            id: summaryDocId,
            title: title,
            message: message,
            type: 'daily_summary',
            severity: 'info',
            createdAt: createdAt,
            metadata: {
              'date': todayStr,
              'txCount': txCount,
              'expense': todayExpense,
              'income': todayIncome,
              'pendingSync': true,
            },
          ),
        );

        await showSystemNotification(
          title: title,
          body: message,
          id: 99999,
        );
      } else {
        final existingCached =
            cached.where((n) => n.id == summaryDocId).firstOrNull;
        final prevCount = existingCached?.metadata?['txCount'] ?? 0;
        if (prevCount != txCount) {
          batch.update(summaryDocRef, {
            'message': message,
            'metadata.txCount': txCount,
            'metadata.expense': todayExpense,
            'metadata.income': todayIncome,
          });
          hasWrites = true;
          if (existingCached != null) {
            await _upsertLocalCache(
              userId,
              existingCached.copyWith(
                message: message,
                metadata: {
                  ...?existingCached.metadata,
                  'txCount': txCount,
                  'expense': todayExpense,
                  'income': todayIncome,
                },
              ),
            );
          }
        }
      }
    }

    // 3. HIGH EXPENSE NOTIFICATION (Single expense >= 10,000)
    final recentHighExpenses = transactions
        .where((t) =>
            t.type == 'expense' &&
            t.amount >= 10000 &&
            t.date.isAfter(now.subtract(const Duration(days: 7))))
        .take(5);

    for (final tx in recentHighExpenses) {
      final docId = 'high_exp_${tx.id}';
      final docRef = _userNotificationsRef(userId).doc(docId);
      if (!cached.any((n) => n.id == docId) && !(await _docExistsFast(docRef))) {
        final categoryOrDesc =
            tx.description.isNotEmpty ? tx.description : tx.category;
        const title = 'High Expense Recorded';
        final message =
            'A high expense of $currencySymbol${tx.amount.toStringAsFixed(2)} was recorded for "$categoryOrDesc".';

        batch.set(docRef, {
          'title': title,
          'message': message,
          'type': 'high_expense',
          'severity': 'warning',
          'read': false,
          'createdAt': Timestamp.fromDate(tx.date),
          'metadata': {
            'transactionId': tx.id,
            'amount': tx.amount,
            'category': tx.category,
          },
        });
        hasWrites = true;
        _recentlyShownIds.add(docId);

        await _upsertLocalCache(
          userId,
          NotificationModel(
            id: docId,
            title: title,
            message: message,
            type: 'high_expense',
            severity: 'warning',
            createdAt: tx.date,
            metadata: {
              'transactionId': tx.id,
              'amount': tx.amount,
              'category': tx.category,
              'pendingSync': true,
            },
          ),
        );

        await showSystemNotification(
          title: title,
          body: message,
          id: tx.id.hashCode.abs().remainder(100000),
        );
      }
    }

    if (hasWrites) {
      try {
        unawaited(batch.commit());
      } catch (_) {
        // Resilient fail-soft
      }
    }
  }
}
