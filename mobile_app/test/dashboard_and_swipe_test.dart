import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mobile_app/models/account_model.dart';
import 'package:mobile_app/models/transaction_model.dart';
import 'package:mobile_app/providers/budget_provider.dart';
import 'package:mobile_app/widgets/account_detail_sheet.dart';
import 'package:mobile_app/widgets/month_swipe_container.dart';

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
}
