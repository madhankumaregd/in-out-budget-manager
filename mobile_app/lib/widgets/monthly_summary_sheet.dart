import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../providers/budget_provider.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/currency_formatter.dart';
import 'swipe_dismiss_bottom_sheet.dart';
import 'month_navigator_bar.dart';
import 'month_swipe_container.dart';

/// Shared wide-bar, non-colliding monthly cashflow bar chart used on both
/// the Dashboard summary card and inside [MonthlySummarySheet].
class MonthlySummaryBarChart extends StatelessWidget {
  final DateTime month;
  final double income;
  final double expense;
  final String currency;
  final bool isDark;
  final double plotHeight;

  const MonthlySummaryBarChart({
    super.key,
    required this.month,
    required this.income,
    required this.expense,
    required this.currency,
    required this.isDark,
    this.plotHeight = 200.0,
  });

  @override
  Widget build(BuildContext context) {
    final monthShort = DateFormat('MMM').format(month);
    final rawMax = math.max(income, expense);
    final effectiveMax = rawMax <= 0 ? 1000.0 : rawMax;

    final rawStep = effectiveMax / 4.0;
    final magnitude =
        math.pow(10, (math.log(rawStep) / math.ln10).floor()).toDouble();
    final normalized = rawStep / magnitude;
    final double niceMult;
    if (normalized <= 1.0) {
      niceMult = 1.0;
    } else if (normalized <= 2.0) {
      niceMult = 2.0;
    } else if (normalized <= 2.5) {
      niceMult = 2.5;
    } else if (normalized <= 5.0) {
      niceMult = 5.0;
    } else {
      niceMult = 10.0;
    }
    final step = niceMult * magnitude;
    final stepCount = math.max(4, (effectiveMax * 1.25 / step).ceil());
    final maxY = step * stepCount;

    return LayoutBuilder(
      builder: (context, constraints) {
        const yAxisWidth = 46.0;
        const topPadding = 26.0;
        final plotWidth = math.max(120.0, constraints.maxWidth - yAxisWidth);

        // 2.5x wider bars than original (34.0 * 2.5 = 85.0), safely bounded to avoid collision
        final barsSpace = (plotWidth * 0.14).clamp(24.0, 48.0);
        final maxSafeBarWidth = (plotWidth - barsSpace - 24.0) / 2;
        final barWidth = math.min(85.0, maxSafeBarWidth).clamp(48.0, 96.0);
        final adaptiveFontSize = (barWidth * 0.18).clamp(11.0, 15.0);

        final gridColor =
            isDark ? const Color(0xFF1E293B) : Colors.grey.shade200;
        final labelColor =
            isDark ? Colors.grey.shade400 : Colors.grey.shade600;

        return TweenAnimationBuilder<double>(
          tween: Tween(begin: 0.0, end: 1.0),
          duration: const Duration(milliseconds: 550),
          curve: Curves.easeOutCubic,
          builder: (context, animValue, _) {
            return Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                SizedBox(
                  height: plotHeight + topPadding,
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      // Y-Axis Ticks
                      SizedBox(
                        width: yAxisWidth,
                        height: plotHeight + topPadding,
                        child: Stack(
                          clipBehavior: Clip.none,
                          children: List.generate(stepCount, (i) {
                            final tickValue = step * (i + 1);
                            final bottomOffset = (tickValue / maxY) * plotHeight;
                            return Positioned(
                              left: 0,
                              right: 6,
                              bottom: bottomOffset - 7,
                              child: Text(
                                CurrencyFormatter.compact(
                                  tickValue,
                                  symbol: '',
                                ),
                                textAlign: TextAlign.right,
                                style: TextStyle(
                                  fontSize: 10,
                                  color: Colors.grey.shade400,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            );
                          }),
                        ),
                      ),
                      // Plot Area with Gridlines + Bars
                      Expanded(
                        child: SizedBox(
                          height: plotHeight + topPadding,
                          child: Stack(
                            clipBehavior: Clip.none,
                            children: [
                              ...List.generate(stepCount, (i) {
                                final tickValue = step * (i + 1);
                                final bottomOffset =
                                    (tickValue / maxY) * plotHeight;
                                return Positioned(
                                  left: 0,
                                  right: 0,
                                  bottom: bottomOffset,
                                  child: Container(height: 1, color: gridColor),
                                );
                              }),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                child: Container(height: 1, color: gridColor),
                              ),
                              Positioned(
                                left: 0,
                                right: 0,
                                bottom: 0,
                                height: plotHeight + topPadding,
                                child: Row(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  crossAxisAlignment: CrossAxisAlignment.end,
                                  children: [
                                    _buildSingleBar(
                                      label: 'Income',
                                      value: income,
                                      barColor: AppColors.incomeGreen,
                                      barWidth: barWidth,
                                      maxY: maxY,
                                      animValue: animValue,
                                      fontSize: adaptiveFontSize,
                                    ),
                                    SizedBox(width: barsSpace),
                                    _buildSingleBar(
                                      label: 'Expense',
                                      value: expense,
                                      barColor: AppColors.expenseRed,
                                      barWidth: barWidth,
                                      maxY: maxY,
                                      animValue: animValue,
                                      fontSize: adaptiveFontSize,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const SizedBox(width: yAxisWidth),
                    Expanded(
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          SizedBox(
                            width: barWidth,
                            child: Text(
                              '$monthShort · Income',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: labelColor,
                              ),
                            ),
                          ),
                          SizedBox(width: barsSpace),
                          SizedBox(
                            width: barWidth,
                            child: Text(
                              '$monthShort · Expense',
                              textAlign: TextAlign.center,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: labelColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _buildSingleBar({
    required String label,
    required double value,
    required Color barColor,
    required double barWidth,
    required double maxY,
    required double animValue,
    required double fontSize,
  }) {
    final targetHeight = maxY > 0 ? (value / maxY) * plotHeight : 0.0;
    final clampedHeight = value > 0 ? math.max(6.0, targetHeight) : 0.0;
    final barHeight = clampedHeight * animValue;
    final formattedCompact = CurrencyFormatter.compact(value, symbol: currency);
    final fitsInside = barHeight >= 34.0;

    return Tooltip(
      triggerMode: TooltipTriggerMode.tap,
      message: '$label: ${CurrencyFormatter.format(value, symbol: currency)}',
      decoration: BoxDecoration(
        color: const Color(0xFF1E293B),
        borderRadius: BorderRadius.circular(8),
      ),
      textStyle: const TextStyle(
        color: Colors.white,
        fontSize: 12,
        fontWeight: FontWeight.w600,
      ),
      child: SizedBox(
        width: barWidth,
        height: plotHeight + 26.0,
        child: Stack(
          alignment: Alignment.bottomCenter,
          clipBehavior: Clip.none,
          children: [
            if (barHeight > 0)
              Container(
                width: barWidth,
                height: barHeight,
                decoration: BoxDecoration(
                  color: barColor,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(12),
                  ),
                ),
                alignment: Alignment.center,
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                child: fitsInside
                    ? FittedBox(
                        fit: BoxFit.scaleDown,
                        child: Text(
                          formattedCompact,
                          style: TextStyle(
                            color: Colors.white,
                            fontSize: fontSize,
                            fontWeight: FontWeight.w800,
                          ),
                        ),
                      )
                    : null,
              ),
            if (!fitsInside)
              Positioned(
                bottom: barHeight + 6,
                child: ConstrainedBox(
                  constraints: BoxConstraints(maxWidth: barWidth),
                  child: Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 8,
                      vertical: 3,
                    ),
                    decoration: BoxDecoration(
                      color: value > 0
                          ? barColor
                          : barColor.withValues(alpha: 0.7),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        formattedCompact,
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: (fontSize - 1.5).clamp(10.0, 13.0),
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}

/// Month-swipeable bottom sheet displaying Monthly Income vs Expense Summary.
class MonthlySummarySheet extends StatefulWidget {
  final List<TransactionModel> transactions;
  final String currency;
  final DateTime? initialMonth;

  const MonthlySummarySheet({
    super.key,
    required this.transactions,
    this.currency = '₹',
    this.initialMonth,
  });

  static void show({
    required BuildContext context,
    required List<TransactionModel> transactions,
    String currency = '₹',
    DateTime? initialMonth,
  }) {
    SwipeDismissBottomSheet.show(
      context: context,
      title: 'Monthly Summary',
      subtitle: 'Swipe left or right to compare months',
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
            child: const Icon(
              Icons.bar_chart_rounded,
              color: AppColors.primaryIndigo,
              size: 24,
            ),
          );
        },
      ),
      child: MonthlySummarySheet(
        transactions: transactions,
        currency: currency,
        initialMonth: initialMonth,
      ),
    );
  }

  @override
  State<MonthlySummarySheet> createState() => _MonthlySummarySheetState();
}

class _MonthlySummarySheetState extends State<MonthlySummarySheet> {
  late DateTime _selectedMonth;

  @override
  void initState() {
    super.initState();
    final base = widget.initialMonth ?? DateTime.now();
    _selectedMonth = DateTime(base.year, base.month);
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
    final cardBg = isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC);
    final cardBorder = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final textMuted = isDark ? const Color(0xFF94A3B8) : AppColors.textMuted;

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
            cardBg: cardBg,
            cardBorder: cardBorder,
            textPrimary: textPrimary,
            textMuted: textMuted,
          ),
        ),
      ],
    );
  }

  Widget _buildMonthBody({
    required DateTime month,
    required bool isDark,
    required Color cardBg,
    required Color cardBorder,
    required Color textPrimary,
    required Color textMuted,
  }) {
    final monthTxs = widget.transactions.where((t) {
      return t.date.year == month.year && t.date.month == month.month;
    }).toList();

    final incomeTxs = monthTxs
        .where((t) => t.type == 'income' && !BudgetProvider.isInitialBalanceTx(t))
        .toList();
    final expenseTxs = monthTxs.where((t) => t.type == 'expense').toList();

    final income = incomeTxs.fold(0.0, (sum, t) => sum + t.amount);
    final expense = expenseTxs.fold(0.0, (sum, t) => sum + t.amount);
    final netCashflow = income - expense;
    final savingsRate =
        income > 0 ? ((income - expense) / income * 100).clamp(-999.0, 100.0) : 0.0;
    final monthName = DateFormat('MMMM yyyy').format(month);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── 3 Summary Pills: Income, Expense, Net Cashflow ──
        Row(
          children: [
            Expanded(
              child: _statPill(
                label: 'Income',
                value: '+${CurrencyFormatter.format(income, currency: widget.currency)}',
                sub: '${incomeTxs.length} txns',
                color: AppColors.incomeGreen,
                bgColor: isDark
                    ? AppColors.incomeGreen.withValues(alpha: 0.15)
                    : AppColors.incomeBg,
                icon: Icons.arrow_upward_rounded,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _statPill(
                label: 'Expense',
                value: '-${CurrencyFormatter.format(expense, currency: widget.currency)}',
                sub: '${expenseTxs.length} txns',
                color: AppColors.expenseRed,
                bgColor: isDark
                    ? AppColors.expenseRed.withValues(alpha: 0.15)
                    : AppColors.expenseBg,
                icon: Icons.arrow_downward_rounded,
              ),
            ),
            const SizedBox(width: 8),
            Expanded(
              child: _statPill(
                label: 'Net Flow',
                value:
                    '${netCashflow >= 0 ? '+' : '−'}${CurrencyFormatter.format(netCashflow.abs(), currency: widget.currency)}',
                sub: income > 0 ? '${savingsRate.toStringAsFixed(0)}% saved' : '—',
                color: netCashflow >= 0 ? AppColors.incomeGreen : AppColors.expenseRed,
                bgColor: isDark
                    ? (netCashflow >= 0 ? AppColors.incomeGreen : AppColors.expenseRed)
                        .withValues(alpha: 0.15)
                    : (netCashflow >= 0 ? AppColors.incomeBg : AppColors.expenseBg),
                icon: netCashflow >= 0
                    ? Icons.savings_rounded
                    : Icons.trending_down_rounded,
              ),
            ),
          ],
        ),

        const SizedBox(height: 16),

        // ── Monthly Cash Flow Comparison Bar Chart ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: cardBorder),
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$monthName Summary',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Monthly cash flow comparison',
                          style: TextStyle(fontSize: 11, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _legendDot('Income', AppColors.incomeGreen),
                      const SizedBox(width: 10),
                      _legendDot('Expense', AppColors.expenseRed),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 20),
              MonthlySummaryBarChart(
                month: month,
                income: income,
                expense: expense,
                currency: widget.currency,
                isDark: isDark,
                plotHeight: 195.0,
              ),
            ],
          ),
        ),

        if (income == 0 && expense == 0) ...[
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: cardBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.swipe_rounded, size: 18, color: textMuted),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'No income or expenses recorded in $monthName. Swipe left / right to compare other months.',
                    style: TextStyle(fontSize: 12, color: textMuted),
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }

  Widget _statPill({
    required String label,
    required String value,
    required String sub,
    required Color color,
    required Color bgColor,
    required IconData icon,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 9),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 12, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Text(
              value,
              maxLines: 1,
              style: TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w800,
                color: color,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            sub,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 10,
              color: color.withValues(alpha: 0.8),
              fontWeight: FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }

  Widget _legendDot(String label, Color color) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 8,
          height: 8,
          decoration: BoxDecoration(color: color, shape: BoxShape.circle),
        ),
        const SizedBox(width: 4),
        Text(
          label,
          style: TextStyle(
            fontSize: 11,
            color: Colors.grey.shade600,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }
}
