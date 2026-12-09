import 'dart:async';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../services/firestore_service.dart';
import '../services/notification_service.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';

class BudgetProvider extends ChangeNotifier {
  final FirestoreService _firestoreService = FirestoreService();

  String? _currentUserId;
  String _currencySymbol = '₹';
  StreamSubscription<List<AccountModel>>? _accountsSub;
  StreamSubscription<List<TransactionModel>>? _transactionsSub;

  List<AccountModel> _accounts = [];
  Map<String, AccountModel> _accountById = {};
  List<TransactionModel> _transactions = [];

  bool _isLoading = true;

  // Filters & Month Navigation
  DateTime _selectedMonth = DateTime.now();
  String _searchQuery = '';
  String _typeFilter = 'all'; // 'all' | 'income' | 'expense' | 'transfer'
  String? _accountFilterId;
  DateTime? _customStartDate;
  DateTime? _customEndDate;

  List<AccountModel> get accounts => _accounts;
  List<TransactionModel> get transactions => _transactions;
  bool get isLoading => _isLoading;

  DateTime get selectedMonth => _selectedMonth;
  String get searchQuery => _searchQuery;
  String get typeFilter => _typeFilter;
  String get filterType => _typeFilter;
  String? get accountFilterId => _accountFilterId;
  String get filterAccountId => _accountFilterId ?? '';
  DateTime? get customStartDate => _customStartDate;
  DateTime? get customEndDate => _customEndDate;
  DateTime? get dateRangeStart => _customStartDate;
  DateTime? get dateRangeEnd => _customEndDate;

  bool get isCustomDateFilterActive =>
      _customStartDate != null || _customEndDate != null;
  bool get isCustomRangeActive => isCustomDateFilterActive;

  bool get hasActiveFilters =>
      _searchQuery.isNotEmpty ||
      _typeFilter != 'all' ||
      (_accountFilterId != null && _accountFilterId!.isNotEmpty) ||
      isCustomDateFilterActive;

  bool get isCurrentMonth {
    final now = DateTime.now();
    return _selectedMonth.year == now.year && _selectedMonth.month == now.month;
  }

  String get monthDisplayName => DateFormat('MMMM yyyy').format(_selectedMonth);

  // ─── Bind User Streams ───
  void updateUser(String? userId, {String? currencySymbol}) {
    if (currencySymbol != null && currencySymbol.isNotEmpty) {
      _currencySymbol = currencySymbol;
    }
    if (_currentUserId == userId) return;
    _currentUserId = userId;

    _accountsSub?.cancel();
    _transactionsSub?.cancel();

    if (userId != null && userId.isNotEmpty) {
      _isLoading = true;
      notifyListeners();

      _accountsSub = _firestoreService.getUserAccountsStream(userId).listen((accs) {
        _accounts = accs;
        _accountById = {for (final a in accs) a.id: a};
        _isLoading = false;
        notifyListeners();
        _syncNotificationCheck();
      });

      _transactionsSub =
          _firestoreService.getUserTransactionsStream(userId).listen((txs) {
        _transactions = txs;
        _isLoading = false;
        notifyListeners();
        _syncNotificationCheck();
      });
    } else {
      _accounts = [];
      _accountById = {};
      _transactions = [];
      _isLoading = false;
      notifyListeners();
    }
  }

  /// Force re-subscribes active streams for pull-to-refresh gestures.
  Future<void> refreshData({String? currencySymbol}) async {
    final uid = _currentUserId;
    if (uid == null || uid.isEmpty) return;
    if (currencySymbol != null && currencySymbol.isNotEmpty) {
      _currencySymbol = currencySymbol;
    }
    _currentUserId = null;
    updateUser(uid, currencySymbol: _currencySymbol);
    await Future.delayed(const Duration(milliseconds: 250));
  }

  void setUser(String? userId) => updateUser(userId);

  void _syncNotificationCheck() {
    if (_currentUserId == null || _currentUserId!.isEmpty) return;
    if (_accounts.isEmpty && _transactions.isEmpty) return;
    NotificationService.instance.evaluateAndSyncNotifications(
      userId: _currentUserId!,
      accounts: _accounts,
      transactions: _transactions,
      currencySymbol: _currencySymbol,
    );
  }

  // ─── Total Financial Aggregations ───
  double get totalBalance {
    return _accounts.fold(0.0, (sum, acc) => sum + acc.balance);
  }

  bool isRecent30Days(DateTime d) {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    return d.isAfter(thirtyDaysAgo);
  }

  // ─── Filter Out Initial / Opening Balance from Income ───
  static bool isInitialBalanceTx(TransactionModel t) {
    final cat = t.category.toLowerCase().trim();
    final desc = t.description.toLowerCase().trim();
    return cat == 'initial balance' ||
        cat == 'opening balance' ||
        cat == 'initial' ||
        cat == 'initial value' ||
        desc == 'initial balance' ||
        desc == 'opening balance' ||
        desc == 'initial account balance' ||
        desc == 'initial value' ||
        desc == 'account initial balance';
  }

  double get totalIncomeLast30Days {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    return _transactions
        .where((t) =>
            t.type == 'income' &&
            !isInitialBalanceTx(t) &&
            t.date.isAfter(thirtyDaysAgo))
        .fold(0.0, (sum, t) => sum + t.amount);
  }
  double get recent30DaysIncome => totalIncomeLast30Days;

  double get totalExpenseLast30Days {
    final thirtyDaysAgo = DateTime.now().subtract(const Duration(days: 30));
    return _transactions
        .where((t) => t.type == 'expense' && t.date.isAfter(thirtyDaysAgo))
        .fold(0.0, (sum, t) => sum + t.amount);
  }
  double get recent30DaysExpense => totalExpenseLast30Days;

  // ─── Calendar-Month Aggregations (Independent of Transactions Tab Filter) ───
  List<TransactionModel> transactionsForCalendarMonth(DateTime month) {
    return _transactions.where((t) {
      return t.date.year == month.year && t.date.month == month.month;
    }).toList();
  }

  double getCalendarMonthIncome(DateTime month) {
    return transactionsForCalendarMonth(month)
        .where((t) => t.type == 'income' && !isInitialBalanceTx(t))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double getCalendarMonthExpense(DateTime month) {
    return transactionsForCalendarMonth(month)
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  int getCalendarMonthIncomeCount(DateTime month) {
    return transactionsForCalendarMonth(month)
        .where((t) => t.type == 'income' && !isInitialBalanceTx(t))
        .length;
  }

  int getCalendarMonthExpenseCount(DateTime month) {
    return transactionsForCalendarMonth(month)
        .where((t) => t.type == 'expense')
        .length;
  }

  double get thisMonthIncome => getCalendarMonthIncome(DateTime.now());
  double get thisMonthExpense => getCalendarMonthExpense(DateTime.now());
  int get thisMonthIncomeCount => getCalendarMonthIncomeCount(DateTime.now());
  int get thisMonthExpenseCount => getCalendarMonthExpenseCount(DateTime.now());

  Map<String, double> getCategorySpendingForMonth(DateTime month) {
    final Map<String, double> result = {};
    for (var tx in transactionsForCalendarMonth(month)) {
      if (tx.type == 'expense' && tx.category.isNotEmpty) {
        result[tx.category] = (result[tx.category] ?? 0.0) + tx.amount;
      }
    }
    final sorted = result.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    return Map.fromEntries(sorted);
  }

  double get currentMonthIncome {
    return currentMonthTransactions
        .where((t) => t.type == 'income' && !isInitialBalanceTx(t))
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double get currentMonthExpense {
    return currentMonthTransactions
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // ─── Monthly Summary for Charts (Current Month Only) ───
  List<Map<String, dynamic>> get monthlySummaryData {
    final now = DateTime.now();
    final currentMonthName = DateFormat('MMM').format(now);
    final income = getCalendarMonthIncome(now);
    final expense = getCalendarMonthExpense(now);

    return [
      {
        'month': currentMonthName,
        'income': income,
        'expense': expense,
      }
    ];
  }
  List<Map<String, dynamic>> get monthlySummaries => monthlySummaryData;

  // ─── Category Breakdown for Donut Chart (Current Month Only) ───
  Map<String, double> get categorySpendingData =>
      getCategorySpendingForMonth(DateTime.now());
  Map<String, double> get categoryExpenseData => categorySpendingData;
  Map<String, double> get currentMonthCategorySpending => categorySpendingData;

  // ─── Filter & Navigation Controls ───
  void setSearchQuery(String query) {
    _searchQuery = query;
    notifyListeners();
  }

  void setTypeFilter(String type) {
    _typeFilter = type;
    notifyListeners();
  }

  void setAccountFilter(String? accountId) {
    _accountFilterId = (accountId == null || accountId.isEmpty || accountId == 'all')
        ? null
        : accountId;
    notifyListeners();
  }

  void setCustomDateRange(DateTime? start, DateTime? end) {
    _customStartDate = start;
    _customEndDate = end;
    notifyListeners();
  }
  void setDateRange(DateTime? start, DateTime? end) => setCustomDateRange(start, end);

  void clearCustomDateRange() {
    _customStartDate = null;
    _customEndDate = null;
    notifyListeners();
  }
  void clearDateRangeOnly() => clearCustomDateRange();

  void clearAllFilters() {
    _searchQuery = '';
    _typeFilter = 'all';
    _accountFilterId = null;
    _customStartDate = null;
    _customEndDate = null;
    notifyListeners();
  }
  void clearFilters() => clearAllFilters();

  void prevMonth() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1, 1);
    notifyListeners();
  }
  void goToPrevMonth() => prevMonth();

  void nextMonth() {
    _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 1);
    notifyListeners();
  }
  void goToNextMonth() => nextMonth();

  void setToday() {
    _selectedMonth = DateTime.now();
    notifyListeners();
  }
  void goToCurrentMonth() => setToday();

  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month, 1);
    notifyListeners();
  }

  List<TransactionModel> getTransactionsForMonth(DateTime month) {
    if (isCustomDateFilterActive) return [];
    return baseFilteredTransactions.where((t) {
      return t.date.year == month.year && t.date.month == month.month;
    }).toList();
  }

  double getMonthIncome(DateTime month) {
    return getTransactionsForMonth(month)
        .where((t) => t.type == 'income')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  double getMonthExpense(DateTime month) {
    return getTransactionsForMonth(month)
        .where((t) => t.type == 'expense')
        .fold(0.0, (sum, t) => sum + t.amount);
  }

  // ─── Filtered Transactions ───
  List<TransactionModel> get baseFilteredTransactions {
    return _transactions.where((t) {
      if (_typeFilter != 'all' && t.type != _typeFilter) return false;
      if (_accountFilterId != null &&
          _accountFilterId!.isNotEmpty &&
          t.fromAccountId != _accountFilterId &&
          t.toAccountId != _accountFilterId) {
        return false;
      }
      if (_searchQuery.isNotEmpty) {
        final q = _searchQuery.toLowerCase();
        final descMatch = t.description.toLowerCase().contains(q);
        final catMatch = t.category.toLowerCase().contains(q);
        if (!descMatch && !catMatch) return false;
      }
      if (_customStartDate != null && t.date.isBefore(_customStartDate!)) {
        return false;
      }
      if (_customEndDate != null) {
        final endOfDay = DateTime(
          _customEndDate!.year,
          _customEndDate!.month,
          _customEndDate!.day,
          23,
          59,
          59,
        );
        if (t.date.isAfter(endOfDay)) return false;
      }
      return true;
    }).toList();
  }

  List<TransactionModel> get currentMonthTransactions {
    if (isCustomDateFilterActive) return [];
    return baseFilteredTransactions.where((t) {
      return t.date.year == _selectedMonth.year &&
          t.date.month == _selectedMonth.month;
    }).toList();
  }
  List<TransactionModel> get filteredTransactions => currentMonthTransactions;

  // ─── Grouped by Month (for Custom Date Range View) ───
  Map<String, List<TransactionModel>> get customRangeGroupedTransactions {
    final Map<String, List<TransactionModel>> groups = {};
    for (var tx in baseFilteredTransactions) {
      final key = DateFormat('MMMM yyyy').format(tx.date);
      groups.putIfAbsent(key, () => []).add(tx);
    }
    return groups;
  }
  Map<String, List<TransactionModel>> get monthGroups => customRangeGroupedTransactions;

  // ─── Inverted Balance Trend History for an Account ───
  // Past on the LEFT edge, current balance today on the RIGHT edge!
  List<Map<String, dynamic>> getAccountBalanceHistory(
    String accountId,
    double currentBalance,
  ) {
    final accountTxs = _transactions.where(
      (t) => t.fromAccountId == accountId || t.toAccountId == accountId,
    ).toList();

    if (accountTxs.isEmpty) {
      final past = DateTime.now().subtract(const Duration(days: 30));
      return [
        {'date': past, 'balance': currentBalance},
        {'date': DateTime.now(), 'balance': currentBalance},
      ];
    }

    // Sort descending (newest first)
    accountTxs.sort((a, b) => b.date.compareTo(a.date));

    final List<Map<String, dynamic>> points = [
      {'date': DateTime.now(), 'balance': currentBalance}
    ];

    double running = currentBalance;
    for (var t in accountTxs) {
      if (t.type == 'income' || t.toAccountId == accountId) {
        running -= t.amount;
      } else if (t.type == 'expense' || t.fromAccountId == accountId) {
        running += t.amount;
      }
      points.add({'date': t.date, 'balance': running});
    }

    // Reverse: points[0] = oldest past (LEFT), points[last] = today (RIGHT)
    final chronological = points.reversed.toList();
    if (chronological.length == 1) {
      final past = chronological.first['date'] as DateTime;
      return [
        {'date': past.subtract(const Duration(days: 7)), 'balance': currentBalance},
        chronological.first,
      ];
    }
    return chronological.length > 30
        ? chronological.sublist(chronological.length - 30)
        : chronological;
  }

  List<Map<String, dynamic>> calculateInvertedBalanceTrend(
    String accountId,
    double currentBalance,
  ) =>
      getAccountBalanceHistory(accountId, currentBalance);

  // ─── CRUD Operations ───
  Future<void> addAccount({
    required String name,
    required String type,
    required double initialBalance,
    String currency = 'INR',
  }) async {
    if (_currentUserId == null) return;
    await _firestoreService.createAccount(
      _currentUserId!,
      name: name,
      type: type,
      initialBalance: initialBalance,
      currency: currency,
    );
  }

  Future<void> createAccount(Map<String, dynamic> data) async {
    await addAccount(
      name: data['name'] ?? '',
      type: data['type'] ?? 'bank',
      initialBalance: (data['initialBalance'] as num?)?.toDouble() ?? 0.0,
    );
  }

  Future<void> updateAccount({
    required String accountId,
    required String name,
    required String type,
    required double balance,
  }) async {
    if (_currentUserId == null) return;
    await _firestoreService.updateAccount(
      _currentUserId!,
      accountId,
      name: name,
      type: type,
      balance: balance,
    );
  }

  Future<void> deleteAccount(String accountId) async {
    if (_currentUserId == null) return;
    await _firestoreService.deleteAccount(_currentUserId!, accountId);
  }

  Future<void> addTransaction({
    required String type,
    required double amount,
    required String category,
    required String fromAccountId,
    String? toAccountId,
    required DateTime date,
    String description = '',
  }) async {
    if (_currentUserId == null) return;
    await _firestoreService.createTransaction(
      _currentUserId!,
      type: type,
      amount: amount,
      category: category,
      fromAccountId: fromAccountId,
      toAccountId: toAccountId,
      date: date,
      description: description,
    );
  }

  Future<void> addSplitTransfer({
    required List<({String fromAccountId, double amount})> splits,
    required String toAccountId,
    required DateTime date,
    String description = '',
  }) async {
    if (_currentUserId == null) return;
    await _firestoreService.createSplitTransfer(
      _currentUserId!,
      splits: splits,
      toAccountId: toAccountId,
      date: date,
      description: description,
    );
  }

  Future<void> createTransaction(Map<String, dynamic> data) async {
    await addTransaction(
      type: data['type'] ?? 'expense',
      amount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      category: data['category'] ?? 'General',
      fromAccountId: data['fromAccountId'] ?? '',
      toAccountId: data['toAccountId'],
      date: (data['date'] is DateTime) ? data['date'] : DateTime.now(),
      description: data['description'] ?? '',
    );
  }

  Future<void> updateTransaction(
    String transactionId,
    Map<String, dynamic> data,
  ) async {
    if (_currentUserId == null) return;
    await _firestoreService.updateTransaction(
      _currentUserId!,
      transactionId,
      newType: data['type'] ?? 'expense',
      newAmount: (data['amount'] as num?)?.toDouble() ?? 0.0,
      newCategory: data['category'] ?? 'General',
      newFromAccountId: data['fromAccountId'] ?? '',
      newToAccountId: data['toAccountId'],
      newDate: (data['date'] is DateTime) ? data['date'] : DateTime.now(),
      newDescription: data['description'] ?? '',
    );
  }

  Future<void> deleteTransaction(String transactionId) async {
    if (_currentUserId == null) return;
    await _firestoreService.deleteTransaction(_currentUserId!, transactionId);
  }

  String getAccountName(String? accountId) {
    if (accountId == null) return '—';
    return _accountById[accountId]?.name ?? 'Account';
  }

  @override
  void dispose() {
    _accountsSub?.cancel();
    _transactionsSub?.cancel();
    super.dispose();
  }
}
