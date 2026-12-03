import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../models/transaction_model.dart';
import '../core/constants/app_colors.dart';
import '../core/utils/currency_formatter.dart';
import 'swipe_dismiss_bottom_sheet.dart';
import 'month_navigator_bar.dart';
import 'month_swipe_container.dart';

/// Month-swipeable bottom sheet displaying Spending by Category breakdown.
class CategorySpendingSheet extends StatefulWidget {
  final List<TransactionModel> transactions;
  final String currency;
  final DateTime? initialMonth;

  static const List<Color> chartPalette = [
    Color(0xFFEF4444), // Crimson Red
    Color(0xFF8B5CF6), // Royal Violet
    Color(0xFFDC2626), // Deep Red
    Color(0xFF7C3AED), // Deep Violet
    Color(0xFFF87171), // Soft Coral Red
    Color(0xFFA78BFA), // Lavender Violet
    Color(0xFFB91C1C), // Rich Dark Red
    Color(0xFF6D28D9), // Royal Deep Violet
  ];

  const CategorySpendingSheet({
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
      title: 'Spending by Category',
      subtitle: 'Swipe left or right to compare months',
      leading: Builder(
        builder: (ctx) {
          final isDark = Theme.of(ctx).brightness == Brightness.dark;
          return Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: isDark
                  ? AppColors.expenseRed.withValues(alpha: 0.2)
                  : const Color(0xFFFEF2F2),
              borderRadius: BorderRadius.circular(14),
            ),
            child: const Icon(
              Icons.donut_large_rounded,
              color: AppColors.expenseRed,
              size: 24,
            ),
          );
        },
      ),
      child: CategorySpendingSheet(
        transactions: transactions,
        currency: currency,
        initialMonth: initialMonth,
      ),
    );
  }

  @override
  State<CategorySpendingSheet> createState() => _CategorySpendingSheetState();
}

class _CategorySpendingSheetState extends State<CategorySpendingSheet> {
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
    final monthExpenses = widget.transactions.where((t) {
      return t.type == 'expense' &&
          t.date.year == month.year &&
          t.date.month == month.month;
    }).toList();

    final Map<String, double> catTotals = {};
    final Map<String, int> catCounts = {};
    double totalExpense = 0.0;

    for (var tx in monthExpenses) {
      final cat = tx.category.isNotEmpty ? tx.category : 'General';
      catTotals[cat] = (catTotals[cat] ?? 0.0) + tx.amount;
      catCounts[cat] = (catCounts[cat] ?? 0) + 1;
      totalExpense += tx.amount;
    }

    final sortedCategories = catTotals.entries.toList()
      ..sort((a, b) => b.value.compareTo(a.value));
    final dominant = sortedCategories.isNotEmpty ? sortedCategories.first : null;
    final dominantPct = (dominant != null && totalExpense > 0)
        ? (dominant.value / totalExpense * 100)
        : 0.0;

    final monthLabel = DateFormat('MMMM yyyy').format(month);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        // ── Monthly Spending Banner ──
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: isDark
                ? AppColors.expenseRed.withValues(alpha: 0.14)
                : const Color(0xFFFEF2F2),
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: isDark
                  ? AppColors.expenseRed.withValues(alpha: 0.35)
                  : const Color(0xFFFECACA),
            ),
          ),
          child: Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'TOTAL SPENT · ${monthLabel.toUpperCase()}',
                      style: const TextStyle(
                        fontSize: 10.5,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 0.6,
                        color: AppColors.expenseRed,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '-${CurrencyFormatter.format(totalExpense, symbol: widget.currency)}',
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: AppColors.expenseRed,
                      ),
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    '${monthExpenses.length} txns',
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                      color: textPrimary,
                    ),
                  ),
                  Text(
                    '${sortedCategories.length} categories',
                    style: TextStyle(fontSize: 11, color: textMuted),
                  ),
                ],
              ),
            ],
          ),
        ),

        if (sortedCategories.isEmpty) ...[
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 40, horizontal: 20),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              color: cardBg,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: cardBorder),
            ),
            child: Column(
              children: [
                Icon(
                  Icons.pie_chart_outline_rounded,
                  size: 48,
                  color: textMuted.withValues(alpha: 0.6),
                ),
                const SizedBox(height: 10),
                Text(
                  'No spending recorded in $monthLabel',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w600,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Swipe left / right or use arrows to browse other months',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 12, color: textMuted),
                ),
              ],
            ),
          ),
        ] else ...[
          if (dominant != null) ...[
            const SizedBox(height: 14),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: isDark
                      ? [const Color(0xFF3B1D28), const Color(0xFF1E1B4B)]
                      : [const Color(0xFFFEF2F2), const Color(0xFFFEE2E2)],
                ),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: AppColors.expenseRed
                      .withValues(alpha: isDark ? 0.35 : 0.25),
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: AppColors.expenseRed.withValues(alpha: 0.2),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(
                      Icons.local_fire_department_rounded,
                      color: AppColors.expenseRed,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'TOP SPENDING CATEGORY',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 0.8,
                            color: AppColors.expenseRed,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '${dominant.key} • ${dominantPct.toStringAsFixed(1)}%',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.bold,
                            color: textPrimary,
                          ),
                        ),
                        Text(
                          '${CurrencyFormatter.format(dominant.value, symbol: widget.currency)} across ${catCounts[dominant.key] ?? 1} txn(s)',
                          style: TextStyle(fontSize: 11, color: textMuted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],

          const SizedBox(height: 16),

          // ── Donut Chart + Ranked Category Breakdown ──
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
                Text(
                  'Category Breakdown',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: textPrimary,
                  ),
                ),
                const SizedBox(height: 16),
                SizedBox(
                  height: 185,
                  child: Stack(
                    alignment: Alignment.center,
                    children: [
                      PieChart(
                        duration: Duration.zero,
                        PieChartData(
                          pieTouchData: PieTouchData(enabled: false),
                          borderData: FlBorderData(show: false),
                          sectionsSpace: 2,
                          centerSpaceRadius: 52,
                          sections: sortedCategories.asMap().entries.map((entry) {
                            final idx = entry.key;
                            final cat = entry.value;
                            final color =
                                CategorySpendingSheet.chartPalette[
                                    idx % CategorySpendingSheet.chartPalette.length];
                            final pct = totalExpense > 0
                                ? (cat.value / totalExpense * 100)
                                : 0.0;
                            return PieChartSectionData(
                              color: color,
                              value: cat.value,
                              title:
                                  pct >= 5 ? '${pct.toStringAsFixed(0)}%' : '',
                              radius: 28,
                              titleStyle: const TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                      Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Spent',
                            style: TextStyle(
                              fontSize: 10,
                              color: textMuted,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                          Text(
                            CurrencyFormatter.compact(
                              totalExpense,
                              symbol: widget.currency,
                            ),
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: AppColors.expenseRed,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 16),
                Divider(height: 1, color: cardBorder),
                const SizedBox(height: 12),
                ListView.separated(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: sortedCategories.length,
                  separatorBuilder: (_, __) => const SizedBox(height: 12),
                  itemBuilder: (ctx, idx) {
                    final cat = sortedCategories[idx];
                    final color = CategorySpendingSheet.chartPalette[
                        idx % CategorySpendingSheet.chartPalette.length];
                    final pct =
                        totalExpense > 0 ? (cat.value / totalExpense * 100) : 0.0;
                    final count = catCounts[cat.key] ?? 1;

                    return Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Container(
                              width: 10,
                              height: 10,
                              decoration: BoxDecoration(
                                color: color,
                                shape: BoxShape.circle,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: Text(
                                cat.key,
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimary,
                                ),
                              ),
                            ),
                            Text(
                              '$count tx • ${pct.toStringAsFixed(1)}%',
                              style: TextStyle(fontSize: 11, color: textMuted),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              CurrencyFormatter.format(
                                cat.value,
                                symbol: widget.currency,
                              ),
                              style: TextStyle(
                                fontSize: 13,
                                fontWeight: FontWeight.bold,
                                color: textPrimary,
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 5),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(4),
                          child: LinearProgressIndicator(
                            value: (pct / 100).clamp(0.0, 1.0),
                            backgroundColor: color.withValues(alpha: 0.15),
                            valueColor: AlwaysStoppedAnimation<Color>(color),
                            minHeight: 5,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ],
            ),
          ),
        ],
      ],
    );
  }
}
