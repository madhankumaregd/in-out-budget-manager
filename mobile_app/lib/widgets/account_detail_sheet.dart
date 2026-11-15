import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';
import '../models/account_model.dart';
import '../models/transaction_model.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import 'swipe_dismiss_bottom_sheet.dart';
import 'stat_card.dart';
import 'transaction_detail_sheet.dart';
import 'edit_transaction_sheet.dart';
import '../providers/budget_provider.dart';

class AccountDetailSheet extends StatefulWidget {
  final AccountModel account;
  final List<TransactionModel> transactions;
  final String currencySymbol;
  final VoidCallback onEdit;
  final VoidCallback onDelete;

  const AccountDetailSheet({
    super.key,
    required this.account,
    required this.transactions,
    this.currencySymbol = '₹',
    required this.onEdit,
    required this.onDelete,
  });

  static void show({
    required BuildContext context,
    required AccountModel account,
    required List<TransactionModel> transactions,
    String currencySymbol = '₹',
    required VoidCallback onEdit,
    required VoidCallback onDelete,
  }) {
    SwipeDismissBottomSheet.show(
      context: context,
      title: account.name,
      subtitle: '${account.type.replaceAll('_', ' ').toUpperCase()} ACCOUNT',
      leading: Builder(
        builder: (ctx) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.primaryIndigo.withValues(alpha: 0.2)
                  : const Color(0xFFEEF2FF),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(Icons.account_balance_wallet_rounded,
                color: AppColors.primaryIndigo, size: 24),
          );
        },
      ),
      child: AccountDetailSheet(
        account: account,
        transactions: transactions,
        currencySymbol: currencySymbol,
        onEdit: onEdit,
        onDelete: onDelete,
      ),
    );
  }

  @override
  State<AccountDetailSheet> createState() => _AccountDetailSheetState();
}

class _AccountDetailSheetState extends State<AccountDetailSheet> {
  late DateTime _selectedMonth;
  int _slideDirection = 1; // 1 = forward (left-swipe), -1 = backward (right-swipe)

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
  }

  void _goToPrevMonth() {
    setState(() {
      _slideDirection = -1;
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month - 1);
    });
  }

  void _goToNextMonth() {
    setState(() {
      _slideDirection = 1;
      _selectedMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1);
    });
  }

  void _goToCurrentMonth() {
    final now = DateTime.now();
    final current = DateTime(now.year, now.month);
    setState(() {
      _slideDirection = current.isAfter(_selectedMonth) ? 1 : -1;
      _selectedMonth = current;
    });
  }

  // ─── Calculate Month-Specific Balance Trend Spots ───
  List<FlSpot> _buildMonthChartSpots(
    DateTime month,
    List<TransactionModel> accountTxs,
    double currentBalance,
  ) {
    final endOfMonth = DateTime(month.year, month.month + 1, 1).subtract(const Duration(milliseconds: 1));

    // Sort descending to step backward from current balance to the end of selected month
    final sortedDesc = List<TransactionModel>.from(accountTxs)
      ..sort((a, b) => b.date.compareTo(a.date));

    double running = currentBalance;
    for (var t in sortedDesc) {
      if (t.date.isAfter(endOfMonth)) {
        if (t.type == 'income' || t.toAccountId == widget.account.id) {
          running -= t.amount;
        } else if (t.type == 'expense' || t.fromAccountId == widget.account.id) {
          running += t.amount;
        }
      }
    }
    final double balanceAtEndOfMonth = running;

    // Transactions within selected month (ascending chronological)
    final monthTxs = accountTxs
        .where((t) => t.date.year == month.year && t.date.month == month.month)
        .toList()
      ..sort((a, b) => a.date.compareTo(b.date));

    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    if (monthTxs.isEmpty) {
      return [
        FlSpot(1, balanceAtEndOfMonth),
        FlSpot(daysInMonth.toDouble(), balanceAtEndOfMonth),
      ];
    }

    // Step backwards through monthTxs to get balance at Day 1
    double monthRunning = balanceAtEndOfMonth;
    for (var t in monthTxs.reversed) {
      if (t.type == 'income' || t.toAccountId == widget.account.id) {
        monthRunning -= t.amount;
      } else if (t.type == 'expense' || t.fromAccountId == widget.account.id) {
        monthRunning += t.amount;
      }
    }
    final double balanceAtStartOfMonth = monthRunning;

    final List<FlSpot> spots = [];
    spots.add(FlSpot(1, balanceAtStartOfMonth));

    double cur = balanceAtStartOfMonth;
    for (var t in monthTxs) {
      if (t.type == 'income' || t.toAccountId == widget.account.id) {
        cur += t.amount;
      } else if (t.type == 'expense' || t.fromAccountId == widget.account.id) {
        cur -= t.amount;
      }
      spots.add(FlSpot(t.date.day.toDouble(), cur));
    }

    final now = DateTime.now();
    final lastDay = (month.year == now.year && month.month == now.month)
        ? now.day.toDouble().clamp(1.0, daysInMonth.toDouble())
        : daysInMonth.toDouble();
    if (spots.last.x < lastDay) {
      spots.add(FlSpot(lastDay, cur));
    }

    return spots;
  }

  @override
  Widget build(BuildContext context) {
    final accountTxs = widget.transactions.where(
      (t) => t.fromAccountId == widget.account.id || t.toAccountId == widget.account.id,
    ).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final cardBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textMuted = isDark ? Colors.grey.shade400 : AppColors.textMuted;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Account Value & Quick Actions ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: InkWell(
                  onTap: widget.onEdit,
                  borderRadius: BorderRadius.circular(8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'CURRENT BALANCE',
                            style: TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 0.5,
                              color: textMuted,
                            ),
                          ),
                          const SizedBox(width: 4),
                          const Icon(Icons.edit_outlined, size: 12, color: AppColors.primaryIndigo),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyFormatter.format(widget.account.balance, symbol: widget.currencySymbol),
                        style: const TextStyle(
                          fontSize: 24,
                          fontWeight: FontWeight.w800,
                          color: AppColors.primaryIndigo,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              Row(
                children: [
                  OutlinedButton.icon(
                    onPressed: widget.onEdit,
                    icon: const Icon(Icons.edit_outlined, size: 15),
                    label: const Text('Edit Value'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.primaryIndigo,
                      side: BorderSide(color: isDark ? const Color(0xFF475569) : const Color(0xFFCBD5E1)),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop(); // Dismiss account detail bottom sheet immediately
                      widget.onDelete();
                    },
                    icon: const Icon(Icons.delete_outline_rounded, size: 15),
                    label: const Text('Delete'),
                    style: OutlinedButton.styleFrom(
                      foregroundColor: AppColors.expenseRed,
                      side: BorderSide(
                        color: isDark
                            ? AppColors.expenseRed.withValues(alpha: 0.38)
                            : const Color(0xFFFECACA),
                      ),
                      backgroundColor: isDark
                          ? AppColors.expenseRed.withValues(alpha: 0.14)
                          : const Color(0xFFFEF2F2),
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        // ── Month Navigator Header (Arrows, Month Name, Jump to Current Month) ──
        _buildMonthNavigator(context, isDark, cardBg, cardBorder, textColor),

        const SizedBox(height: 12),

        // ── Month Details Area (Supports Swipe Left/Right to Navigate Past & Future) ──
        GestureDetector(
          behavior: HitTestBehavior.translucent,
          onHorizontalDragEnd: (details) {
            if (details.primaryVelocity == null) return;
            if (details.primaryVelocity! < -150) {
              // Drag left -> Go to Next/Future Month
              _goToNextMonth();
            } else if (details.primaryVelocity! > 150) {
              // Drag right -> Go to Previous/Past Month
              _goToPrevMonth();
            }
          },
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 280),
            transitionBuilder: (child, animation) {
              final offsetTween = Tween<Offset>(
                begin: Offset(_slideDirection * 0.25, 0.0),
                end: Offset.zero,
              );
              return FadeTransition(
                opacity: animation,
                child: SlideTransition(
                  position: offsetTween.animate(
                    CurvedAnimation(parent: animation, curve: Curves.easeOutCubic),
                  ),
                  child: child,
                ),
              );
            },
            child: KeyedSubtree(
              key: ValueKey('account_month_${_selectedMonth.year}_${_selectedMonth.month}'),
              child: _buildMonthContent(
                context: context,
                accountTxs: accountTxs,
                isDark: isDark,
                cardBg: cardBg,
                cardBorder: cardBorder,
                textColor: textColor,
                textMuted: textMuted,
              ),
            ),
          ),
        ),
      ],
    );
  }

  // ── Month Navigator Header Bar ──
  Widget _buildMonthNavigator(
    BuildContext context,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textColor,
  ) {
    final now = DateTime.now();
    final isCurrentMonth = _selectedMonth.year == now.year && _selectedMonth.month == now.month;
    final monthName = DateFormat('MMMM yyyy').format(_selectedMonth);

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 8),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: cardBorder),
      ),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          IconButton(
            icon: Icon(Icons.chevron_left_rounded, size: 26, color: textColor),
            tooltip: 'Previous month (or swipe right)',
            onPressed: _goToPrevMonth,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
          ),
          InkWell(
            onTap: _goToCurrentMonth,
            borderRadius: BorderRadius.circular(8),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Text(
                    monthName,
                    style: TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.bold,
                      color: textColor,
                    ),
                  ),
                  if (!isCurrentMonth)
                    Container(
                      margin: const EdgeInsets.only(top: 2),
                      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.primaryViolet.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(6),
                      ),
                      child: const Text(
                        'Jump to Current Month',
                        style: TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.bold,
                          color: AppColors.primaryViolet,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ),
          IconButton(
            icon: Icon(Icons.chevron_right_rounded, size: 26, color: textColor),
            tooltip: 'Next month (or swipe left)',
            onPressed: _goToNextMonth,
            padding: const EdgeInsets.all(4),
            constraints: const BoxConstraints(),
          ),
        ],
      ),
    );
  }

  // ── Month Content (Income, Expense, Balance Trend, Recent Activity) ──
  Widget _buildMonthContent({
    required BuildContext context,
    required List<TransactionModel> accountTxs,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color textMuted,
  }) {
    // 1. Transactions in the selected month
    final monthTxs = accountTxs.where(
      (t) => t.date.year == _selectedMonth.year && t.date.month == _selectedMonth.month,
    ).toList();

    // 2. Specific Income and Expense for this account in this month
    final monthIncomeTxs = monthTxs.where(
      (t) => t.isIncome && !BudgetProvider.isInitialBalanceTx(t),
    ).toList();
    final monthExpenseTxs = monthTxs.where(
      (t) => t.isExpense,
    ).toList();

    final double monthIncome = monthIncomeTxs.fold(0.0, (sum, t) => sum + t.amount);
    final double monthExpense = monthExpenseTxs.fold(0.0, (sum, t) => sum + t.amount);

    // 3. Balance trend line chart spots for this month
    final spots = _buildMonthChartSpots(_selectedMonth, accountTxs, widget.account.balance);
    double minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    double maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    if (minY == maxY) {
      minY = minY > 0 ? minY * 0.8 : -100;
      maxY = maxY > 0 ? maxY * 1.2 : 100;
    }
    final daysInMonth = DateTime(_selectedMonth.year, _selectedMonth.month + 1, 0).day;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Specific Income & Expense Cards for This Month ──
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Income',
                amountText: '+${CurrencyFormatter.format(monthIncome, symbol: widget.currencySymbol)}',
                subtitle: 'From ${monthIncomeTxs.length} txns',
                icon: Icons.trending_up_rounded,
                gradient: AppColors.incomeCardGradient,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Expense',
                amountText: '-${CurrencyFormatter.format(monthExpense, symbol: widget.currencySymbol)}',
                subtitle: 'From ${monthExpenseTxs.length} txns',
                icon: Icons.trending_down_rounded,
                gradient: AppColors.expenseCardGradient,
              ),
            ),
          ],
        ),

        const SizedBox(height: 20),

        // ── Balance Trend Graph Header ──
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.trending_up_rounded, color: AppColors.primaryPurple, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Balance Trend (${DateFormat('MMM yyyy').format(_selectedMonth)})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
            Text(
              'Swipe to switch month',
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ── Line Chart for Selected Month ──
        Container(
          height: 180,
          padding: const EdgeInsets.only(right: 16, top: 16, bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: LineChart(
            LineChartData(
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: 7,
                    getTitlesWidget: (val, meta) {
                      final day = val.toInt();
                      if (day < 1 || day > daysInMonth) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          'Day $day',
                          style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                        ),
                      );
                    },
                  ),
                ),
                leftTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 48,
                    getTitlesWidget: (val, meta) {
                      return Text(
                        CurrencyFormatter.formatCompact(val, symbol: widget.currencySymbol),
                        style: const TextStyle(fontSize: 10, color: Color(0xFF94A3B8)),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: 1,
              maxX: daysInMonth.toDouble(),
              minY: minY,
              maxY: maxY,
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  color: AppColors.primaryPurple,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: const FlDotData(show: true),
                  belowBarData: BarAreaData(
                    show: true,
                    gradient: LinearGradient(
                      colors: [
                        AppColors.primaryPurple.withValues(alpha: 0.25),
                        AppColors.primaryPurple.withValues(alpha: 0.0),
                      ],
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 20),

        // ── Recent Activity for Selected Month ──
        Row(
          mainAxisAlignment: MainAxisAlignment.spaceBetween,
          children: [
            Row(
              children: [
                const Icon(Icons.history_rounded, color: AppColors.primaryIndigo, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Recent Activity',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
            Text(
              '${monthTxs.length} records',
              style: TextStyle(fontSize: 12, color: textMuted),
            ),
          ],
        ),

        const SizedBox(height: 10),

        if (monthTxs.isEmpty)
          Container(
            padding: const EdgeInsets.symmetric(vertical: 24),
            alignment: Alignment.center,
            child: Column(
              children: [
                Icon(Icons.receipt_long_rounded, size: 36, color: textMuted.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Text(
                  'No transactions recorded in ${DateFormat('MMMM yyyy').format(_selectedMonth)}',
                  style: TextStyle(fontSize: 13, color: textMuted),
                ),
              ],
            ),
          )
        else
          ...(List<TransactionModel>.from(monthTxs)..sort((a, b) => b.date.compareTo(a.date))).map((t) {
            final isIncome = t.type == 'income' || (t.type == 'transfer' && t.toAccountId == widget.account.id);
            return Container(
              margin: const EdgeInsets.only(bottom: 8),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: cardBorder),
              ),
              child: InkWell(
                onTap: () {
                  final budget = context.read<BudgetProvider>();
                  TransactionDetailSheet.show(
                    context: context,
                    transaction: t,
                    currencySymbol: widget.currencySymbol,
                    fromAccountName: budget.getAccountName(t.fromAccountId),
                    toAccountName: t.toAccountId != null ? budget.getAccountName(t.toAccountId!) : null,
                    onEdit: () {
                      Navigator.of(context).pop();
                      EditTransactionSheet.show(
                        context: context,
                        transaction: t,
                        accounts: budget.accounts,
                        currencySymbol: widget.currencySymbol,
                        onSave: ({
                          required newType,
                          required newAmount,
                          required newCategory,
                          required newFromAccountId,
                          newToAccountId,
                          required newDate,
                          required newDescription,
                        }) async {
                          await budget.updateTransaction(
                            t.id,
                            {
                              'type': newType,
                              'amount': newAmount,
                              'category': newCategory,
                              'fromAccountId': newFromAccountId,
                              'toAccountId': newToAccountId,
                              'date': newDate,
                              'description': newDescription,
                            },
                          );
                        },
                        onDelete: () async {
                          await budget.deleteTransaction(t.id);
                        },
                      );
                    },
                    onDelete: () async {
                      await budget.deleteTransaction(t.id);
                    },
                  );
                },
                child: Row(
                  children: [
                    Container(
                      width: 32,
                      height: 32,
                      decoration: BoxDecoration(
                        color: isDark
                            ? (isIncome ? AppColors.incomeGreen : AppColors.expenseRed)
                                .withValues(alpha: 0.18)
                            : (isIncome ? AppColors.incomeBg : AppColors.expenseBg),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isIncome ? Icons.arrow_upward_rounded : Icons.arrow_downward_rounded,
                        color: isIncome ? AppColors.incomeGreen : AppColors.expenseRed,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.description.isNotEmpty ? t.description : t.category,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                              fontSize: 13,
                              fontWeight: FontWeight.bold,
                              color: textColor,
                            ),
                          ),
                          Text(
                            DateFormatter.formatDate(t.date),
                            style: TextStyle(fontSize: 11, color: textMuted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${isIncome ? "+" : "−"}${CurrencyFormatter.format(t.amount, symbol: widget.currencySymbol)}',
                      style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.bold,
                        color: isIncome ? AppColors.incomeGreen : AppColors.expenseRed,
                      ),
                    ),
                  ],
                ),
              ),
            );
          }),
      ],
    );
  }
}
