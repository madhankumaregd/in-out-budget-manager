import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:firebase_core/firebase_core.dart';
import 'firebase_options.dart';

import 'core/constants/app_colors.dart';
import 'core/theme/app_theme.dart';
import 'providers/app_lock_provider.dart';
import 'providers/auth_provider.dart';
import 'providers/budget_provider.dart';
import 'providers/admin_provider.dart';
import 'providers/theme_provider.dart';
import 'providers/notification_provider.dart';
import 'services/notification_service.dart';
import 'widgets/app_lock_screen.dart';

import 'screens/auth/login_screen.dart';
import 'screens/auth/onboarding_screen.dart';
import 'screens/main_navigation_screen.dart';
import 'screens/admin/admin_login_screen.dart';
import 'screens/admin/admin_layout_screen.dart';

void main() async {
  WidgetsFlutterBinding.ensureInitialized();
  await SystemChrome.setPreferredOrientations([
    DeviceOrientation.portraitUp,
    DeviceOrientation.portraitDown,
  ]);
  await Firebase.initializeApp(
    options: DefaultFirebaseOptions.currentPlatform,
  );
  await NotificationService.instance.initLocalNotifications();
  runApp(const InOutBudgetApp());
}

class InOutBudgetApp extends StatelessWidget {
  const InOutBudgetApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider(create: (_) => ThemeProvider()),
        ChangeNotifierProvider(create: (_) => AppLockProvider()),
        ChangeNotifierProvider(create: (_) => AuthProvider()),
        ChangeNotifierProxyProvider<AuthProvider, BudgetProvider>(
          create: (_) => BudgetProvider(),
          update: (_, auth, budget) {
            final b = budget ?? BudgetProvider();
            b.setUser(auth.currentUser?.uid);
            return b;
          },
        ),
        ChangeNotifierProxyProvider<AuthProvider, NotificationProvider>(
          create: (_) => NotificationProvider(),
          update: (_, auth, notif) {
            final n = notif ?? NotificationProvider();
            n.setUser(auth.currentUser?.uid);
            return n;
          },
        ),
        ChangeNotifierProvider(create: (_) => AdminProvider()),
      ],
      child: Consumer<ThemeProvider>(
        builder: (context, themeProvider, _) {
          final isDark = themeProvider.isDark(context);
          final overlayDark = themeProvider.effectiveSystemOverlayDark(context);
          SystemChrome.setSystemUIOverlayStyle(
            SystemUiOverlayStyle(
              statusBarColor: Colors.transparent,
              statusBarIconBrightness: overlayDark ? Brightness.light : Brightness.dark,
              statusBarBrightness: overlayDark ? Brightness.dark : Brightness.light,
              systemNavigationBarColor: AppColors.navBar(isDark),
              systemNavigationBarIconBrightness: overlayDark ? Brightness.light : Brightness.dark,
            ),
          );
          return MaterialApp(
            title: 'IN & OUT Budget Manager',
            debugShowCheckedModeBanner: false,
            theme: AppTheme.lightTheme,
            darkTheme: AppTheme.darkTheme,
            themeMode: themeProvider.themeMode,
            home: const AuthWrapper(),
            builder: (context, child) {
              final media = MediaQuery.of(context);
              return MediaQuery(
                data: media.copyWith(
                  textScaler: TextScaler.linear(themeProvider.textScale),
                ),
                child: _AppSecurityShell(child: child ?? const SizedBox.shrink()),
              );
            },
            routes: {
              '/auth': (context) => const AuthWrapper(),
              '/login': (context) => const LoginScreen(),
              '/onboarding': (context) => const OnboardingScreen(),
              '/dashboard': (context) => const MainNavigationScreen(initialIndex: 0),
              '/transactions': (context) => const MainNavigationScreen(initialIndex: 1),
              '/accounts': (context) => const MainNavigationScreen(initialIndex: 2),
              '/admin': (context) => const AdminAuthWrapper(),
              '/admin/panel': (context) => const AdminAuthWrapper(),
            },
          );
        },
      ),
    );
  }
}

class AuthWrapper extends StatefulWidget {
  const AuthWrapper({super.key});

  @override
  State<AuthWrapper> createState() => _AuthWrapperState();
}

class _AuthWrapperState extends State<AuthWrapper> {
  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();

    if (auth.isInitializing) {
      return AnnotatedRegion<SystemUiOverlayStyle>(
        value: const SystemUiOverlayStyle(
          statusBarColor: Colors.transparent,
          statusBarIconBrightness: Brightness.light,
          statusBarBrightness: Brightness.dark,
        ),
        child: Scaffold(
          body: Container(
            decoration: const BoxDecoration(
              gradient: AppColors.backgroundGradient,
            ),
            child: SafeArea(
              child: Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(22),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.black.withValues(alpha: 0.15),
                            blurRadius: 20,
                            offset: const Offset(0, 8),
                          ),
                        ],
                      ),
                      child: Center(
                        child: ShaderMask(
                          shaderCallback: (bounds) =>
                              AppColors.primaryGradient.createShader(bounds),
                          child: const Text(
                            '₹',
                            style: TextStyle(
                              fontSize: 42,
                              fontWeight: FontWeight.w900,
                              color: Colors.white,
                            ),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: 24),
                    const Text(
                      'IN & OUT',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.w900,
                        color: Colors.white,
                        letterSpacing: -0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Smart Personal Finance',
                      style: TextStyle(
                        fontSize: 14,
                        color: Colors.white70,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    const SizedBox(height: 36),
                    const SizedBox(
                      width: 24,
                      height: 24,
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2.5,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      );
    }

    // Account deactivated notice (stays visible even after forced sign-out)
    if (auth.accountDisabledNotice ||
        (auth.currentUser != null && auth.isUserDisabled)) {
      final isDark = Theme.of(context).brightness == Brightness.dark;
      return Scaffold(
        backgroundColor: Theme.of(context).scaffoldBackgroundColor,
        body: SafeArea(
          child: Center(
            child: Padding(
              padding: const EdgeInsets.all(32),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  const Icon(
                    Icons.block_rounded,
                    size: 64,
                    color: AppColors.expenseRed,
                  ),
                  const SizedBox(height: 16),
                  Text(
                    'Account Deactivated',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.bold,
                      color: isDark ? Colors.white : AppColors.textPrimary,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Your account has been deactivated by the system administrator. Please reach out to egdmadhankumar@gmail.com for assistance.',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: isDark
                          ? AppColors.textMuted
                          : AppColors.textSecondary,
                    ),
                  ),
                  const SizedBox(height: 24),
                  ElevatedButton(
                    onPressed: () => auth.dismissDisabledNotice(),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryIndigo,
                      foregroundColor: Colors.white,
                    ),
                    child: const Text('Back to Login'),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    // User is not logged in
    if (auth.currentUser == null) {
      return const LoginScreen();
    }

    // Needs onboarding
    if (auth.needsOnboarding) {
      return const OnboardingScreen();
    }

    // Authenticated & ready
    return const MainNavigationScreen();
  }
}

/// Observes lifecycle transitions and user pointer activity across the whole app
/// to enforce 7-day inactivity session expiry and App Lock (with 1-min grace period).
class _AppSecurityShell extends StatefulWidget {
  final Widget child;
  const _AppSecurityShell({required this.child});

  @override
  State<_AppSecurityShell> createState() => _AppSecurityShellState();
}

class _AppSecurityShellState extends State<_AppSecurityShell>
    with WidgetsBindingObserver {
  bool _requestedNotifPerm = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (!mounted) return;
    final auth = context.read<AuthProvider>();
    final appLock = context.read<AppLockProvider>();

    if (state == AppLifecycleState.paused) {
      appLock.onAppPaused();
      if (!appLock.shouldBlockScreen) {
        auth.touchUserActivity(force: true);
      }
    } else if (state == AppLifecycleState.resumed) {
      unawaited(_handleResume(auth, appLock));
    }
  }

  Future<void> _handleResume(
    AuthProvider auth,
    AppLockProvider appLock,
  ) async {
    final expired = await auth.checkInactivityAndExpireIfNeeded();
    if (!expired && mounted) {
      auth.touchUserActivity(force: true);
      unawaited(auth.refreshAdminConfig());
    }
    if (mounted) {
      await appLock.onAppResumed();
    }
  }

  @override
  Widget build(BuildContext context) {
    final appLock = context.watch<AppLockProvider>();
    final blocked = appLock.shouldBlockScreen;

    if (appLock.isInitialized && !blocked && !_requestedNotifPerm) {
      _requestedNotifPerm = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) {
          NotificationService.instance.requestNotificationPermission();
        }
      });
    }

    return Listener(
      behavior: HitTestBehavior.translucent,
      onPointerDown: (_) {
        if (!blocked) {
          context.read<AuthProvider>().touchUserActivity();
        }
      },
      child: Stack(
        children: [
          Visibility(
            visible: !blocked,
            maintainState: true,
            child: widget.child,
          ),
          if (blocked)
            const Positioned.fill(
              child: AppLockScreen(),
            ),
        ],
      ),
    );
  }
}

class AdminAuthWrapper extends StatelessWidget {
  const AdminAuthWrapper({super.key});

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final admin = context.watch<AdminProvider>();
    if (admin.isAdminAuthenticated) {
      if (auth.currentUser != null && !auth.isUserAdmin) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (admin.isAdminAuthenticated) {
            admin.adminLogout();
          }
        });
        return const AdminLoginScreen();
      }
      return const AdminLayoutScreen();
    }
    return const AdminLoginScreen();
  }
}
