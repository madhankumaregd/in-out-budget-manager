import 'dart:async';
import 'dart:convert';
import 'dart:ui';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:intl/intl.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:timezone/data/latest_10y.dart' as tz_data;
import 'package:timezone/timezone.dart' as tz;
import '../models/notification_model.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../providers/budget_provider.dart';

class WeeklySummaryStats {
  final double earned;
  final double spent;
  final double netFlow;
  final int txCount;

  const WeeklySummaryStats({
    required this.earned,
    required this.spent,
    required this.netFlow,
    required this.txCount,
  });

  String formatMessage(String currencySymbol) {
    final sign = netFlow >= 0 ? '+' : '-';
    return 'Earned: $currencySymbol${earned.toStringAsFixed(2)}, '
        'Spent: $currencySymbol${spent.toStringAsFixed(2)}, '
        'Net flow: $sign$currencySymbol${netFlow.abs().toStringAsFixed(2)}';
  }
}

class NotificationService {
  static final NotificationService instance = NotificationService._internal();
  factory NotificationService() => instance;
  NotificationService._internal();

  static const int daily7PmNotificationId = 70019;
  static const int weeklySummaryNotificationId = 70021;
  static const int weeklyLowBalanceNotificationId = 70022;
  static const int sessionExpiredNotificationId = 70023;
  static const int _maxCachedNotifications = 200;

  static const String openAddTransactionPayload = 'open_add_transaction';

  FirebaseFirestore get _firestore => FirebaseFirestore.instance;
  final FlutterLocalNotificationsPlugin _localNotifications =
      FlutterLocalNotificationsPlugin();
  final StreamController<String> _cacheChangeController =
      StreamController<String>.broadcast();
  final StreamController<String> _notificationTapController =
      StreamController<String>.broadcast();
  final Set<String> _recentlyShownIds = {};

  bool _isLocalInitialized = false;
  bool _isTimeZoneInitialized = false;
  String? _pendingTapAction;

  /// Emits `userId` whenever the local notification cache changes (e.g. offline writes).
  Stream<String> get cacheChanges => _cacheChangeController.stream;

  /// Emits notification tap action payloads (such as `'open_add_transaction'`).
  Stream<String> get notificationTaps => _notificationTapController.stream;

  /// Triggers an in-app action from a notification tap or stores it until UI is ready.
  void triggerNotificationAction(String action) {
    if (action.isEmpty) return;
    if (_notificationTapController.hasListener &&
        !_notificationTapController.isClosed) {
      _notificationTapController.add(action);
    } else {
      _pendingTapAction = action;
    }
  }

  /// Consumes a queued notification launch action (if any).
  String? consumePendingTapAction() {
    final action = _pendingTapAction;
    _pendingTapAction = null;
    return action;
  }

  /// Returns true once if [id] already triggered or was backfilled from schedule.
  bool consumeRecentlyShown(String id) => _recentlyShownIds.remove(id);

  String _cacheKey(String userId) => 'cached_notifs_$userId';

  /// Computes Sunday-through-Saturday weekly totals matching `This Week Summary`.
  static WeeklySummaryStats computeWeeklySummary(
    List<TransactionModel> transactions, {
    DateTime? now,
  }) {
    final ref = now ?? DateTime.now();
    final daysSinceSunday = ref.weekday % 7;
    final weekStart = DateTime(ref.year, ref.month, ref.day)
        .subtract(Duration(days: daysSinceSunday));
    final weekEnd = weekStart.add(const Duration(days: 7));

    double earned = 0.0;
    double spent = 0.0;
    int txCount = 0;

    for (final t in transactions) {
      if (t.date.isBefore(weekStart) || !t.date.isBefore(weekEnd)) continue;
      txCount++;
      if (t.type == 'income' && !BudgetProvider.isInitialBalanceTx(t)) {
        earned += t.amount;
      } else if (t.type == 'expense') {
        spent += t.amount;
      }
    }

    return WeeklySummaryStats(
      earned: earned,
      spent: spent,
      netFlow: earned - spent,
      txCount: txCount,
    );
  }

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
        const preferredAbbrZones = <String, String>{
          'IST': 'Asia/Kolkata',
          'UTC': 'UTC',
          'GMT': 'Europe/London',
          'BST': 'Europe/London',
          'EST': 'America/New_York',
          'EDT': 'America/New_York',
          'CST': 'America/Chicago',
          'CDT': 'America/Chicago',
          'MST': 'America/Denver',
          'MDT': 'America/Denver',
          'PST': 'America/Los_Angeles',
          'PDT': 'America/Los_Angeles',
          'JST': 'Asia/Tokyo',
          'SGT': 'Asia/Singapore',
          'AEST': 'Australia/Sydney',
          'AEDT': 'Australia/Sydney',
        };
        final preferredId = preferredAbbrZones[tzName];
        if (preferredId != null &&
            tz.timeZoneDatabase.locations.containsKey(preferredId)) {
          final loc = tz.timeZoneDatabase.locations[preferredId]!;
          if (loc.timeZone(now.millisecondsSinceEpoch).offset.inMilliseconds ==
              targetOffsetMs) {
            matched = loc;
          }
        }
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

  DateTime _nextDailyTime(int hour, int minute) {
    final now = DateTime.now();
    var target = DateTime(now.year, now.month, now.day, hour, minute, 0);
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 1));
    }
    return target;
  }

  DateTime _nextWeekdayTime(int weekday, int hour, int minute) {
    final now = DateTime.now();
    final daysAhead = (weekday - now.weekday + 7) % 7;
    var target = DateTime(now.year, now.month, now.day, hour, minute, 0)
        .add(Duration(days: daysAhead));
    if (!target.isAfter(now)) {
      target = target.add(const Duration(days: 7));
    }
    return target;
  }

  Future<void> _scheduleOfflineAlarm({
    required int id,
    required String channelId,
    required String channelName,
    required String channelDescription,
    required String title,
    required String body,
    required DateTime localDateTime,
    DateTimeComponents? matchComponent,
    required String payload,
  }) async {
    try {
      if (!_isLocalInitialized) {
        await initLocalNotifications();
        if (!_isLocalInitialized) return;
      }
      _initLocalTimeZone();

      final scheduledTz = tz.TZDateTime.from(localDateTime, tz.local);

      final androidDetails = AndroidNotificationDetails(
        channelId,
        channelName,
        channelDescription: channelDescription,
        importance: Importance.max,
        priority: Priority.high,
        enableVibration: true,
        playSound: true,
        showWhen: true,
        icon: '@drawable/ic_notification',
        largeIcon: const DrawableResourceAndroidBitmap('@mipmap/ic_launcher'),
        color: const Color(0xFF6366F1),
      );

      const iosDetails = DarwinNotificationDetails(
        presentAlert: true,
        presentBanner: true,
        presentList: true,
        presentBadge: true,
        presentSound: true,
      );

      final details = NotificationDetails(
        android: androidDetails,
        iOS: iosDetails,
      );

      try {
        await _localNotifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.exactAllowWhileIdle,
          matchDateTimeComponents: matchComponent,
          payload: payload,
        );
      } catch (_) {
        await _localNotifications.zonedSchedule(
          id: id,
          title: title,
          body: body,
          scheduledDate: scheduledTz,
          notificationDetails: details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          matchDateTimeComponents: matchComponent,
          payload: payload,
        );
      }
    } catch (_) {
      // Safe fallback
    }
  }

  void _handlePayloadTap(String? payload) {
    if (payload == openAddTransactionPayload ||
        payload == 'daily_7pm_reminder') {
      triggerNotificationAction(openAddTransactionPayload);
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
          _handlePayloadTap(response.payload);
        },
      );

      final launchDetails =
          await _localNotifications.getNotificationAppLaunchDetails();
      if (launchDetails?.didNotificationLaunchApp == true) {
        _handlePayloadTap(launchDetails?.notificationResponse?.payload);
      }

      final androidImplementation = _localNotifications
          .resolvePlatformSpecificImplementation<
              AndroidFlutterLocalNotificationsPlugin>();

      if (androidImplementation != null) {
        const channels = [
          AndroidNotificationChannel(
            'in_out_daily_reminder',
            'Daily 7 PM CheckIn',
            description:
                'Daily 7:00 PM reminder to record income or expenses even offline',
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
          AndroidNotificationChannel(
            'in_out_weekly_summary',
            'Weekly Summary (Saturday 9 PM)',
            description:
                'Weekly financial summary delivered every Saturday at 9:00 PM',
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
          AndroidNotificationChannel(
            'in_out_alerts',
            'Weekly Low Balance Alerts',
            description:
                'Weekly Saturday 11:00 AM alert when an account balance is below ₹1,000',
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
          AndroidNotificationChannel(
            'in_out_session_security',
            'Session & Security Alerts',
            description:
                'Alerts when your session expires after 7 days of continuous inactivity',
            importance: Importance.max,
            enableVibration: true,
            playSound: true,
          ),
        ];

        for (final channel in channels) {
          await androidImplementation.createNotificationChannel(channel);
        }
      }

      _isLocalInitialized = true;
      await scheduleDaily7PmNotification();
    } catch (_) {
      // Safe fallback in test / unsupported environments
    }
  }

  /// Schedules the daily 7:00 PM offline check-in prompt (`Daily CheckIn`).
  Future<void> scheduleDaily7PmNotification() async {
    await _scheduleOfflineAlarm(
      id: daily7PmNotificationId,
      channelId: 'in_out_daily_reminder',
      channelName: 'Daily 7 PM CheckIn',
      channelDescription:
          'Daily 7:00 PM reminder to record income or expenses even offline',
      title: 'Daily CheckIn',
      body: 'Did you spend or earn today? Tap to record',
      localDateTime: _nextDailyTime(19, 0),
      matchComponent: DateTimeComponents.time,
      payload: openAddTransactionPayload,
    );
  }

  /// Schedules/updates Saturday 9:00 PM weekly financial summary offline alarm.
  Future<void> scheduleWeeklySummaryNotification({
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
  }) async {
    final stats = computeWeeklySummary(transactions);
    await _scheduleOfflineAlarm(
      id: weeklySummaryNotificationId,
      channelId: 'in_out_weekly_summary',
      channelName: 'Weekly Summary (Saturday 9 PM)',
      channelDescription:
          'Weekly financial summary delivered every Saturday at 9:00 PM',
      title: 'This Week Summary',
      body: stats.formatMessage(currencySymbol),
      localDateTime: _nextWeekdayTime(DateTime.saturday, 21, 0),
      matchComponent: DateTimeComponents.dayOfWeekAndTime,
      payload: 'weekly_summary',
    );
  }

  /// Schedules/cancels Saturday 11:00 AM weekly low balance (< ₹1,000) offline alarm.
  Future<void> scheduleWeeklyLowBalanceNotification({
    required List<AccountModel> accounts,
    String currencySymbol = '₹',
  }) async {
    final lowAccounts = accounts.where((a) => a.balance < 1000).toList();
    if (lowAccounts.isEmpty) {
      try {
        if (_isLocalInitialized) {
          await _localNotifications.cancel(id: weeklyLowBalanceNotificationId);
        }
      } catch (_) {}
      return;
    }

    final body = _formatLowBalanceMessage(lowAccounts, currencySymbol);
    await _scheduleOfflineAlarm(
      id: weeklyLowBalanceNotificationId,
      channelId: 'in_out_alerts',
      channelName: 'Weekly Low Balance Alerts',
      channelDescription:
          'Weekly Saturday 11:00 AM alert when an account balance is below ₹1,000',
      title: 'Low Balance Alert',
      body: body,
      localDateTime: _nextWeekdayTime(DateTime.saturday, 11, 0),
      matchComponent: DateTimeComponents.dayOfWeekAndTime,
      payload: 'weekly_low_balance',
    );
  }

  String _formatLowBalanceMessage(
    List<AccountModel> lowAccounts,
    String currencySymbol,
  ) {
    if (lowAccounts.length == 1) {
      final acc = lowAccounts.first;
      return '${acc.name} balance is $currencySymbol${acc.balance.toStringAsFixed(2)}, below $currencySymbol 1,000.';
    }
    final list = lowAccounts
        .map((a) => '${a.name} ($currencySymbol${a.balance.toStringAsFixed(2)})')
        .join(', ');
    return '${lowAccounts.length} accounts below $currencySymbol 1,000: $list.';
  }

  /// Schedules a one-shot local reminder 7 days after last activity if the user
  /// does not open the app continuously for 7 days.
  Future<void> scheduleSessionExpiryNotification({
    required DateTime expiresAt,
  }) async {
    if (!expiresAt.isAfter(DateTime.now())) return;
    await _scheduleOfflineAlarm(
      id: sessionExpiredNotificationId,
      channelId: 'in_out_session_security',
      channelName: 'Session & Security Alerts',
      channelDescription:
          'Alerts when your session expires after 7 days of continuous inactivity',
      title: 'Session Expired',
      body:
          'You have not used IN & OUT for 7 days. Log in again to continue.',
      localDateTime: expiresAt,
      payload: 'session_expired',
    );
  }

  Future<void> cancelSessionExpiryNotification() async {
    try {
      if (_isLocalInitialized) {
        await _localNotifications.cancel(id: sessionExpiredNotificationId);
      }
    } catch (_) {}
  }

  /// Fires an immediate heads-up OS notification and records an in-app history
  /// entry when a user is signed out due to 7-day inactivity.
  Future<void> notifySessionExpired(String userId) async {
    const title = 'Session Expired';
    const body =
        'Your session expired after 7 days without activity. Please log in again to continue.';

    await showSystemNotification(
      id: sessionExpiredNotificationId,
      title: title,
      body: body,
      payload: 'session_expired',
    );

    if (userId.isEmpty) return;
    final now = DateTime.now();
    final dayStr = DateFormat('yyyy-MM-dd').format(now);
    final docId = 'session_expired_$dayStr';

    final model = NotificationModel(
      id: docId,
      title: title,
      message: body,
      type: 'session_expired',
      severity: 'warning',
      read: false,
      createdAt: now,
      metadata: {'date': dayStr, 'pendingSync': true},
    );
    await _upsertLocalCache(userId, model);

    try {
      await _userNotificationsRef(userId)
          .doc(docId)
          .set({
            'title': title,
            'message': body,
            'type': 'session_expired',
            'severity': 'warning',
            'read': false,
            'createdAt': Timestamp.fromDate(now),
            'metadata': {'date': dayStr},
          })
          .timeout(const Duration(seconds: 2));
    } catch (_) {
      // Safe offline/pre-signout fallback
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
        'Weekly Low Balance Alerts',
        channelDescription:
            'Weekly Saturday 11:00 AM alert when an account balance is below ₹1,000',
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
        presentBanner: true,
        presentList: true,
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

  /// Records today's 7:00 PM check-in into the in-app notification sheet once
  /// 7:00 PM has arrived so tapping it inside history also opens Add Transaction.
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
    const title = 'Daily CheckIn';
    const message = 'Did you spend or earn today? Tap to record';

    _recentlyShownIds.add(docId);
    final model = NotificationModel(
      id: docId,
      title: title,
      message: message,
      type: 'daily_7pm',
      severity: 'info',
      read: false,
      createdAt: scheduledAt,
      metadata: {
        'date': todayStr,
        'action': openAddTransactionPayload,
        'pendingSync': true,
      },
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
        'metadata': {
          'date': todayStr,
          'action': openAddTransactionPayload,
        },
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
    } catch (_) {}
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
    } catch (_) {}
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
    } catch (_) {}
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
    } catch (_) {}
  }

  /// Synchronizes offline schedules (Daily 7 PM CheckIn, Saturday 11 AM Low Balance,
  /// Saturday 9 PM Weekly Summary) and writes due weekly notifications to history.
  Future<void> evaluateAndSyncNotifications({
    required String userId,
    required List<AccountModel> accounts,
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
  }) async {
    if (userId.isEmpty) return;

    await syncDaily7PmHistoryIfDue(userId);

    // Keep offline local schedules synchronized with latest account/transaction totals
    await scheduleWeeklyLowBalanceNotification(
      accounts: accounts,
      currencySymbol: currencySymbol,
    );
    await scheduleWeeklySummaryNotification(
      transactions: transactions,
      currencySymbol: currencySymbol,
    );

    final now = DateTime.now();
    final satStr = DateFormat('yyyy-MM-dd').format(now);
    final cached = await loadCachedNotifications(userId);
    final batch = _firestore.batch();
    bool hasWrites = false;

    // 1. WEEKLY LOW BALANCE (< ₹1,000): Saturdays at 11:00 AM
    if (now.weekday == DateTime.saturday && now.hour >= 11) {
      final lowAccounts = accounts.where((a) => a.balance < 1000).toList();
      if (lowAccounts.isNotEmpty) {
        final docId = 'weekly_low_bal_$satStr';
        final docRef = _userNotificationsRef(userId).doc(docId);
        if (!cached.any((n) => n.id == docId) && !(await _docExistsFast(docRef))) {
          const title = 'Low Balance Alert';
          final message = _formatLowBalanceMessage(lowAccounts, currencySymbol);
          final scheduledAt = DateTime(now.year, now.month, now.day, 11, 0, 0);

          batch.set(docRef, {
            'title': title,
            'message': message,
            'type': 'weekly_low_balance',
            'severity': 'warning',
            'read': false,
            'createdAt': Timestamp.fromDate(scheduledAt),
            'metadata': {
              'date': satStr,
              'accountCount': lowAccounts.length,
              'threshold': 1000,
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
              type: 'weekly_low_balance',
              severity: 'warning',
              createdAt: scheduledAt,
              metadata: {
                'date': satStr,
                'accountCount': lowAccounts.length,
                'threshold': 1000,
                'pendingSync': true,
              },
            ),
          );
        }
      }
    }

    // 2. WEEKLY SUMMARY: Saturdays at 9:00 PM
    if (now.weekday == DateTime.saturday && now.hour >= 21) {
      final stats = computeWeeklySummary(transactions, now: now);
      final summaryDocId = 'weekly_summary_$satStr';
      final summaryDocRef = _userNotificationsRef(userId).doc(summaryDocId);
      const title = 'This Week Summary';
      final message = stats.formatMessage(currencySymbol);
      final scheduledAt = DateTime(now.year, now.month, now.day, 21, 0, 0);

      final existingCached =
          cached.where((n) => n.id == summaryDocId).firstOrNull;
      final exists =
          existingCached != null || await _docExistsFast(summaryDocRef);

      if (!exists) {
        batch.set(summaryDocRef, {
          'title': title,
          'message': message,
          'type': 'weekly_summary',
          'severity': 'info',
          'read': false,
          'createdAt': Timestamp.fromDate(scheduledAt),
          'metadata': {
            'date': satStr,
            'txCount': stats.txCount,
            'earned': stats.earned,
            'spent': stats.spent,
            'netFlow': stats.netFlow,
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
            type: 'weekly_summary',
            severity: 'info',
            createdAt: scheduledAt,
            metadata: {
              'date': satStr,
              'txCount': stats.txCount,
              'earned': stats.earned,
              'spent': stats.spent,
              'netFlow': stats.netFlow,
              'pendingSync': true,
            },
          ),
        );
      } else if (existingCached != null &&
          existingCached.metadata?['txCount'] != stats.txCount) {
        batch.update(summaryDocRef, {
          'message': message,
          'metadata.txCount': stats.txCount,
          'metadata.earned': stats.earned,
          'metadata.spent': stats.spent,
          'metadata.netFlow': stats.netFlow,
        });
        hasWrites = true;
        await _upsertLocalCache(
          userId,
          existingCached.copyWith(
            message: message,
            metadata: {
              ...?existingCached.metadata,
              'txCount': stats.txCount,
              'earned': stats.earned,
              'spent': stats.spent,
              'netFlow': stats.netFlow,
            },
          ),
        );
      }
    }

    if (hasWrites) {
      try {
        unawaited(batch.commit());
      } catch (_) {}
    }
  }
}
