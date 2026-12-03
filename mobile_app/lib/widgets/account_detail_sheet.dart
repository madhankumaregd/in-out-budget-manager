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
import 'month_navigator_bar.dart';
import 'month_swipe_container.dart';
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

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _selectedMonth = DateTime(now.year, now.month);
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

  double _signedEffect(TransactionModel t) {
    if (t.type == 'income') return t.amount;
    if (t.type == 'expense') return -t.amount;
    if (t.type == 'transfer') {
      if (t.fromAccountId == widget.account.id &&
          t.toAccountId == widget.account.id) {
        return 0.0;
      }
      if (t.toAccountId == widget.account.id) return t.amount;
      if (t.fromAccountId == widget.account.id) return -t.amount;
    }
    return 0.0;
  }

  /// Computes continuous day-by-day closing balance spots for [month].
  /// For the current month, ends strictly on today's date (`now.day`) at the right edge
  /// so each new calendar day automatically appends a new point.
  ({
    List<FlSpot> spots,
    int endDay,
    double minX,
    double maxX,
    Set<int> txDays,
    bool isCurrentMonth,
  }) _buildDailyChartData(
    DateTime month,
    List<TransactionModel> accountTxs,
    double currentBalance,
  ) {
    final now = DateTime.now();
    final isCurrentMonth =
        month.year == now.year && month.month == now.month;
    final daysInMonth = DateTime(month.year, month.month + 1, 0).day;
    final int endDay =
        isCurrentMonth ? now.day.clamp(1, daysInMonth) : daysInMonth;

    final endCutoff =
        DateTime(month.year, month.month, endDay, 23, 59, 59, 999);
    double running = currentBalance;
    for (var t in accountTxs) {
      if (t.date.isAfter(endCutoff)) {
        running -= _signedEffect(t);
      }
    }

    final Map<int, double> dailyDelta = {};
    final Set<int> txDays = {};
    for (var t in accountTxs) {
      if (t.date.year == month.year &&
          t.date.month == month.month &&
          t.date.day <= endDay) {
        dailyDelta[t.date.day] =
            (dailyDelta[t.date.day] ?? 0.0) + _signedEffect(t);
        txDays.add(t.date.day);
      }
    }

    final List<double> dayClosing = List<double>.filled(endDay + 1, running);
    for (int d = endDay; d >= 1; d--) {
      dayClosing[d] = running;
      running -= (dailyDelta[d] ?? 0.0);
    }
    final double startOfDay1 = running;

    if (endDay == 1) {
      return (
        spots: [FlSpot(0, startOfDay1), FlSpot(1, dayClosing[1])],
        endDay: 1,
        minX: 0.0,
        maxX: 1.0,
        txDays: txDays,
        isCurrentMonth: isCurrentMonth,
      );
    }

    final spots = <FlSpot>[
      for (int d = 1; d <= endDay; d++) FlSpot(d.toDouble(), dayClosing[d]),
    ];

    return (
      spots: spots,
      endDay: endDay,
      minX: 1.0,
      maxX: endDay.toDouble(),
      txDays: txDays,
      isCurrentMonth: isCurrentMonth,
    );
  }

  @override
  Widget build(BuildContext context) {
    final accountTxs = widget.transactions.where(
      (t) =>
          t.fromAccountId == widget.account.id ||
          t.toAccountId == widget.account.id,
    ).toList();

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final sheetBg = isDark ? const Color(0xFF0F172A) : Colors.white;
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
                          const Icon(Icons.edit_outlined,
                              size: 12, color: AppColors.primaryIndigo),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        CurrencyFormatter.format(
                          widget.account.balance,
                          symbol: widget.currencySymbol,
                        ),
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
                      side: BorderSide(
                        color: isDark
                            ? const Color(0xFF475569)
                            : const Color(0xFFCBD5E1),
                      ),
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  OutlinedButton.icon(
                    onPressed: () {
                      Navigator.of(context).pop();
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
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 8),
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

        // ── Month Navigator Header ──
        MonthNavigatorBar(
          selectedMonth: _selectedMonth,
          onPrevMonth: _goToPrevMonth,
          onNextMonth: _goToNextMonth,
          onJumpToCurrentMonth: _goToCurrentMonth,
        ),

        const SizedBox(height: 12),

        // ── Ghost-Free Horizontal Swipe Content for Selected Month ──
        MonthSwipeContainer(
          selectedMonth: _selectedMonth,
          backgroundColor: sheetBg,
          minHeightReservedAbove: 225.0,
          onMonthChanged: (newMonth) {
            setState(() => _selectedMonth = newMonth);
          },
          builder: (ctx, month) => _buildMonthContent(
            context: ctx,
            month: month,
            accountTxs: accountTxs,
            isDark: isDark,
            cardBg: cardBg,
            cardBorder: cardBorder,
            textColor: textColor,
            textMuted: textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthContent({
    required BuildContext context,
    required DateTime month,
    required List<TransactionModel> accountTxs,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textColor,
    required Color textMuted,
  }) {
    final monthTxs = accountTxs.where(
      (t) => t.date.year == month.year && t.date.month == month.month,
    ).toList();

    final monthIncomeTxs = monthTxs.where(
      (t) => t.isIncome && !BudgetProvider.isInitialBalanceTx(t),
    ).toList();
    final monthExpenseTxs = monthTxs.where((t) => t.isExpense).toList();

    final double monthIncome =
        monthIncomeTxs.fold(0.0, (sum, t) => sum + t.amount);
    final double monthExpense =
        monthExpenseTxs.fold(0.0, (sum, t) => sum + t.amount);

    final chartData = _buildDailyChartData(
      month,
      accountTxs,
      widget.account.balance,
    );
    final spots = chartData.spots;
    final endDay = chartData.endDay;
    final int labelStep = endDay <= 6 ? 1 : (endDay / 4).ceil();

    double minY = spots.map((s) => s.y).reduce((a, b) => a < b ? a : b);
    double maxY = spots.map((s) => s.y).reduce((a, b) => a > b ? a : b);
    if (minY == maxY) {
      final pad = (minY.abs() * 0.2).clamp(50.0, double.infinity);
      minY = minY - pad;
      maxY = maxY + pad;
    } else {
      final span = maxY - minY;
      minY = minY - span * 0.08;
      maxY = maxY + span * 0.10;
    }

    final rightEdgeLabel = chartData.isCurrentMonth
        ? 'Today (${DateFormat('MMM d').format(DateTime.now())}) at right'
        : '${DateFormat('MMM d').format(DateTime(month.year, month.month, endDay))} at right';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Specific Income & Expense Cards for This Month ──
        Row(
          children: [
            Expanded(
              child: StatCard(
                title: 'Income',
                amountText:
                    '+${CurrencyFormatter.format(monthIncome, symbol: widget.currencySymbol)}',
                subtitle: 'From ${monthIncomeTxs.length} txns',
                icon: Icons.trending_up_rounded,
                gradient: AppColors.incomeCardGradient,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: StatCard(
                title: 'Expense',
                amountText:
                    '-${CurrencyFormatter.format(monthExpense, symbol: widget.currencySymbol)}',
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
                const Icon(Icons.trending_up_rounded,
                    color: AppColors.primaryPurple, size: 18),
                const SizedBox(width: 6),
                Text(
                  'Balance Trend (${DateFormat('MMM yyyy').format(month)})',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textColor,
                  ),
                ),
              ],
            ),
            Text(
              rightEdgeLabel,
              style: TextStyle(fontSize: 11, color: Colors.grey[500]),
            ),
          ],
        ),

        const SizedBox(height: 12),

        // ── Day-by-Day Line Chart (Current Date Pinned at Right Edge) ──
        Container(
          height: 180,
          padding: const EdgeInsets.only(right: 18, left: 4, top: 16, bottom: 8),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cardBorder),
          ),
          child: LineChart(
            duration: Duration.zero,
            LineChartData(
              lineTouchData: const LineTouchData(enabled: false),
              gridData: const FlGridData(show: false),
              titlesData: FlTitlesData(
                rightTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                topTitles:
                    const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                bottomTitles: AxisTitles(
                  sideTitles: SideTitles(
                    showTitles: true,
                    reservedSize: 22,
                    interval: 1,
                    getTitlesWidget: (val, meta) {
                      final day = val.round();
                      if ((val - day).abs() > 0.01) {
                        return const SizedBox.shrink();
                      }
                      if (endDay == 1) {
                        final label = day == 0 ? 'Start' : '${month.month}/1';
                        return Padding(
                          padding: const EdgeInsets.only(top: 4.0),
                          child: Text(
                            label,
                            style: const TextStyle(
                                fontSize: 10, color: Color(0xFF94A3B8)),
                          ),
                        );
                      }
                      if (day < 1 || day > endDay) {
                        return const SizedBox.shrink();
                      }
                      final showLabel = endDay <= 6 ||
                          day == 1 ||
                          day == endDay ||
                          ((day - 1) % labelStep == 0 &&
                              (endDay - day) >= (labelStep * 0.65).ceil());
                      if (!showLabel) return const SizedBox.shrink();
                      return Padding(
                        padding: const EdgeInsets.only(top: 4.0),
                        child: Text(
                          '${month.month}/$day',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: day == endDay
                                ? FontWeight.bold
                                : FontWeight.normal,
                            color: day == endDay
                                ? AppColors.primaryPurple
                                : const Color(0xFF94A3B8),
                          ),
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
                        CurrencyFormatter.formatCompact(
                          val,
                          symbol: widget.currencySymbol,
                        ),
                        style: const TextStyle(
                            fontSize: 10, color: Color(0xFF94A3B8)),
                      );
                    },
                  ),
                ),
              ),
              borderData: FlBorderData(show: false),
              minX: chartData.minX,
              maxX: chartData.maxX,
              minY: minY,
              maxY: maxY,
              lineBarsData: [
                LineChartBarData(
                  spots: spots,
                  isCurved: true,
                  preventCurveOverShooting: true,
                  color: AppColors.primaryPurple,
                  barWidth: 3,
                  isStrokeCapRound: true,
                  dotData: FlDotData(
                    show: true,
                    checkToShowDot: (spot, barData) {
                      final d = spot.x.round();
                      if (endDay <= 10) return true;
                      return d == 1 ||
                          d == endDay ||
                          chartData.txDays.contains(d);
                    },
                    getDotPainter: (spot, percent, barData, index) {
                      final isEnd = spot.x.round() == endDay;
                      return FlDotCirclePainter(
                        radius: isEnd ? 4.5 : 3.0,
                        color: AppColors.primaryPurple,
                        strokeWidth: isEnd ? 2.0 : 0.0,
                        strokeColor: Colors.white,
                      );
                    },
                  ),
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
                const Icon(Icons.history_rounded,
                    color: AppColors.primaryIndigo, size: 18),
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
                Icon(Icons.receipt_long_rounded,
                    size: 36, color: textMuted.withValues(alpha: 0.5)),
                const SizedBox(height: 8),
                Text(
                  'No transactions recorded in ${DateFormat('MMMM yyyy').format(month)}',
                  style: TextStyle(fontSize: 13, color: textMuted),
                ),
              ],
            ),
          )
        else
          ...(List<TransactionModel>.from(monthTxs)
                ..sort((a, b) => b.date.compareTo(a.date)))
              .map((t) {
            final isIncome = t.type == 'income' ||
                (t.type == 'transfer' && t.toAccountId == widget.account.id);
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
                    toAccountName: t.toAccountId != null
                        ? budget.getAccountName(t.toAccountId!)
                        : null,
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
                            ? (isIncome
                                    ? AppColors.incomeGreen
                                    : AppColors.expenseRed)
                                .withValues(alpha: 0.18)
                            : (isIncome
                                ? AppColors.incomeBg
                                : AppColors.expenseBg),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(
                        isIncome
                            ? Icons.arrow_upward_rounded
                            : Icons.arrow_downward_rounded,
                        color: isIncome
                            ? AppColors.incomeGreen
                            : AppColors.expenseRed,
                        size: 18,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            t.description.isNotEmpty
                                ? t.description
                                : t.category,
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
                        color: isIncome
                            ? AppColors.incomeGreen
                            : AppColors.expenseRed,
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
