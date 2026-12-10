import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:mobile_app/core/constants/app_colors.dart';
import 'package:mobile_app/core/constants/app_constants.dart';
import 'package:mobile_app/core/utils/currency_formatter.dart';
import 'package:mobile_app/models/account_model.dart';
import 'package:mobile_app/models/notification_model.dart';
import 'package:mobile_app/models/transaction_model.dart';
import 'package:mobile_app/models/user_profile_model.dart';
import 'package:mobile_app/providers/app_lock_provider.dart';
import 'package:mobile_app/providers/auth_provider.dart';
import 'package:mobile_app/providers/budget_provider.dart';
import 'package:mobile_app/providers/theme_provider.dart';
import 'package:mobile_app/screens/auth/login_screen.dart';
import 'package:mobile_app/screens/main_navigation_screen.dart';
import 'package:mobile_app/screens/transactions/transactions_screen.dart';
import 'package:mobile_app/services/notification_service.dart';
import 'package:mobile_app/services/session_security_service.dart';
import 'package:mobile_app/widgets/account_detail_sheet.dart';
import 'package:mobile_app/widgets/anchored_dropdown_field.dart';
import 'package:mobile_app/widgets/app_lock_screen.dart';
import 'package:mobile_app/widgets/circular_theme_explosion.dart';
import 'package:mobile_app/widgets/dashboard_detail_sheet.dart';
import 'package:mobile_app/widgets/edit_profile_sheet.dart';
import 'package:mobile_app/widgets/month_swipe_container.dart';
import 'package:mobile_app/widgets/stat_card.dart';
import 'package:mobile_app/widgets/swipe_dismiss_bottom_sheet.dart';
import 'package:mobile_app/widgets/swipeable_nav_bar.dart';
import 'package:mobile_app/widgets/transfer_sheet.dart';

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

  group('CurrencyFormatter & AccountConstants Compatibility', () {
    test('formats positive and negative compact and standard values cleanly', () {
      expect(CurrencyFormatter.formatCompact(50000), '₹50.0K');
      expect(CurrencyFormatter.formatCompact(-50000), '-₹50.0K');
      expect(CurrencyFormatter.formatCompact(-1500000), '-₹15.0L');
      expect(CurrencyFormatter.format(-1250.5, currency: '\$'), '-\$1,250.50');
    });

    test('includes cash and investment account types for editor dropdown safety', () {
      final ids = AppConstants.accountTypes.map((e) => e['id']).toList();
      expect(ids, containsAll(<String>['bank', 'savings', 'credit_card', 'cash', 'investment', 'other']));
    });
  });

  group('AnchoredDropdownField', () {
    testWidgets('opens option list directly below the selection box with matching width',
        (WidgetTester tester) async {
      String selected = 'food';

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Align(
              alignment: Alignment.topCenter,
              child: Padding(
                padding: const EdgeInsets.only(top: 120, left: 24, right: 24),
                child: StatefulBuilder(
                  builder: (context, setState) {
                    return AnchoredDropdownField<String>(
                      value: selected,
                      decoration: const InputDecoration(labelText: 'Category'),
                      items: const [
                        AnchoredDropdownOption(value: 'food', child: Text('Food')),
                        AnchoredDropdownOption(value: 'rent', child: Text('Rent')),
                      ],
                      onChanged: (val) {
                        if (val != null) setState(() => selected = val);
                      },
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      );

      final triggerFinder = find.byType(AnchoredDropdownField<String>);
      final triggerRect = tester.getRect(triggerFinder);

      await tester.tap(triggerFinder);
      await tester.pumpAndSettle();

      final rentFinder = find.text('Rent').last;
      expect(rentFinder, findsOneWidget);

      final menuMaterial = find
          .ancestor(of: rentFinder, matching: find.byType(Material))
          .first;
      final menuRect = tester.getRect(menuMaterial);

      // Menu opens right below trigger box, matching trigger box width
      expect(menuRect.top, greaterThanOrEqualTo(triggerRect.bottom));
      expect(menuRect.top - triggerRect.bottom, lessThanOrEqualTo(12.0));
      expect(menuRect.width, closeTo(triggerRect.width, 1.5));

      await tester.tap(rentFinder);
      await tester.pumpAndSettle();
      expect(selected, 'rent');
    });
  });

  group('SwipeDismissBottomSheet Auto-Expand on Typing', () {
    testWidgets('starts at 80% height and glides smoothly to top 100% when typing starts',
        (WidgetTester tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.reset);

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: Builder(
              builder: (context) => Center(
                child: ElevatedButton(
                  onPressed: () {
                    SwipeDismissBottomSheet.show(
                      context: context,
                      title: 'Edit Form',
                      child: const Column(
                        children: [
                          TextField(key: Key('typing_trigger_field')),
                        ],
                      ),
                    );
                  },
                  child: const Text('Open Sheet'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('Open Sheet'));
      await tester.pumpAndSettle();

      final initialRect = tester.getRect(find.byType(SwipeDismissBottomSheet));
      expect(initialRect.height, closeTo(800 * 0.80, 24.0));
      expect(initialRect.top, greaterThan(120.0));

      // Tap input field to focus/begin typing
      await tester.tap(find.byKey(const Key('typing_trigger_field')));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 420));
      await tester.pumpAndSettle();

      final expandedRect = tester.getRect(find.byType(SwipeDismissBottomSheet));
      expect(expandedRect.height, greaterThan(initialRect.height + 100.0));
      expect(expandedRect.top, lessThanOrEqualTo(40.0));
    });
  });

  group('UserProfileModel Category Edit Helpers', () {
    test('renames default and custom categories and excludes hidden defaults', () {
      final step1 = UserProfileModel.computeRenamedCategoryLists(
        defaultCategories: AppConstants.expenseCategories,
        currentCustom: const ['Subscriptions'],
        currentHidden: const [],
        oldName: 'Food',
        newName: 'Dining Out',
      );
      expect(step1.hidden, contains('Food'));
      expect(step1.custom, containsAll(['Subscriptions', 'Dining Out']));

      final profile1 = UserProfileModel(
        id: 'u1',
        email: 'a@b.com',
        displayName: 'User',
        customExpenseCategories: step1.custom,
        hiddenExpenseCategories: step1.hidden,
      );
      final visible1 = UserProfileModel.getCategoriesForType('expense', profile1);
      expect(visible1, isNot(contains('Food')));
      expect(visible1, contains('Dining Out'));
      expect(visible1, contains('Subscriptions'));

      final step2 = UserProfileModel.computeRenamedCategoryLists(
        defaultCategories: AppConstants.expenseCategories,
        currentCustom: step1.custom,
        currentHidden: step1.hidden,
        oldName: 'Dining Out',
        newName: 'Restaurants',
      );
      expect(step2.custom, contains('Restaurants'));
      expect(step2.custom, isNot(contains('Dining Out')));

      final step3 = UserProfileModel.computeRenamedCategoryLists(
        defaultCategories: AppConstants.expenseCategories,
        currentCustom: step2.custom,
        currentHidden: step2.hidden,
        oldName: 'Restaurants',
        newName: 'Food',
      );
      expect(step3.hidden, isNot(contains('Food')));
      expect(step3.custom, isNot(contains('Restaurants')));
    });

    test('uses one single unified category list across income and expense', () {
      expect(AppConstants.incomeCategories, equals(AppConstants.allCategories));
      expect(AppConstants.expenseCategories, equals(AppConstants.allCategories));

      final profile = UserProfileModel(
        id: 'u2',
        email: 'unified@b.com',
        displayName: 'Unified',
        customCategories: const ['Side Hustle'],
        hiddenCategories: const ['Gift'],
        customIncomeCategories: const ['Dividends'],
        customExpenseCategories: const ['Groceries'],
        hiddenExpenseCategories: const ['Bills'],
      );

      final unified = UserProfileModel.getCategories(profile);
      final forIncome = UserProfileModel.getCategoriesForType('income', profile);
      final forExpense = UserProfileModel.getCategoriesForType('expense', profile);

      expect(forIncome, equals(unified));
      expect(forExpense, equals(unified));
      expect(unified, containsAll(['Salary', 'Food', 'Side Hustle', 'Dividends', 'Groceries']));
      expect(unified, isNot(contains('Gift')));
      expect(unified, isNot(contains('Bills')));
    });
  });

  group('7-Day Continuous Inactivity Session Expiry', () {
    test('expires only when >= 7 continuous days elapsed since last activity', () {
      final lastActive = DateTime(2026, 12, 1, 10, 0);

      expect(
        SessionSecurityService.isInactiveSessionExpired(
          lastActiveAt: null,
          now: lastActive,
        ),
        isFalse,
      );
      expect(
        SessionSecurityService.isInactiveSessionExpired(
          lastActiveAt: lastActive,
          now: lastActive.add(const Duration(days: 6, hours: 23, minutes: 59)),
        ),
        isFalse,
      );
      expect(
        SessionSecurityService.isInactiveSessionExpired(
          lastActiveAt: lastActive,
          now: lastActive.add(const Duration(days: 7)),
        ),
        isTrue,
      );
    });

    test('persists and resets per-user activity timestamp and expired notice flag', () async {
      SharedPreferences.setMockInitialValues({});
      final svc = SessionSecurityService.forTesting();
      final t1 = DateTime(2026, 12, 1, 9, 0);

      await svc.recordActivity('u_1', now: t1, scheduleReminder: false);
      expect(await svc.getLastActiveAt('u_1'), t1);

      // Using the app on Day 4 resets inactivity window
      final t2 = t1.add(const Duration(days: 4));
      await svc.recordActivity('u_1', now: t2, scheduleReminder: false);
      expect(
        SessionSecurityService.isInactiveSessionExpired(
          lastActiveAt: await svc.getLastActiveAt('u_1'),
          now: t1.add(const Duration(days: 8)),
        ),
        isFalse,
      );

      await svc.setSessionExpiredFlag(true);
      expect(await svc.getSessionExpiredFlag(), isTrue);
      await svc.setSessionExpiredFlag(false);
      expect(await svc.getSessionExpiredFlag(), isFalse);
    });
  });

  group('App Lock & 1-Minute Background Grace Period', () {
    test('allows < 1 minute away without locking and requires auth >= 1 minute', () {
      final bgAt = DateTime(2026, 12, 7, 14, 0, 0);

      expect(
        SessionSecurityService.shouldRequireAppLockAfterBackground(
          backgroundedAt: null,
          now: bgAt,
        ),
        isFalse,
      );
      expect(
        SessionSecurityService.shouldRequireAppLockAfterBackground(
          backgroundedAt: bgAt,
          now: bgAt.add(const Duration(seconds: 59)),
        ),
        isFalse,
      );
      expect(
        SessionSecurityService.shouldRequireAppLockAfterBackground(
          backgroundedAt: bgAt,
          now: bgAt.add(const Duration(seconds: 60)),
        ),
        isTrue,
      );
    });

    test('AppLockProvider locks on start, skips lock < 1 min, locks >= 1 min, and gates toggle', () async {
      DateTime fakeNow = DateTime(2026, 12, 7, 15, 0, 0);
      final fakeSvc = _FakeSessionSecurityService(storedEnabled: true);
      final lockProvider = AppLockProvider(
        securityService: fakeSvc,
        clock: () => fakeNow,
        autoInit: true,
      );

      // Wait for async _init -> unlock attempt (set nextAuthResult false first so we inspect locked start)
      fakeSvc.nextAuthResult = false;
      await Future<void>.delayed(Duration.zero);
      await Future<void>.delayed(Duration.zero);

      expect(lockProvider.isInitialized, isTrue);
      expect(lockProvider.isEnabled, isTrue);
      expect(lockProvider.isLocked, isTrue);
      expect(lockProvider.shouldBlockScreen, isTrue);

      // Authenticate succeeds on retry -> unlocked
      fakeSvc.nextAuthResult = true;
      expect(await lockProvider.unlock(), isTrue);
      expect(lockProvider.shouldBlockScreen, isFalse);

      // Background < 1 minute (45s) -> allowed seamlessly without locking
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      lockProvider.onAppPaused(now: fakeNow);
      fakeNow = fakeNow.add(const Duration(seconds: 45));
      await lockProvider.onAppResumed(now: fakeNow);
      expect(lockProvider.isLocked, isFalse);
      expect(fakeSvc.authCallCount, 2); // No extra auth prompt!

      // Background >= 1 minute (65s) -> locks & re-prompts auth
      fakeNow = fakeNow.add(const Duration(seconds: 2));
      lockProvider.onAppPaused(now: fakeNow);
      fakeNow = fakeNow.add(const Duration(seconds: 65));
      fakeSvc.nextAuthResult = false;
      await lockProvider.onAppResumed(now: fakeNow);
      expect(lockProvider.isLocked, isTrue);
      expect(fakeSvc.authCallCount, 3);

      // Disabling requires device verification; cancelled verification keeps App Lock ON
      fakeSvc.nextAuthResult = false;
      final failedDisable = await lockProvider.setEnabled(false);
      expect(failedDisable.enabled, isTrue);

      // Succeeding verification disables App Lock cleanly
      fakeSvc.nextAuthResult = true;
      final okDisable = await lockProvider.setEnabled(false);
      expect(okDisable.enabled, isFalse);
      expect(lockProvider.shouldBlockScreen, isFalse);
    });

    testWidgets('AppLockScreen displays unlock prompt and error notice cleanly',
        (WidgetTester tester) async {
      final fakeSvc = _FakeSessionSecurityService(storedEnabled: true)
        ..nextAuthResult = false;
      final provider = AppLockProvider(securityService: fakeSvc, autoInit: true);
      await tester.pump();
      await tester.pump();

      await tester.pumpWidget(
        ChangeNotifierProvider<AppLockProvider>.value(
          value: provider,
          child: const MaterialApp(
            home: AppLockScreen(),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('IN & OUT Locked'), findsOneWidget);
      expect(find.text('Unlock App'), findsOneWidget);
      expect(find.textContaining('cancelled'), findsOneWidget);
    });
  });

  group('SwipeableBottomNavBar and Center Screen Swiping', () {
    Widget buildHarness({
      required PageController outerController,
      required PageController monthController,
      required ValueNotifier<int> tabNotifier,
      required ValueNotifier<bool> lockNotifier,
    }) {
      const navItems = [
        NavTabItem(icon: Icons.dashboard_rounded, label: 'Dashboard'),
        NavTabItem(icon: Icons.history_rounded, label: 'Transactions'),
        NavTabItem(icon: Icons.account_balance_wallet_rounded, label: 'Accounts'),
      ];

      void handleTab(int index) {
        final target = index.clamp(0, 2);
        tabNotifier.value = target;
        if (outerController.hasClients) {
          outerController
              .animateToPage(
                target,
                duration: const Duration(milliseconds: 280),
                curve: Curves.easeOutCubic,
              )
              .whenComplete(() {
                lockNotifier.value = target == 1;
              });
        } else {
          lockNotifier.value = target == 1;
        }
      }

      return MaterialApp(
        home: Scaffold(
          body: SwipeableTabPageView(
            pageController: outerController,
            tabIndexNotifier: tabNotifier,
            lockCenterSwipeNotifier: lockNotifier,
            keepAlive: false,
            screens: [
              const Center(key: ValueKey('center_dashboard'), child: Text('Page Dashboard')),
              Center(
                key: const ValueKey('center_transactions'),
                child: SizedBox(
                  height: 300,
                  child: PageView.builder(
                    key: const ValueKey('inner_month_page_view'),
                    controller: monthController,
                    itemCount: 12,
                    itemBuilder: (_, idx) => Center(child: Text('Month $idx')),
                  ),
                ),
              ),
              const Center(key: ValueKey('center_accounts'), child: Text('Page Accounts')),
            ],
          ),
          bottomNavigationBar: SwipeableBottomNavBar(
            pageController: outerController,
            tabIndexNotifier: tabNotifier,
            items: navItems,
            isDark: false,
            onTabTapped: handleTab,
            onHorizontalDragSettled: (settled) {
              lockNotifier.value = settled == 1;
            },
          ),
        ),
      );
    }

    testWidgets(
      'bottom nav swipes right-to-left & left-to-right slide screen and highlight pill, while Transactions center swipe only changes months',
      (WidgetTester tester) async {
        final outerController = PageController(initialPage: 0);
        final monthController = PageController(initialPage: 5);
        final tabNotifier = ValueNotifier<int>(0);
        final lockNotifier = ValueNotifier<bool>(false);
        addTearDown(() {
          outerController.dispose();
          monthController.dispose();
          tabNotifier.dispose();
          lockNotifier.dispose();
        });

        await tester.pumpWidget(
          buildHarness(
            outerController: outerController,
            monthController: monthController,
            tabNotifier: tabNotifier,
            lockNotifier: lockNotifier,
          ),
        );
        await tester.pumpAndSettle();

        expect(tabNotifier.value, 0);
        expect(find.text('Page Dashboard'), findsOneWidget);
        final navDetectorRect =
            tester.getRect(find.byKey(const ValueKey('bottom_nav_swipe_detector')));
        final pillRectTab0 =
            tester.getRect(find.byKey(const ValueKey('bottom_nav_active_pill')));
        expect(pillRectTab0.top, greaterThan(navDetectorRect.top + 4.0));
        expect(navDetectorRect.bottom - pillRectTab0.bottom, greaterThan(10.0));
        final pillTab0Left = pillRectTab0.left;

        // 1. Center swipe right-to-left on Dashboard -> moves to Transactions (tab 1)
        await tester.fling(
          find.byKey(const ValueKey('main_tab_page_view')),
          const Offset(-250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 1);
        expect(lockNotifier.value, isTrue);
        expect(find.text('Month 5'), findsOneWidget);
        final pillTab1Left = tester
            .getTopLeft(find.byKey(const ValueKey('bottom_nav_active_pill')))
            .dx;
        expect(pillTab1Left, greaterThan(pillTab0Left));

        // 2. Center swipe on Transactions ONLY changes month (stays on tab 1!)
        await tester.fling(
          find.byKey(const ValueKey('inner_month_page_view')),
          const Offset(-250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 1);
        expect(find.text('Month 6'), findsOneWidget);

        await tester.fling(
          find.byKey(const ValueKey('inner_month_page_view')),
          const Offset(250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 1);
        expect(find.text('Month 5'), findsOneWidget);

        // 3. Bottom nav swipe right-to-left from Transactions -> Accounts (tab 2)
        await tester.fling(
          find.byKey(const ValueKey('bottom_nav_swipe_detector')),
          const Offset(-160, 0),
          800,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 2);
        expect(lockNotifier.value, isFalse);
        expect(find.text('Page Accounts'), findsOneWidget);
        final pillTab2Left = tester
            .getTopLeft(find.byKey(const ValueKey('bottom_nav_active_pill')))
            .dx;
        expect(pillTab2Left, greaterThan(pillTab1Left));

        // 4. Center swipe left-to-right on Accounts -> moves back to Transactions (tab 1)
        await tester.fling(
          find.byKey(const ValueKey('main_tab_page_view')),
          const Offset(250, 0),
          900,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 1);
        expect(lockNotifier.value, isTrue);

        // 5. Bottom nav swipe left-to-right from Transactions -> Dashboard (tab 0)
        await tester.fling(
          find.byKey(const ValueKey('bottom_nav_swipe_detector')),
          const Offset(160, 0),
          800,
        );
        await tester.pumpAndSettle();
        expect(tabNotifier.value, 0);
        expect(lockNotifier.value, isFalse);
        expect(find.text('Page Dashboard'), findsOneWidget);
        final pillReturnedLeft = tester
            .getTopLeft(find.byKey(const ValueKey('bottom_nav_active_pill')))
            .dx;
        expect(pillReturnedLeft, closeTo(pillTab0Left, 0.5));
      },
    );
  });

  group('Humanized Theme, Typography Scale & Accessible Color Tokens', () {
    test('ThemeProvider persists manual Text Size options across SharedPreferences', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = ThemeProvider();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(provider.textScaleOption, AppTextScaleOption.standard);
      expect(provider.textScale, 1.0);

      await provider.setTextScaleOption(AppTextScaleOption.comfortable);
      expect(provider.textScaleOption, AppTextScaleOption.comfortable);
      expect(provider.textScale, 1.15);

      final reloaded = ThemeProvider();
      await Future<void>.delayed(const Duration(milliseconds: 20));
      expect(reloaded.textScaleOption, AppTextScaleOption.comfortable);
      expect(reloaded.textScale, 1.15);
    });

    test('separates semantic hues cleanly and avoids harsh pure black nav bars', () {
      expect(AppColors.transfer(false), isNot(equals(AppColors.accent(false))));
      expect(AppColors.transfer(true), isNot(equals(AppColors.accent(true))));
      expect(AppColors.income(false), isNot(equals(AppColors.expense(false))));
      expect(AppColors.navBar(true), isNot(equals(Colors.black)));
      expect(AppColors.darkScaffoldBg, isNot(equals(Colors.black)));
      expect(AppColors.accent(false), equals(const Color(0xFF2563EB)));
      expect(AppColors.balanceGradient(false).colors,
          equals(const [Color(0xFF1D4ED8), Color(0xFF2563EB)]));
    });

    testWidgets(
      'TransactionsScreen smoothly returns from past/future month to present month on bottom nav trigger',
      (WidgetTester tester) async {
        final fakeAuth = _FakeAuthProvider();
        final budget = _FakeBudgetProvider(DateTime(2025, 2, 1));
        final trigger = ValueNotifier<int>(0);
        addTearDown(() {
          budget.dispose();
          trigger.dispose();
        });

        await tester.pumpWidget(
          MultiProvider(
            providers: [
              ChangeNotifierProvider<AuthProvider>.value(value: fakeAuth),
              ChangeNotifierProvider<BudgetProvider>.value(value: budget),
            ],
            child: MaterialApp(
              home: TransactionsScreen(presentMonthTrigger: trigger),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(budget.selectedMonth.year, 2025);
        expect(budget.selectedMonth.month, 2);

        // Simulate tapping Transactions bottom-navigation tab while on a past month
        trigger.value++;
        await tester.pumpAndSettle();

        final now = DateTime.now();
        expect(budget.selectedMonth.year, now.year);
        expect(budget.selectedMonth.month, now.month);
      },
    );

    testWidgets('StatCard hero & tonal cards render cleanly at 1.30x Extra Large text scale',
        (WidgetTester tester) async {
      await tester.pumpWidget(
        MaterialApp(
          home: MediaQuery(
            data: const MediaQueryData(
              size: Size(360, 740),
              textScaler: TextScaler.linear(1.30),
            ),
            child: Scaffold(
              body: Column(
                children: [
                  StatCard(
                    title: 'Total Balance',
                    amountText: '₹1,45,800.00',
                    subtitle: 'Across 3 accounts',
                    icon: Icons.account_balance_wallet_rounded,
                    gradient: AppColors.balanceCardGradient,
                    isHero: true,
                  ),
                  const SizedBox(height: 12),
                  Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Income (Dec)',
                          amountText: '+₹65,000',
                          subtitle: 'From 4 txns',
                          icon: Icons.trending_up_rounded,
                          gradient: AppColors.incomeCardGradient,
                          useTonalSurface: true,
                          accentColor: AppColors.income(false),
                          iconTintColor: AppColors.incomeTint(false),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Expense (Dec)',
                          amountText: '-₹24,200',
                          subtitle: 'From 12 txns',
                          icon: Icons.trending_down_rounded,
                          gradient: AppColors.expenseCardGradient,
                          useTonalSurface: true,
                          accentColor: AppColors.expense(false),
                          iconTintColor: AppColors.expenseTint(false),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      expect(find.text('₹1,45,800.00'), findsOneWidget);
      expect(find.text('+₹65,000'), findsOneWidget);
      expect(find.text('-₹24,200'), findsOneWidget);
      expect(tester.takeException(), isNull);
    });
  });

  group('TransferSheet Split Mode', () {
    testWidgets('switches to split mode, adds sources, totals amount, and submits splits',
        (WidgetTester tester) async {
      List<SplitTransferEntry>? submittedSplits;
      String? submittedToId;

      final accounts = [
        AccountModel(
          id: 'a1',
          name: 'Cash',
          type: 'cash',
          balance: 5000,
          currency: 'INR',
          createdAt: DateTime(2026, 1, 1),
        ),
        AccountModel(
          id: 'a2',
          name: 'Bank',
          type: 'bank',
          balance: 10000,
          currency: 'INR',
          createdAt: DateTime(2026, 1, 1),
        ),
        AccountModel(
          id: 'a3',
          name: 'Savings',
          type: 'savings',
          balance: 2000,
          currency: 'INR',
          createdAt: DateTime(2026, 1, 1),
        ),
      ];

      await tester.pumpWidget(
        MaterialApp(
          home: Scaffold(
            body: SingleChildScrollView(
              padding: const EdgeInsets.all(16),
              child: TransferSheet(
                accounts: accounts,
                onSave: ({
                  required type,
                  required amount,
                  required category,
                  required fromAccountId,
                  required toAccountId,
                  required date,
                  required description,
                }) {},
                onSplitSave: ({
                  required splits,
                  required toAccountId,
                  required date,
                  required description,
                }) async {
                  submittedSplits = splits;
                  submittedToId = toAccountId;
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      await tester.tap(find.text('Split (Multiple)'));
      await tester.pumpAndSettle();

      await tester.tap(find.text('Add another account'));
      await tester.pumpAndSettle();

      expect(find.text('Source #1'), findsOneWidget);
      expect(find.text('Source #2'), findsOneWidget);

      final splitFields = find.byWidgetPredicate(
        (w) => w is TextField && (w.decoration?.labelText == 'Amount (₹)'),
      );
      expect(splitFields, findsNWidgets(2));

      await tester.enterText(splitFields.at(0), '1200');
      await tester.enterText(splitFields.at(1), '800');
      await tester.pumpAndSettle();

      expect(find.text('Total Split Transfer'), findsOneWidget);

      await tester.ensureVisible(find.text('Execute Split Transfer'));
      await tester.tap(find.text('Execute Split Transfer'));
      await tester.pumpAndSettle();

      expect(submittedToId, 'a2');
      expect(submittedSplits, isNotNull);
      expect(submittedSplits!.length, 2);
      expect(submittedSplits![0].fromAccountId, 'a1');
      expect(submittedSplits![0].amount, 1200);
      expect(submittedSplits![1].fromAccountId, 'a3');
      expect(submittedSplits![1].amount, 800);
    });
  });

  group('ThemeProvider Initial Account Defaults', () {
    test('defaults fresh install to System theme and Default 1.0x scale', () async {
      SharedPreferences.setMockInitialValues({});
      final provider = ThemeProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(provider.themeMode, ThemeMode.system);
      expect(provider.textScaleOption, AppTextScaleOption.standard);
      expect(provider.textScale, 1.0);
    });

    test('consumes pending new account defaults back to System and Default only once',
        () async {
      SharedPreferences.setMockInitialValues({
        'app_theme_mode': 'dark',
        'app_text_scale': 'extraLarge',
      });
      final provider = ThemeProvider();
      await Future<void>.delayed(const Duration(milliseconds: 50));

      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.textScaleOption, AppTextScaleOption.extraLarge);

      await ThemeProvider.markPendingNewAccountDefaults();
      final applied = await provider.consumePendingNewAccountDefaults();

      expect(applied, isTrue);
      expect(provider.themeMode, ThemeMode.system);
      expect(provider.textScaleOption, AppTextScaleOption.standard);

      // Subsequent logins preserve manual overrides once consumed
      await provider.setThemeMode(ThemeMode.dark);
      await provider.setTextScaleOption(AppTextScaleOption.comfortable);
      final secondRun = await provider.consumePendingNewAccountDefaults();

      expect(secondRun, isFalse);
      expect(provider.themeMode, ThemeMode.dark);
      expect(provider.textScaleOption, AppTextScaleOption.comfortable);
    });
  });

  addTopNavAndAdminRoleTests();
}

class _FakeSessionSecurityService extends SessionSecurityService {
  bool storedEnabled;
  bool nextAuthResult = true;
  int authCallCount = 0;

  _FakeSessionSecurityService({
    required this.storedEnabled,
  }) : super.forTesting();

  @override
  Future<bool> isAppLockEnabled() async => storedEnabled;

  @override
  Future<void> setAppLockEnabled(bool enabled) async {
    storedEnabled = enabled;
  }

  @override
  Future<bool> canAuthenticateWithDevice() async => true;

  @override
  Future<({bool authenticated, String? error})> authenticateWithDevice({
    required String reason,
  }) async {
    authCallCount++;
    return nextAuthResult
        ? (authenticated: true, error: null)
        : (authenticated: false, error: 'Authentication cancelled.');
  }
}

class _FakeAuthProvider extends ChangeNotifier implements AuthProvider {
  @override
  String get currencySymbol => '₹';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

class _FakeBudgetProvider extends ChangeNotifier implements BudgetProvider {
  DateTime _selectedMonth;
  bool _customRangeActive = false;

  _FakeBudgetProvider(this._selectedMonth);

  @override
  List<AccountModel> get accounts => const [];

  @override
  List<TransactionModel> get transactions => const [];

  @override
  bool get isCustomRangeActive => _customRangeActive;

  @override
  bool get hasActiveFilters => false;

  @override
  String get filterType => 'all';

  @override
  String get filterAccountId => '';

  @override
  DateTime? get dateRangeStart => null;

  @override
  DateTime? get dateRangeEnd => null;

  @override
  String get searchQuery => '';

  @override
  DateTime get selectedMonth => _selectedMonth;

  @override
  void setSelectedMonth(DateTime month) {
    _selectedMonth = DateTime(month.year, month.month, 1);
    notifyListeners();
  }

  @override
  void clearCustomDateRange() {
    _customRangeActive = false;
    notifyListeners();
  }

  @override
  List<TransactionModel> getTransactionsForMonth(DateTime month) => const [];

  @override
  String getAccountName(String? accountId) => '';

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}

void addTopNavAndAdminRoleTests() {
  group('Top AppBar Layout & Admin Access Visibility', () {
    testWidgets(
      'common user sees no profile button, no admin button, and only notification on the right',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                title: MainTopNavTitle(
                  isDark: false,
                  isCompactScreen: false,
                  isAdmin: false,
                  unreadNotifs: 1,
                  onBrandTap: () {},
                  onAdminTap: () {},
                  onNotificationsTap: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        expect(find.byKey(const ValueKey('top_admin_panel_button')), findsNothing);
        expect(find.byIcon(Icons.shield_outlined), findsNothing);
        expect(find.byIcon(Icons.person_rounded), findsNothing);
        expect(find.byKey(const ValueKey('top_notification_button')), findsOneWidget);
      },
    );

    testWidgets(
      'admin user sees admin panel button on the left and notification only on the rightmost corner',
      (WidgetTester tester) async {
        await tester.pumpWidget(
          MaterialApp(
            home: Scaffold(
              appBar: AppBar(
                title: MainTopNavTitle(
                  isDark: false,
                  isCompactScreen: false,
                  isAdmin: true,
                  unreadNotifs: 0,
                  onBrandTap: () {},
                  onAdminTap: () {},
                  onNotificationsTap: () {},
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();

        final adminFinder = find.byKey(const ValueKey('top_admin_panel_button'));
        final notifFinder = find.byKey(const ValueKey('top_notification_button'));

        expect(adminFinder, findsOneWidget);
        expect(notifFinder, findsOneWidget);
        expect(find.byIcon(Icons.person_rounded), findsNothing);

        final adminRect = tester.getRect(adminFinder);
        final notifRect = tester.getRect(notifFinder);
        final brandRect = tester.getRect(find.text('IN & OUT'));

        // Admin sits on the left cluster next to Brand, well to the left of Notification
        expect(adminRect.left, greaterThanOrEqualTo(brandRect.right));
        expect(adminRect.right, lessThan(notifRect.left));
        // Notification is pinned near the rightmost edge of the 800px viewport
        expect(notifRect.right, greaterThan(750));
      },
    );

    test('AuthProvider.isVerifiedAdminEmail strictly gates verified admin emails only', () {
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'user@example.com',
          emailVerified: true,
          authorizedAdmins: ['admin@example.com'],
        ),
        isFalse,
      );
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'egdmadhankumar@gmail.com',
          emailVerified: false,
          authorizedAdmins: ['egdmadhankumar@gmail.com'],
        ),
        isFalse,
      );
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'admin@example.com',
          emailVerified: true,
          authorizedAdmins: ['admin@example.com'],
        ),
        isTrue,
      );
      expect(
        AuthProvider.isVerifiedAdminEmail(
          email: 'egdmadhankumar@gmail.com',
          emailVerified: true,
          authorizedAdmins: const [],
        ),
        isTrue,
      );
    });
  });
}
