import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:mobile_app/models/account_model.dart';
import 'package:mobile_app/models/notification_model.dart';
import 'package:mobile_app/models/transaction_model.dart';
import 'package:mobile_app/providers/budget_provider.dart';
import 'package:mobile_app/providers/theme_provider.dart';
import 'package:mobile_app/screens/auth/login_screen.dart';
import 'package:mobile_app/services/notification_service.dart';
import 'package:mobile_app/widgets/account_detail_sheet.dart';
import 'package:mobile_app/widgets/circular_theme_explosion.dart';
import 'package:mobile_app/widgets/dashboard_detail_sheet.dart';
import 'package:mobile_app/widgets/edit_profile_sheet.dart';
import 'package:mobile_app/widgets/month_swipe_container.dart';
import 'package:mobile_app/widgets/swipe_dismiss_bottom_sheet.dart';

void main() {
  group('Initial Balance Exclusion', () {
    test('identifies opening/initial balance transactions properly', () {
      final initTx = TransactionModel(
        id: '1',
        type: 'income',
        amount: 5000,
        category: 'Initial Balance',
        fromAccountId: 'acc1',
        date: DateTime.now(),
        description: 'Initial account balance',
        createdAt: DateTime.now(),
      );
      final salaryTx = TransactionModel(
        id: '2',
        type: 'income',
        amount: 20000,
        category: 'Salary',
        fromAccountId: 'acc1',
        date: DateTime.now(),
        description: 'Monthly pay',
        createdAt: DateTime.now(),
      );

      expect(BudgetProvider.isInitialBalanceTx(initTx), isTrue);
      expect(BudgetProvider.isInitialBalanceTx(salaryTx), isFalse);
    });
  });

  group('MonthSwipeContainer', () {
    testWidgets('drag left-to-right navigates to previous month and right-to-left to next month',
        (WidgetTester tester) async {
      DateTime activeMonth = DateTime(2026, 12, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SizedBox(
              width: 360,
              height: 400,
              child: StatefulBuilder(
                builder: (context, setState) {
                  return MonthSwipeContainer(
                    selectedMonth: activeMonth,
                    backgroundColor: Colors.white,
                    onMonthChanged: (next) {
                      setState(() => activeMonth = next);
                    },
                    builder: (_, month) => SizedBox(
                      width: 360,
                      height: 300,
                      child: Center(
                        child: Text('${month.year}-${month.month}'),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );

      expect(find.text('2026-12'), findsOneWidget);

      // Swipe left-to-right -> Previous month (Nov 2026)
      await tester.fling(
        find.byType(MonthSwipeContainer),
        const Offset(200, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(find.text('2026-11'), findsOneWidget);

      // Swipe right-to-left -> Next month (Dec 2026)
      await tester.fling(
        find.byType(MonthSwipeContainer),
        const Offset(-200, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(find.text('2026-12'), findsOneWidget);
    });
  });

  group('AccountDetailSheet', () {
    testWidgets('renders current month daily balance trend with today at right edge and supports clean swipe',
        (WidgetTester tester) async {
      final now = DateTime.now();
      final acc = AccountModel(
        id: 'acc_1',
        name: 'Wallet',
        type: 'cash',
        balance: 1500,
        currency: 'INR',
        createdAt: now.subtract(const Duration(days: 40)),
      );
      final prevMonth = DateTime(now.year, now.month - 1, 15);
      final txs = [
        TransactionModel(
          id: 't1',
          type: 'expense',
          amount: 200,
          category: 'Food',
          fromAccountId: 'acc_1',
          date: DateTime(now.year, now.month, 1),
          description: 'Lunch',
          createdAt: now,
        ),
        TransactionModel(
          id: 't2',
          type: 'income',
          amount: 500,
          category: 'Freelance',
          fromAccountId: 'acc_1',
          date: prevMonth,
          description: 'Gig',
          createdAt: prevMonth,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: AccountDetailSheet(
                account: acc,
                transactions: txs,
                onEdit: () {},
                onDelete: () {},
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      // Current month transactions (1) and right-edge today label are visible
      expect(find.text('1 records'), findsOneWidget);
      expect(find.textContaining('${now.month}/${now.day}'), findsWidgets);

      // Swiping left-to-right on MonthSwipeContainer cleanly switches to previous month
      await tester.fling(
        find.byType(MonthSwipeContainer),
        const Offset(220, 0),
        800,
      );
      await tester.pumpAndSettle();
      expect(find.text('Jump to Current Month'), findsOneWidget);
    });
  });

  group('SwipeDismissBottomSheet Lower-Area Swipe Detection', () {
    testWidgets('detects horizontal month swipe in lower blank area below short card',
        (WidgetTester tester) async {
      DateTime activeMonth = DateTime(2026, 12, 1);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  SwipeDismissBottomSheet.show(
                    context: context,
                    title: 'Spending Test',
                    child: StatefulBuilder(
                      builder: (ctx, setState) => Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          const SizedBox(height: 48, child: Center(child: Text('Header'))),
                          const SizedBox(height: 14),
                          MonthSwipeContainer(
                            selectedMonth: activeMonth,
                            backgroundColor: Colors.white,
                            onMonthChanged: (m) => setState(() => activeMonth = m),
                            builder: (_, month) => Container(
                              height: 60,
                              alignment: Alignment.center,
                              child: Text('${month.year}-${month.month}'),
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
                child: const Text('Open'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open'));
      await tester.pumpAndSettle();

      expect(find.text('2026-12'), findsOneWidget);

      // Verify MonthSwipeContainer stretched well below the 60px card into the lower blank sheet space
      final swipeRect = tester.getRect(find.byType(MonthSwipeContainer));
      expect(swipeRect.height, greaterThan(220));

      // Drag left-to-right near the bottom blank region of the sheet (completely below the 60px card)
      await tester.flingFrom(
        Offset(swipeRect.left + 40, swipeRect.bottom - 24),
        const Offset(240, 0),
        900,
      );
      await tester.pumpAndSettle();

      expect(find.text('2026-11'), findsOneWidget);
    });
  });

  group('DashboardDetailSheet Month Swiping', () {
    testWidgets('displays selected month income and swipes to previous month',
        (WidgetTester tester) async {
      final now = DateTime.now();
      final prevMonth = DateTime(now.year, now.month - 1, 10);
      final txs = [
        TransactionModel(
          id: 'inc1',
          type: 'income',
          amount: 1200,
          category: 'Salary',
          fromAccountId: 'a1',
          date: DateTime(now.year, now.month, 5),
          description: 'Nov Bonus',
          createdAt: now,
        ),
        TransactionModel(
          id: 'inc2',
          type: 'income',
          amount: 850,
          category: 'Freelance',
          fromAccountId: 'a1',
          date: prevMonth,
          description: 'Oct Gig',
          createdAt: prevMonth,
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              child: DashboardDetailSheet(
                mode: 'income',
                accounts: const [],
                transactions: txs,
                initialMonth: DateTime(now.year, now.month),
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('Nov Bonus'), findsOneWidget);
      expect(find.text('Oct Gig'), findsNothing);

      // Swipe left-to-right for previous month
      await tester.fling(
        find.byType(MonthSwipeContainer),
        const Offset(220, 0),
        800,
      );
      await tester.pumpAndSettle();

      expect(find.text('Oct Gig'), findsOneWidget);
      expect(find.text('Nov Bonus'), findsNothing);
    });
  });

  group('NotificationModel Offline JSON Persistence', () {
    test('round-trips through toJson and fromJson preserving read state & metadata', () {
      final ts = DateTime(2026, 12, 3, 19, 0);
      final original = NotificationModel(
        id: 'daily_7pm_2026-12-03',
        title: 'Daily Check-In · 7:00 PM',
        message: 'Review your budget',
        type: 'daily_7pm',
        severity: 'info',
        read: false,
        createdAt: ts,
        metadata: {'date': '2026-12-03', 'pendingSync': true},
      );

      final restored = NotificationModel.fromJson(original.toJson());
      expect(restored.id, original.id);
      expect(restored.title, original.title);
      expect(restored.type, 'daily_7pm');
      expect(restored.read, isFalse);
      expect(restored.createdAt, ts);
      expect(restored.metadata?['pendingSync'], isTrue);
    });
  });

  group('EditProfileSheet Popup', () {
    testWidgets('validates inputs inside popup and saves updated profile',
        (WidgetTester tester) async {
      String? savedName;
      String? savedPhone;
      String? savedCurrency;

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => ElevatedButton(
                onPressed: () {
                  EditProfileSheet.show(
                    context: context,
                    initialDisplayName: 'Madhan',
                    email: 'madhan@example.com',
                    initialPhone: '+919876543210',
                    initialCurrency: 'INR',
                    onSave: ({
                      required displayName,
                      required phone,
                      required currency,
                    }) async {
                      savedName = displayName;
                      savedPhone = phone;
                      savedCurrency = currency;
                    },
                  );
                },
                child: const Text('Open Edit Profile'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Edit Profile'));
      await tester.pumpAndSettle();

      expect(find.text('Edit Profile'), findsOneWidget);
      expect(find.text('madhan@example.com'), findsOneWidget);

      // Invalid phone without '+' shows validation banner inside popup
      await tester.enterText(find.widgetWithText(TextField, 'Phone Number'), '9876543210');
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();
      expect(find.textContaining('country code'), findsOneWidget);
      expect(savedName, isNull);

      // Valid edit saves and dismisses popup
      await tester.enterText(find.widgetWithText(TextField, 'Full Name'), 'Madhan EGD');
      await tester.enterText(find.widgetWithText(TextField, 'Phone Number'), '+911234567890');
      await tester.ensureVisible(find.text('Save Changes'));
      await tester.tap(find.text('Save Changes'));
      await tester.pumpAndSettle();

      expect(savedName, 'Madhan EGD');
      expect(savedPhone, '+911234567890');
      expect(savedCurrency, 'INR');
      expect(find.text('Edit Profile'), findsNothing);
    });
  });

  group('Weekly Summary Formatting', () {
    test('computes Sunday-Saturday earned, spent, and net flow excluding initial balance', () {
      // Saturday Dec 6, 2026 -> Sunday is Nov 29? No, Dec 6 2026 is Sunday!
      // Let's use Saturday Dec 5, 2026 (Sun Nov 29 - Sat Dec 5).
      final sat = DateTime(2026, 12, 5, 21, 0);
      final txs = [
        TransactionModel(
          id: 'init',
          type: 'income',
          amount: 10000,
          category: 'Initial Balance',
          fromAccountId: 'a1',
          date: DateTime(2026, 12, 1),
          description: 'Initial balance',
          createdAt: sat,
        ),
        TransactionModel(
          id: 'inc',
          type: 'income',
          amount: 2500,
          category: 'Freelance',
          fromAccountId: 'a1',
          date: DateTime(2026, 12, 2),
          description: 'Client work',
          createdAt: sat,
        ),
        TransactionModel(
          id: 'exp',
          type: 'expense',
          amount: 800,
          category: 'Food',
          fromAccountId: 'a1',
          date: DateTime(2026, 12, 4),
          description: 'Dinner',
          createdAt: sat,
        ),
        TransactionModel(
          id: 'prev_week',
          type: 'expense',
          amount: 5000,
          category: 'Shopping',
          fromAccountId: 'a1',
          date: DateTime(2026, 11, 28), // Previous Saturday (excluded)
          description: 'Old',
          createdAt: sat,
        ),
      ];

      final stats = NotificationService.computeWeeklySummary(txs, now: sat);
      expect(stats.earned, 2500.0);
      expect(stats.spent, 800.0);
      expect(stats.netFlow, 1700.0);
      expect(stats.txCount, 3);
      expect(
        stats.formatMessage('₹'),
        'Earned: ₹2500.00, Spent: ₹800.00, Net flow: +₹1700.00',
      );
    });
  });

  group('Theme Burst & System Bar Synchronization', () {
    testWidgets(
      'holds prior status-bar brightness during burst and avoids 0ms full-screen flash',
      (WidgetTester tester) async {
        final themeProvider = ThemeProvider();
        final explosionKey = GlobalKey<ThemeExplosionEffectState>();

        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeProvider>.value(
            value: themeProvider,
            child: MaterialApp(
              home: ThemeExplosionEffect(
                key: explosionKey,
                child: const Scaffold(
                  body: SizedBox.expand(child: Text('Body')),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        late BuildContext capturedCtx;
        await tester.pumpWidget(
          ChangeNotifierProvider<ThemeProvider>.value(
            value: themeProvider,
            child: MaterialApp(
              home: ThemeExplosionEffect(
                key: explosionKey,
                child: Scaffold(
                  body: Builder(
                    builder: (ctx) {
                      capturedCtx = ctx;
                      return const SizedBox.expand(child: Text('Body'));
                    },
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        // Trigger explosion to dark mode synchronously (before advancing animation frames)
        final future = explosionKey.currentState!.explode(
          origin: const Offset(160, 320),
          toDarkMode: true,
          onTrigger: () => themeProvider.setThemeMode(ThemeMode.dark),
        );

        await tester.runAsync(() async {
          await Future<void>.delayed(const Duration(milliseconds: 20));
        });
        await tester.pump();

        // Status bar icons remain light-mode dark icons until the circular sweep reaches top
        expect(themeProvider.isDark(capturedCtx), isTrue);
        expect(themeProvider.effectiveSystemOverlayDark(capturedCtx), isFalse);

        // Clip bounds on initial explosion frame must start from 0-radius, not full screen
        final clipWidget = tester.widget<ClipPath>(find.byType(ClipPath));
        final initialBounds =
            clipWidget.clipper!.getClip(const Size(320, 640)).getBounds();
        expect(initialBounds.width, lessThan(50.0));

        await tester.pumpAndSettle();
        await future;
        expect(themeProvider.effectiveSystemOverlayDark(capturedCtx), isTrue);
      },
    );
  });

  group('LoginScreen Compact Layout & Validation', () {
    testWidgets(
      'fits compact 320x568 viewport without overflow and validates User ID vs password',
      (WidgetTester tester) async {
        await tester.binding.setSurfaceSize(const Size(320, 568));
        addTearDown(() => tester.binding.setSurfaceSize(null));

        await tester.pumpWidget(
          const MaterialApp(
            home: LoginScreen(),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.text('Create Account'), findsOneWidget);
        expect(find.text('Continue with Google'), findsOneWidget);

        // Empty User ID validation
        await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.pump();
        expect(
          find.text('Please enter your User ID (email address).'),
          findsOneWidget,
        );

        // Invalid User ID format
        await tester.enterText(
          find.widgetWithText(TextField, 'Email Address'),
          'not-an-email',
        );
        await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.pump();
        expect(
          find.text('Invalid User ID: Please enter a valid email address.'),
          findsOneWidget,
        );

        // Valid User ID but missing password
        await tester.enterText(
          find.widgetWithText(TextField, 'Email Address'),
          'user@example.com',
        );
        await tester.ensureVisible(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.tap(find.widgetWithText(ElevatedButton, 'Sign In'));
        await tester.pump();
        expect(
          find.text('Password mismatch: Please enter your password.'),
          findsOneWidget,
        );
      },
    );
  });
}
