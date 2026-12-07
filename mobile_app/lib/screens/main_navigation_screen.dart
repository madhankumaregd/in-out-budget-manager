import 'dart:async';
import 'dart:io' show Platform;
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../providers/app_lock_provider.dart';
import '../providers/auth_provider.dart';
import '../providers/theme_provider.dart';
import '../providers/budget_provider.dart';
import '../providers/notification_provider.dart';
import '../services/notification_service.dart';
import '../widgets/add_transaction_sheet.dart';
import '../widgets/circular_theme_explosion.dart';
import '../widgets/notification_sheet.dart';
import 'dashboard/dashboard_screen.dart';
import 'transactions/transactions_screen.dart';
import 'accounts/accounts_screen.dart';

class MainNavigationScreen extends StatefulWidget {
  final int initialIndex;
  const MainNavigationScreen({super.key, this.initialIndex = 0});

  @override
  State<MainNavigationScreen> createState() => _MainNavigationScreenState();
}

class _MainNavigationScreenState extends State<MainNavigationScreen> {
  late final ValueNotifier<int> _tabIndexNotifier;
  final GlobalKey<ThemeExplosionEffectState> _explosionKey = GlobalKey();
  final GlobalKey<NavigatorState> _nestedNavKey = GlobalKey<NavigatorState>();
  String? _lastNotifEvalSig;

  final List<Widget> _screens = const [
    DashboardScreen(key: PageStorageKey('dashboard_screen_tab')),
    TransactionsScreen(key: PageStorageKey('transactions_screen_tab')),
    AccountsScreen(key: PageStorageKey('accounts_screen_tab')),
  ];

  @override
  void initState() {
    super.initState();
    _tabIndexNotifier = ValueNotifier<int>(widget.initialIndex);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      bool blocked = false;
      try {
        blocked = context.read<AppLockProvider>().shouldBlockScreen;
      } catch (_) {
        blocked = false;
      }
      if (!blocked) {
        context.read<NotificationProvider>().requestPermission();
      }
    });
  }

  @override
  void dispose() {
    _tabIndexNotifier.dispose();
    super.dispose();
  }

  void _onTabTapped(int index) {
    // Dismiss any open modal sheet/dialog inside the content navigator
    _nestedNavKey.currentState?.popUntil((route) => route.isFirst);
    if (_tabIndexNotifier.value != index) {
      _tabIndexNotifier.value = index;
    }
  }

  @override
  Widget build(BuildContext context) {
    final themeProv = context.watch<ThemeProvider>();
    final currencySymbol =
        context.select<AuthProvider, String>((a) => a.currencySymbol);
    final budget = context.watch<BudgetProvider>();
    final isDark = themeProv.isDark(context);

    // Trigger intelligent notification evaluation only when data signature changes
    if (!budget.isLoading &&
        (budget.accounts.isNotEmpty || budget.transactions.isNotEmpty)) {
      final sig =
          '${budget.accounts.length}:${budget.transactions.length}:${budget.totalBalance.toStringAsFixed(2)}:$currencySymbol';
      if (_lastNotifEvalSig != sig) {
        _lastNotifEvalSig = sig;
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            context.read<NotificationProvider>().evaluate(
                  accounts: budget.accounts,
                  transactions: budget.transactions,
                  currencySymbol: currencySymbol,
                );
          }
        });
      }
    }

    // Pure white in light mode, deep black in dark mode for seamless status bar integration
    final barBgColor = isDark ? Colors.black : Colors.white;
    final scaffoldBgColor = Theme.of(context).scaffoldBackgroundColor;

    return ThemeExplosionEffect(
      key: _explosionKey,
      child: PopScope(
        canPop: false,
        onPopInvokedWithResult: (didPop, result) {
          if (didPop) return;
          final nestedNav = _nestedNavKey.currentState;
          if (nestedNav != null && nestedNav.canPop()) {
            nestedNav.pop();
            return;
          }
          if (_tabIndexNotifier.value != 0) {
            _tabIndexNotifier.value = 0;
            return;
          }
          if (!kIsWeb && !Platform.isIOS) {
            SystemNavigator.pop();
          }
        },
        child: Scaffold(
          backgroundColor: scaffoldBgColor,
          body: Navigator(
            key: _nestedNavKey,
            onGenerateRoute: (settings) {
              return PageRouteBuilder<void>(
                settings: settings,
                transitionDuration: Duration.zero,
                reverseTransitionDuration: Duration.zero,
                pageBuilder: (_, _, _) => _MainNavigationHomeScaffold(
                  explosionKey: _explosionKey,
                  tabIndexNotifier: _tabIndexNotifier,
                  screens: _screens,
                  onTabTapped: _onTabTapped,
                ),
              );
            },
          ),
          bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: barBgColor,
          border: Border(
            top: BorderSide(
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
              width: 1,
            ),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.35 : 0.05),
              blurRadius: 16,
              offset: const Offset(0, -3),
            ),
          ],
        ),
        child: SafeArea(
          top: false,
          child: SizedBox(
            height: 64,
            child: ValueListenableBuilder<int>(
              valueListenable: _tabIndexNotifier,
              builder: (_, activeTab, _) => Row(
                children: [
                  _buildNavItem(0, Icons.dashboard_rounded, 'Dashboard', isDark, activeTab),
                  _buildNavItem(1, Icons.history_rounded, 'Transactions', isDark, activeTab),
                  _buildNavItem(2, Icons.account_balance_wallet_rounded, 'Accounts', isDark, activeTab),
                ],
              ),
            ),
          ),
        ),
      ),
        ),
      ),
    );
  }

  Widget _buildNavItem(int index, IconData icon, String label, bool isDark, int activeTab) {
    final isSelected = activeTab == index;
    final unselectedColor = isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B);

    return Expanded(
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: () => _onTabTapped(index),
          splashColor: AppColors.primaryIndigo.withValues(alpha: 0.1),
          highlightColor: Colors.transparent,
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              AnimatedContainer(
                duration: const Duration(milliseconds: 250),
                curve: Curves.easeOutCubic,
                padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 4),
                decoration: BoxDecoration(
                  gradient: isSelected ? AppColors.primaryGradient : null,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Icon(
                  icon,
                  size: 22,
                  color: isSelected ? Colors.white : unselectedColor,
                ),
              ),
              const SizedBox(height: 3),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    maxLines: 1,
                    softWrap: false,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                      color: isSelected
                          ? (isDark ? const Color(0xFFA78BFA) : AppColors.primaryViolet)
                          : unselectedColor,
                      letterSpacing: -0.2,
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _MainNavigationHomeScaffold extends StatefulWidget {
  final GlobalKey<ThemeExplosionEffectState> explosionKey;
  final ValueNotifier<int> tabIndexNotifier;
  final List<Widget> screens;
  final ValueChanged<int> onTabTapped;

  const _MainNavigationHomeScaffold({
    required this.explosionKey,
    required this.tabIndexNotifier,
    required this.screens,
    required this.onTabTapped,
  });

  @override
  State<_MainNavigationHomeScaffold> createState() =>
      _MainNavigationHomeScaffoldState();
}

class _MainNavigationHomeScaffoldState
    extends State<_MainNavigationHomeScaffold> {
  StreamSubscription<String>? _tapSub;
  bool _pendingOpenAddTx = false;

  @override
  void initState() {
    super.initState();
    final pending = NotificationService.instance.consumePendingTapAction();
    if (pending == NotificationService.openAddTransactionPayload) {
      _pendingOpenAddTx = true;
    }

    _tapSub = NotificationService.instance.notificationTaps.listen((action) {
      if (!mounted) return;
      if (action == NotificationService.openAddTransactionPayload) {
        final budget = context.read<BudgetProvider>();
        if (budget.isLoading) {
          _pendingOpenAddTx = true;
        } else {
          _openAddTransactionFromNotification();
        }
      }
    });
  }

  @override
  void dispose() {
    _tapSub?.cancel();
    super.dispose();
  }

  void _openAddTransactionFromNotification() {
    if (!mounted) return;
    Navigator.of(context).popUntil((route) => route.isFirst);
    final budget = context.read<BudgetProvider>();
    final currency = context.read<AuthProvider>().currencySymbol;
    AddTransactionSheet.show(
      context: context,
      type: 'expense',
      accounts: budget.accounts,
      currencySymbol: currency,
      onSave: ({
        required type,
        required amount,
        required category,
        required fromAccountId,
        required date,
        required description,
      }) async {
        await budget.addTransaction(
          type: type,
          amount: amount,
          category: category,
          fromAccountId: fromAccountId,
          date: date,
          description: description,
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final themeProv = context.watch<ThemeProvider>();
    final notifProv = context.watch<NotificationProvider>();
    final budget = context.watch<BudgetProvider>();
    final unreadNotifs = notifProv.unreadCount;
    final isDark = themeProv.isDark(context);
    final overlayDark = themeProv.effectiveSystemOverlayDark(context);
    final isAdmin = auth.isUserAdmin;
    final barBgColor = isDark ? Colors.black : Colors.white;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final bool isTinyScreen = screenWidth < 320;
    final bool isCompactScreen = screenWidth < 390;

    if (_pendingOpenAddTx && !budget.isLoading) {
      _pendingOpenAddTx = false;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _openAddTransactionFromNotification();
      });
    }

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        toolbarHeight: isCompactScreen ? 66 : 74,
        elevation: 0,
        backgroundColor: barBgColor,
        surfaceTintColor: Colors.transparent,
        automaticallyImplyLeading: false,
        systemOverlayStyle: SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness:
              overlayDark ? Brightness.light : Brightness.dark,
          statusBarBrightness:
              overlayDark ? Brightness.dark : Brightness.light,
          systemNavigationBarColor: barBgColor,
          systemNavigationBarIconBrightness:
              overlayDark ? Brightness.light : Brightness.dark,
        ),
        titleSpacing: isCompactScreen ? 12 : 16,
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Container(
            color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            height: 1,
          ),
        ),
        title: Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            // High Priority: Brand mark + Name (auto-scales smoothly on narrow phones)
            Expanded(
              child: Align(
                alignment: Alignment.centerLeft,
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  alignment: Alignment.centerLeft,
                  child: Row(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.center,
                    children: [
                      Material(
                        color: Colors.transparent,
                        borderRadius: BorderRadius.circular(12),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => widget.onTabTapped(0),
                          borderRadius: BorderRadius.circular(12),
                          child: Ink(
                            width: isCompactScreen ? 36 : 40,
                            height: isCompactScreen ? 36 : 40,
                            decoration: BoxDecoration(
                              gradient: AppColors.primaryGradient,
                              borderRadius: BorderRadius.circular(12),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.primaryIndigo
                                      .withValues(alpha: 0.35),
                                  blurRadius: 8,
                                  offset: const Offset(0, 2),
                                ),
                              ],
                            ),
                            child: Center(
                              child: Text(
                                '₹',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: isCompactScreen ? 20 : 22,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ),
                      SizedBox(width: isCompactScreen ? 8 : 12),
                      GestureDetector(
                        behavior: HitTestBehavior.opaque,
                        onTap: () => widget.onTabTapped(0),
                        child: ShaderMask(
                          shaderCallback: (bounds) =>
                              AppColors.primaryGradient.createShader(bounds),
                          child: Text(
                            'IN & OUT',
                            maxLines: 1,
                            softWrap: false,
                            style: TextStyle(
                              fontSize: isCompactScreen ? 18 : 21,
                              fontWeight: FontWeight.w800,
                              letterSpacing: -0.5,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(width: 8),

            // High Priority: Notification Bell button
            Container(
              margin: EdgeInsets.only(
                right: (isAdmin || !isTinyScreen) ? 6 : 0,
              ),
              decoration: BoxDecoration(
                color:
                    isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
                shape: BoxShape.circle,
              ),
              child: Stack(
                clipBehavior: Clip.none,
                children: [
                  IconButton(
                    onPressed: () => NotificationSheet.show(context),
                    icon: Icon(
                      unreadNotifs > 0
                          ? Icons.notifications_active_rounded
                          : Icons.notifications_none_rounded,
                      color: unreadNotifs > 0
                          ? (isDark
                              ? const Color(0xFFA78BFA)
                              : AppColors.primaryViolet)
                          : (isDark
                              ? const Color(0xFF94A3B8)
                              : const Color(0xFF64748B)),
                      size: 20,
                    ),
                    tooltip: 'Notifications',
                    constraints: BoxConstraints(
                      minWidth: isCompactScreen ? 34 : 38,
                      minHeight: isCompactScreen ? 34 : 38,
                    ),
                    padding: EdgeInsets.zero,
                  ),
                  if (unreadNotifs > 0)
                    Positioned(
                      top: 3,
                      right: 3,
                      child: Container(
                        padding: const EdgeInsets.all(3.5),
                        decoration: const BoxDecoration(
                          color: Color(0xFFEF4444),
                          shape: BoxShape.circle,
                        ),
                        constraints:
                            const BoxConstraints(minWidth: 10, minHeight: 10),
                      ),
                    ),
                ],
              ),
            ),

            // Medium Priority: Admin Portal (full pill >=390dp, compact icon <390dp)
            if (isAdmin)
              Padding(
                padding: EdgeInsets.only(right: !isTinyScreen ? 6 : 0),
                child: Tooltip(
                  message: 'Admin Panel',
                  child: InkWell(
                    onTap: () => Navigator.of(context, rootNavigator: true)
                        .pushNamed('/admin'),
                    borderRadius: BorderRadius.circular(14),
                    child: Container(
                      padding: isCompactScreen
                          ? const EdgeInsets.all(8)
                          : const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 7,
                            ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryPurple.withValues(alpha: 0.12),
                        border: Border.all(
                          color:
                              AppColors.primaryPurple.withValues(alpha: 0.35),
                        ),
                        borderRadius: BorderRadius.circular(14),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          const Icon(
                            Icons.shield_outlined,
                            size: 16,
                            color: AppColors.primaryPurple,
                          ),
                          if (!isCompactScreen) ...[
                            const SizedBox(width: 4),
                            const Text(
                              'Admin',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.bold,
                                color: AppColors.primaryPurple,
                              ),
                            ),
                          ],
                        ],
                      ),
                    ),
                  ),
                ),
              ),

            // Low Priority: Profile shortcut (hidden only <320dp since Accounts tab exists)
            if (!isTinyScreen)
              Tooltip(
                message: 'Accounts & Profile',
                child: Material(
                  color: Colors.transparent,
                  shape: const CircleBorder(),
                  child: InkWell(
                    customBorder: const CircleBorder(),
                    onTap: () => widget.onTabTapped(2),
                    child: Container(
                      width: isCompactScreen ? 34 : 38,
                      height: isCompactScreen ? 34 : 38,
                      decoration: const BoxDecoration(
                        gradient: AppColors.primaryGradient,
                        shape: BoxShape.circle,
                      ),
                      child: Center(
                        child: Icon(
                          Icons.person_rounded,
                          color: Colors.white,
                          size: isCompactScreen ? 19 : 22,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
      body: ValueListenableBuilder<int>(
        valueListenable: widget.tabIndexNotifier,
        builder: (_, currentIndex, _) => IndexedStack(
          index: currentIndex,
          children: widget.screens,
        ),
      ),
    );
  }
}
