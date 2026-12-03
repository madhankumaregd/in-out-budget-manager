import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../providers/budget_provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import 'month_navigator_bar.dart';
import 'month_swipe_container.dart';
import 'swipe_dismiss_bottom_sheet.dart';

class DashboardDetailSheet extends StatefulWidget {
  final String mode; // 'income' | 'expense' | 'accounts'
  final List<AccountModel> accounts;
  final List<TransactionModel> transactions;
  final String currencySymbol;
  final DateTime? initialMonth;

  const DashboardDetailSheet({
    super.key,
    required this.mode,
    required this.accounts,
    required this.transactions,
    this.currencySymbol = '₹',
    this.initialMonth,
  });

  static void show({
    required BuildContext context,
    required String mode,
    required List<AccountModel> accounts,
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
    DateTime? initialMonth,
  }) {
    String title = 'Details';
    String subtitle = '';
    Color themeColor = AppColors.primaryIndigo;

    if (mode == 'income') {
      title = 'Income History';
      subtitle = 'Earnings and incoming deposits · Swipe for months';
      themeColor = AppColors.incomeGreen;
    } else if (mode == 'expense') {
      title = 'Expense History';
      subtitle = 'Purchases and outgoing expenses · Swipe for months';
      themeColor = AppColors.expenseRed;
    } else {
      title = 'All Accounts';
      subtitle = '${accounts.length} active balances';
      themeColor = AppColors.primaryIndigo;
    }

    SwipeDismissBottomSheet.show(
      context: context,
      title: title,
      subtitle: subtitle,
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          color: themeColor.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Icon(
          mode == 'income'
              ? Icons.arrow_outward_rounded
              : mode == 'expense'
                  ? Icons.arrow_downward_rounded
                  : Icons.account_balance_wallet_rounded,
          color: themeColor,
          size: 24,
        ),
      ),
      child: DashboardDetailSheet(
        mode: mode,
        accounts: accounts,
        transactions: transactions,
        currencySymbol: currencySymbol,
        initialMonth: initialMonth,
      ),
    );
  }

  @override
  State<DashboardDetailSheet> createState() => _DashboardDetailSheetState();
}

class _DashboardDetailSheetState extends State<DashboardDetailSheet> {
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final seed = widget.initialMonth ?? DateTime.now();
    _selectedMonth = DateTime(seed.year, seed.month);
  }

  void _goToPrevMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    });
  }

  void _goToCurrentMonth() {
    final now = DateTime.now();
    setState(() {
      _selectedMonth = DateTime(now.year, now.month);
    });
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF0F172A) : Colors.white;
    final itemBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final itemBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textTitle = isDark ? Colors.white : AppColors.textPrimary;
    final textSubtitle = isDark ? const Color(0xFF94A3B8) : AppColors.textMuted;
    final accountIconBg = isDark
        ? const Color(0xFF312E81).withValues(alpha: 0.6)
        : const Color(0xFFEEF2FF);

    if (widget.mode == 'accounts') {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: widget.accounts.map((acc) {
          return Container(
            margin: const EdgeInsets.only(bottom: 10),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: itemBg,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: itemBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    Container(
                      width: 40,
                      height: 40,
                      decoration: BoxDecoration(
                        color: accountIconBg,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: const Icon(Icons.account_balance_rounded,
                          color: AppColors.primaryIndigo, size: 20),
                    ),
                    const SizedBox(width: 12),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          acc.name,
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textTitle,
                          ),
                        ),
                        Text(
                          acc.type.toUpperCase(),
                          style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: textSubtitle,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
                Text(
                  CurrencyFormatter.format(acc.balance, symbol: widget.currencySymbol),
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AppColors.primaryIndigo,
                  ),
                ),
              ],
            ),
          );
        }).toList(),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        MonthNavigatorBar(
          selectedMonth: _selectedMonth,
          onPrevMonth: _goToPrevMonth,
          onNextMonth: _goToNextMonth,
          onJumpToCurrentMonth: _goToCurrentMonth,
        ),
        const SizedBox(height: 14),
        MonthSwipeContainer(
          selectedMonth: _selectedMonth,
          backgroundColor: sheetBg,
          onMonthChanged: (m) => setState(() => _selectedMonth = m),
          builder: (ctx, month) => _buildMonthBody(
            month: month,
            isDark: isDark,
            itemBg: itemBg,
            itemBorder: itemBorder,
            textTitle: textTitle,
            textSubtitle: textSubtitle,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthBody({
    required DateTime month,
    required bool isDark,
    required Color itemBg,
    required Color itemBorder,
    required Color textTitle,
    required Color textSubtitle,
  }) {
    final monthLabel = DateFormat('MMMM yyyy').format(month);
    final filtered = widget.transactions.where((t) {
      final inMonth = t.date.year == month.year && t.date.month == month.month;
      if (!inMonth) return false;
      if (widget.mode == 'income') {
        return t.type == 'income' && !BudgetProvider.isInitialBalanceTx(t);
      }
      return t.type == widget.mode;
    }).toList()
      ..sort((a, b) => b.date.compareTo(a.date));

    if (filtered.isEmpty) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 48),
        alignment: Alignment.center,
        child: Text(
          'No ${widget.mode == 'income' ? 'income' : 'expense'} transactions found in $monthLabel.',
          textAlign: TextAlign.center,
          style: TextStyle(fontSize: 14, color: textSubtitle),
        ),
      );
    }

    final isIncome = widget.mode == 'income';
    final total = filtered.fold(0.0, (sum, t) => sum + t.amount);
    final bannerBg = isDark
        ? (isIncome
            ? AppColors.incomeGreen.withValues(alpha: 0.15)
            : AppColors.expenseRed.withValues(alpha: 0.15))
        : (isIncome ? AppColors.incomeBg : AppColors.expenseBg);
    final bannerBorder = isDark
        ? (isIncome
            ? AppColors.incomeGreen.withValues(alpha: 0.3)
            : AppColors.expenseRed.withValues(alpha: 0.3))
        : Colors.transparent;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // Total summary banner
        Container(
          padding: const EdgeInsets.all(16),
          margin: const EdgeInsets.only(bottom: 16),
          decoration: BoxDecoration(
            color: bannerBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: bannerBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total ${isIncome ? 'Income' : 'Spent'} (${filtered.length} txns)',
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.bold,
                  color: isIncome ? AppColors.incomeGreen : AppColors.expenseRed,
                ),
              ),
              Text(
                '${isIncome ? '+' : '−'}${CurrencyFormatter.format(total, symbol: widget.currencySymbol)}',
                style: TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: isIncome ? AppColors.incomeGreen : AppColors.expenseRed,
                ),
              ),
            ],
          ),
        ),

        ...filtered.map((t) {
          return Container(
            margin: const EdgeInsets.only(bottom: 8),
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: itemBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: itemBorder),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        t.description.isNotEmpty ? t.description : t.category,
                        style: TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.bold,
                          color: textTitle,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${t.category} · ${DateFormatter.formatDate(t.date)}',
                        style: TextStyle(
                          fontSize: 11,
                          color: textSubtitle,
                        ),
                      ),
                    ],
                  ),
                ),
                Text(
                  '${isIncome ? '+' : '−'}${CurrencyFormatter.format(t.amount, symbol: widget.currencySymbol)}',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: isIncome ? AppColors.incomeGreen : AppColors.expenseRed,
                  ),
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}
