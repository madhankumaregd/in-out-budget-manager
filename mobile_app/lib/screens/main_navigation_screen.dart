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
import '../widgets/swipeable_nav_bar.dart';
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
  static const int _transactionsTabIndex = 1;
  static const List<NavTabItem> _navItems = [
    NavTabItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
    NavTabItem(icon: Icons.history_rounded, label: 'Transactions'),
    NavTabItem(icon: Icons.account_balance_wallet_rounded, label: 'Accounts'),
  ];

  late final ValueNotifier<int> _tabIndexNotifier;
  late final ValueNotifier<bool> _lockCenterSwipeNotifier;
  late final ValueNotifier<int> _transactionsReturnToPresentNotifier;
  late final PageController _pageController;
  final GlobalKey<ThemeExplosionEffectState> _explosionKey = GlobalKey();
  final GlobalKey<NavigatorState> _nestedNavKey = GlobalKey<NavigatorState>();
  String? _lastNotifEvalSig;

  late final List<Widget> _screens;

  @override
  void initState() {
    super.initState();
    _tabIndexNotifier = ValueNotifier<int>(widget.initialIndex);
    _lockCenterSwipeNotifier =
        ValueNotifier<bool>(widget.initialIndex == _transactionsTabIndex);
    _transactionsReturnToPresentNotifier = ValueNotifier<int>(0);
    _pageController = PageController(initialPage: widget.initialIndex);
    _screens = [
      const DashboardScreen(key: PageStorageKey('dashboard_screen_tab')),
      TransactionsScreen(
        key: const PageStorageKey('transactions_screen_tab'),
        presentMonthTrigger: _transactionsReturnToPresentNotifier,
      ),
      const AccountsScreen(key: PageStorageKey('accounts_screen_tab')),
    ];
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<ThemeProvider>().consumePendingNewAccountDefaults();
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
    _lockCenterSwipeNotifier.dispose();
    _transactionsReturnToPresentNotifier.dispose();
    _pageController.dispose();
    super.dispose();
  }

  void _syncLockStateForPage(int settledPage) {
    final shouldLock = settledPage == _transactionsTabIndex;
    if (_lockCenterSwipeNotifier.value != shouldLock) {
      _lockCenterSwipeNotifier.value = shouldLock;
    }
  }

  void _onTabTapped(int index) {
    // Dismiss any open modal sheet/dialog inside the content navigator
    _nestedNavKey.currentState?.popUntil((route) => route.isFirst);
    final target = index.clamp(0, _screens.length - 1);
    if (target == _transactionsTabIndex) {
      _transactionsReturnToPresentNotifier.value++;
    }
    if (_tabIndexNotifier.value != target) {
      _tabIndexNotifier.value = target;
    }
    if (_pageController.hasClients) {
      _pageController
          .animateToPage(
            target,
            duration: const Duration(milliseconds: 300),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (!mounted) return;
            final settled = (_pageController.hasClients &&
                    _pageController.position.hasContentDimensions &&
                    _pageController.page != null
                ? _pageController.page!
                : target.toDouble())
                .round()
                .clamp(0, _screens.length - 1);
            _syncLockStateForPage(settled);
          });
    } else {
      _syncLockStateForPage(target);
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
            _onTabTapped(0);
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
                  lockCenterSwipeNotifier: _lockCenterSwipeNotifier,
                  pageController: _pageController,
                  screens: _screens,
                  onTabTapped: _onTabTapped,
                ),
              );
            },
          ),
          bottomNavigationBar: SwipeableBottomNavBar(
            pageController: _pageController,
            tabIndexNotifier: _tabIndexNotifier,
            items: _navItems,
            isDark: isDark,
            onTabTapped: _onTabTapped,
            onBeforeHorizontalDrag: () {
              _nestedNavKey.currentState?.popUntil((route) => route.isFirst);
            },
            onHorizontalDragSettled: _syncLockStateForPage,
          ),
        ),
      ),
    );
  }
}

class _MainNavigationHomeScaffold extends StatefulWidget {
  final GlobalKey<ThemeExplosionEffectState> explosionKey;
  final ValueNotifier<int> tabIndexNotifier;
  final ValueNotifier<bool> lockCenterSwipeNotifier;
  final PageController pageController;
  final List<Widget> screens;
  final ValueChanged<int> onTabTapped;

  const _MainNavigationHomeScaffold({
    required this.explosionKey,
    required this.tabIndexNotifier,
    required this.lockCenterSwipeNotifier,
    required this.pageController,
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
        title: MainTopNavTitle(
          isDark: isDark,
          isCompactScreen: isCompactScreen,
          isAdmin: isAdmin,
          unreadNotifs: unreadNotifs,
          onBrandTap: () => widget.onTabTapped(0),
          onAdminTap: () => Navigator.of(context, rootNavigator: true)
              .pushNamed('/admin'),
          onNotificationsTap: () => NotificationSheet.show(context),
        ),
      ),
      body: SwipeableTabPageView(
        pageController: widget.pageController,
        tabIndexNotifier: widget.tabIndexNotifier,
        lockCenterSwipeNotifier: widget.lockCenterSwipeNotifier,
        screens: widget.screens,
      ),
    );
  }
}

/// Top AppBar title row keeping Brand + Admin (left, admin-only) and ONLY
/// Notification bell in the rightmost corner (no top profile shortcut).
class MainTopNavTitle extends StatelessWidget {
  final bool isDark;
  final bool isCompactScreen;
  final bool isAdmin;
  final int unreadNotifs;
  final VoidCallback onBrandTap;
  final VoidCallback onAdminTap;
  final VoidCallback onNotificationsTap;

  const MainTopNavTitle({
    super.key,
    required this.isDark,
    required this.isCompactScreen,
    required this.isAdmin,
    required this.unreadNotifs,
    required this.onBrandTap,
    required this.onAdminTap,
    required this.onNotificationsTap,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        // Left side: Brand mark + Name + (for Admin only) Admin Panel button
        Expanded(
          child: Align(
            alignment: Alignment.centerLeft,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Flexible(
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
                            onTap: onBrandTap,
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
                          onTap: onBrandTap,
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
                if (isAdmin)
                  Padding(
                    padding: EdgeInsets.only(left: isCompactScreen ? 8 : 12),
                    child: Tooltip(
                      message: 'Admin Panel',
                      child: InkWell(
                        key: const ValueKey('top_admin_panel_button'),
                        onTap: onAdminTap,
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                          padding: isCompactScreen
                              ? const EdgeInsets.all(7)
                              : const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 7,
                                ),
                          decoration: BoxDecoration(
                            color: AppColors.accentTint(isDark),
                            border: Border.all(
                              color: AppColors.accent(isDark)
                                  .withValues(alpha: 0.35),
                            ),
                            borderRadius: BorderRadius.circular(14),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            crossAxisAlignment: CrossAxisAlignment.center,
                            children: [
                              Icon(
                                Icons.shield_outlined,
                                size: 16,
                                color: AppColors.accent(isDark),
                              ),
                              if (!isCompactScreen) ...[
                                const SizedBox(width: 4),
                                Text(
                                  'Admin',
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: AppColors.accent(isDark),
                                  ),
                                ),
                              ],
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        ),
        const SizedBox(width: 8),

        // Rightmost corner ONLY: Notification Bell button
        Container(
          key: const ValueKey('top_notification_button'),
          decoration: BoxDecoration(
            color:
                isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            shape: BoxShape.circle,
          ),
          child: Stack(
            clipBehavior: Clip.none,
            children: [
              IconButton(
                onPressed: onNotificationsTap,
                icon: Icon(
                  unreadNotifs > 0
                      ? Icons.notifications_active_rounded
                      : Icons.notifications_none_rounded,
                  color: unreadNotifs > 0
                      ? AppColors.accent(isDark)
                      : AppColors.textHint(isDark),
                  size: 20,
                ),
                tooltip: 'Notifications',
                constraints: BoxConstraints(
                  minWidth: isCompactScreen ? 36 : 40,
                  minHeight: isCompactScreen ? 36 : 40,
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
      ],
    );
  }
}
