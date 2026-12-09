import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:intl/intl.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/account_model.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../widgets/stat_card.dart';
import '../../widgets/add_account_sheet.dart';
import '../../widgets/add_transaction_sheet.dart';
import '../../widgets/transfer_sheet.dart';
import '../../widgets/dashboard_detail_sheet.dart';
import '../../widgets/month_swipe_container.dart';
import '../../widgets/account_detail_sheet.dart';
import '../../widgets/edit_account_sheet.dart';
import '../../widgets/category_spending_sheet.dart';
import '../../widgets/monthly_summary_sheet.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  late DateTime _statsMonth;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _statsMonth = DateTime(now.year, now.month);
  }

  void _showAddTransaction(BuildContext context, String type) {
    final budget = context.read<BudgetProvider>();
    AddTransactionSheet.show(
      context: context,
      type: type,
      accounts: budget.accounts,
      currencySymbol: context.read<AuthProvider>().currencySymbol,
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

  void _showTransfer(BuildContext context) {
    final budget = context.read<BudgetProvider>();
    TransferSheet.show(
      context: context,
      accounts: budget.accounts,
      currencySymbol: context.read<AuthProvider>().currencySymbol,
      onSave: ({
        required type,
        required amount,
        required category,
        required fromAccountId,
        required toAccountId,
        required date,
        required description,
      }) async {
        await budget.addTransaction(
          type: type,
          amount: amount,
          category: category,
          fromAccountId: fromAccountId,
          toAccountId: toAccountId,
          date: date,
          description: description,
        );
      },
      onSplitSave: ({
        required splits,
        required toAccountId,
        required date,
        required description,
      }) async {
        await budget.addSplitTransfer(
          splits: splits,
          toAccountId: toAccountId,
          date: date,
          description: description,
        );
      },
    );
  }

  void _showAddAccount(BuildContext context) {
    final budget = context.read<BudgetProvider>();
    AddAccountSheet.show(
      context: context,
      currencySymbol: context.read<AuthProvider>().currencySymbol,
      onSave: (name, type, balance) async {
        await budget.addAccount(
          name: name,
          type: type,
          initialBalance: balance,
        );
      },
    );
  }

  void _showDetailSheet(
    BuildContext context,
    String mode, {
    DateTime? initialMonth,
  }) {
    final budget = context.read<BudgetProvider>();
    DashboardDetailSheet.show(
      context: context,
      mode: mode,
      accounts: budget.accounts,
      transactions: budget.transactions,
      currencySymbol: context.read<AuthProvider>().currencySymbol,
      initialMonth: initialMonth,
    );
  }

  void _showAccountDetail(BuildContext context, AccountModel account) {
    final budget = context.read<BudgetProvider>();
    final currency = context.read<AuthProvider>().currencySymbol;
    AccountDetailSheet.show(
      context: context,
      account: account,
      transactions: budget.transactions,
      currencySymbol: currency,
      onEdit: () {
        Navigator.of(context).pop();
        EditAccountSheet.show(
          context: context,
          account: account,
          currencySymbol: currency,
          onSave: (name, type, balance) async {
            await budget.updateAccount(
              accountId: account.id,
              name: name,
              type: type,
              balance: balance,
            );
          },
        );
      },
      onDelete: () async {
        try {
          await budget.deleteAccount(account.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Account "${account.name}" moved to Trash'),
                backgroundColor: AppColors.primaryIndigo,
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(e.toString().replaceFirst('Exception: ', '')),
                backgroundColor: AppColors.expenseRed,
              ),
            );
          }
        }
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final budget = context.watch<BudgetProvider>();

    if (budget.isLoading && budget.accounts.isEmpty && budget.transactions.isEmpty) {
      return const Center(
        child: CircularProgressIndicator(color: AppColors.primaryIndigo),
      );
    }

    final isDark = Theme.of(context).brightness == Brightness.dark;
    final cardBg = AppColors.surface(isDark);
    final cardBorder = AppColors.border(isDark);
    final textPrimaryColor = AppColors.textMain(isDark);
    final textSecondaryColor = AppColors.textSub(isDark);

    final currency = auth.currencySymbol;
    final userName = auth.userProfile?.displayName.isNotEmpty == true
        ? auth.userProfile!.displayName
        : 'User';

    final now = DateTime.now();
    final totalBalance = budget.totalBalance;
    final totalIncome = budget.thisMonthIncome;
    final totalExpense = budget.thisMonthExpense;
    final accounts = budget.accounts;
    final transactions = budget.transactions;

    final categoryData = budget.currentMonthCategorySpending;

    final isStatsCurrentMonth =
        _statsMonth.year == now.year && _statsMonth.month == now.month;

    String formatCardMonth(DateTime m) {
      final abbr = DateFormat('MMM').format(m);
      return m.year == now.year
          ? abbr
          : '$abbr \'${(m.year % 100).toString().padLeft(2, '0')}';
    }

    return RefreshIndicator(
      color: AppColors.primaryIndigo,
      onRefresh: () async {
        final user = auth.currentUser;
        if (user != null) {
          await budget.refreshData(currencySymbol: currency);
          await auth.reloadUser();
        }
      },
      child: SingleChildScrollView(
        key: const PageStorageKey('dashboard_scroll_view'),
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Welcome Section
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(
                            'Welcome back, ',
                            style: AppTypography.heading(
                              fontSize: 22,
                              color: textPrimaryColor,
                            ),
                          ),
                          Flexible(
                            child: Text(
                              userName,
                              overflow: TextOverflow.ellipsis,
                              style: AppTypography.heading(
                                fontSize: 22,
                                color: AppColors.accent(isDark),
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        'Here\'s your financial overview',
                        style: TextStyle(
                          fontSize: 13,
                          color: textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),

            // Stat Cards (Total Balance Hero + Tonal Income / Expense)
            StatCard(
              title: 'Total Balance',
              amountText: CurrencyFormatter.format(totalBalance, symbol: currency),
              subtitle: 'Across ${accounts.length} accounts',
              icon: Icons.account_balance_wallet_rounded,
              gradient: AppColors.balanceGradient(isDark),
              isHero: true,
              onTap: () => _showDetailSheet(context, 'accounts'),
            ),
            const SizedBox(height: 12),
            if (!isStatsCurrentMonth) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      InkWell(
                        onTap: () => setState(() {
                          _statsMonth = DateTime(
                            _statsMonth.year,
                            _statsMonth.month - 1,
                          );
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.chevron_left_rounded,
                            size: 18,
                            color: textSecondaryColor,
                          ),
                        ),
                      ),
                      const SizedBox(width: 4),
                      Text(
                        DateFormat('MMMM yyyy').format(_statsMonth),
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w700,
                          color: textSecondaryColor,
                        ),
                      ),
                      const SizedBox(width: 4),
                      InkWell(
                        onTap: () => setState(() {
                          _statsMonth = DateTime(
                            _statsMonth.year,
                            _statsMonth.month + 1,
                          );
                        }),
                        borderRadius: BorderRadius.circular(8),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(
                            Icons.chevron_right_rounded,
                            size: 18,
                            color: textSecondaryColor,
                          ),
                        ),
                      ),
                    ],
                  ),
                  GestureDetector(
                    onTap: () => setState(() {
                      _statsMonth = DateTime(now.year, now.month);
                    }),
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.primaryPurple.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        'Jump to Current Month',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AppColors.accent(isDark),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
            MonthSwipeContainer(
              selectedMonth: _statsMonth,
              backgroundColor: Theme.of(context).scaffoldBackgroundColor,
              onMonthChanged: (m) => setState(() => _statsMonth = m),
              builder: (ctx, month) {
                final monthTxs = transactions.where(
                  (t) =>
                      t.date.year == month.year && t.date.month == month.month,
                );
                final monthIncomeTxs = monthTxs
                    .where((t) =>
                        t.type == 'income' &&
                        !BudgetProvider.isInitialBalanceTx(t))
                    .toList();
                final monthExpenseTxs =
                    monthTxs.where((t) => t.type == 'expense').toList();
                final mIncome =
                    monthIncomeTxs.fold(0.0, (sum, t) => sum + t.amount);
                final mExpense =
                    monthExpenseTxs.fold(0.0, (sum, t) => sum + t.amount);
                final mLabel = formatCardMonth(month);

                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 2),
                  child: Row(
                    children: [
                      Expanded(
                        child: StatCard(
                          title: 'Income ($mLabel)',
                          amountText:
                              '+${CurrencyFormatter.format(mIncome, symbol: currency)}',
                          subtitle: 'From ${monthIncomeTxs.length} txns',
                          icon: Icons.trending_up_rounded,
                          gradient: AppColors.incomeCardGradient,
                          useTonalSurface: true,
                          accentColor: AppColors.income(isDark),
                          iconTintColor: AppColors.incomeTint(isDark),
                          onTap: () => _showDetailSheet(
                            context,
                            'income',
                            initialMonth: month,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: StatCard(
                          title: 'Expense ($mLabel)',
                          amountText:
                              '-${CurrencyFormatter.format(mExpense, symbol: currency)}',
                          subtitle: 'From ${monthExpenseTxs.length} txns',
                          icon: Icons.trending_down_rounded,
                          gradient: AppColors.expenseCardGradient,
                          useTonalSurface: true,
                          accentColor: AppColors.expense(isDark),
                          iconTintColor: AppColors.expenseTint(isDark),
                          onTap: () => _showDetailSheet(
                            context,
                            'expense',
                            initialMonth: month,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
            const SizedBox(height: 20),

            // Quick Actions: Income, Expense, Transfer
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 12),
              decoration: BoxDecoration(
                color: cardBg,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: cardBorder),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                    blurRadius: 15,
                    offset: const Offset(0, 4),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.arrow_upward_rounded,
                      color: AppColors.income(isDark),
                      bgColor: AppColors.incomeTint(isDark),
                      label: 'Income',
                      onTap: () => _showAddTransaction(context, 'income'),
                      isDark: isDark,
                      textPrimaryColor: textPrimaryColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.arrow_downward_rounded,
                      color: AppColors.expense(isDark),
                      bgColor: AppColors.expenseTint(isDark),
                      label: 'Expense',
                      onTap: () => _showAddTransaction(context, 'expense'),
                      isDark: isDark,
                      textPrimaryColor: textPrimaryColor,
                    ),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: _buildActionButton(
                      icon: Icons.swap_horiz_rounded,
                      color: AppColors.transfer(isDark),
                      bgColor: AppColors.transferTint(isDark),
                      label: 'Transfer',
                      onTap: () => _showTransfer(context),
                      isDark: isDark,
                      textPrimaryColor: textPrimaryColor,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 24),

            // Spending by Category Donut Chart (Current Month; tap to browse previous months)
            if (transactions.isNotEmpty || categoryData.isNotEmpty) ...[
              _buildCategoryChart(
                context,
                now,
                categoryData,
                transactions,
                currency,
                cardBg,
                cardBorder,
                textPrimaryColor,
                textSecondaryColor,
                isDark,
              ),
              const SizedBox(height: 24),
            ],

            // Monthly Summary Chart (Current Month; tap to browse previous & future months)
            if (transactions.isNotEmpty || totalIncome > 0 || totalExpense > 0) ...[
              _buildMonthlyChart(
                context,
                now,
                totalIncome,
                totalExpense,
                transactions,
                currency,
                cardBg,
                cardBorder,
                textPrimaryColor,
                textSecondaryColor,
                isDark,
              ),
              const SizedBox(height: 24),
            ],

            // Your Accounts Section
            _buildAccountsSection(context, accounts, currency, cardBg, cardBorder, textPrimaryColor, textSecondaryColor, isDark),
            const SizedBox(height: 30),
          ],
        ),
      ),
    );
  }

  Widget _buildActionButton({
    required IconData icon,
    required Color color,
    required Color bgColor,
    required String label,
    required VoidCallback onTap,
    required bool isDark,
    required Color textPrimaryColor,
  }) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.symmetric(vertical: 10),
          decoration: BoxDecoration(
            color: AppColors.surfaceElevated(isDark),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: AppColors.border(isDark)),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: bgColor,
                  shape: BoxShape.circle,
                ),
                child: Icon(icon, color: color, size: 20),
              ),
              const SizedBox(height: 6),
              Text(
                label,
                style: TextStyle(
                  fontSize: 13,
                  fontWeight: FontWeight.w600,
                  color: textPrimaryColor,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildMonthlyChart(
    BuildContext context,
    DateTime now,
    double income,
    double expense,
    List<dynamic> transactions,
    String currency,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
    bool isDark,
  ) {
    final budget = context.read<BudgetProvider>();
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => MonthlySummarySheet.show(
          context: context,
          transactions: budget.transactions,
          currency: currency,
          initialMonth: DateTime(now.year, now.month),
        ),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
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
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                '${DateFormat('MMMM yyyy').format(now)} Summary',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                  color: textPrimaryColor,
                                ),
                              ),
                            ),
                            const SizedBox(width: 4),
                            Icon(
                              Icons.chevron_right_rounded,
                              size: 18,
                              color: textSecondaryColor,
                            ),
                          ],
                        ),
                        const SizedBox(height: 2),
                        Text(
                          'Monthly cash flow · Tap to view history',
                          style: TextStyle(fontSize: 11, color: textSecondaryColor),
                        ),
                      ],
                    ),
                  ),
                  Row(
                    children: [
                      _chartLegend('Income', AppColors.incomeGreen),
                      const SizedBox(width: 10),
                      _chartLegend('Expense', AppColors.expenseRed),
                    ],
                  ),
                ],
              ),
              const SizedBox(height: 24),
              MonthlySummaryBarChart(
                month: now,
                income: income,
                expense: expense,
                currency: currency,
                isDark: isDark,
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _chartLegend(String label, Color color) {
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
          style: TextStyle(fontSize: 11, color: Colors.grey.shade600, fontWeight: FontWeight.w500),
        ),
      ],
    );
  }

  Widget _buildCategoryChart(
    BuildContext context,
    DateTime now,
    Map<String, double> categoryData,
    List<dynamic> transactions,
    String currency,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
    bool isDark,
  ) {
    final budget = context.read<BudgetProvider>();
    final colors = CategorySpendingSheet.chartPalette;

    final entries = categoryData.entries.toList();
    final total = categoryData.values.fold<double>(0, (sum, val) => sum + val);
    final monthName = DateFormat('MMMM yyyy').format(now);

    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: () => CategorySpendingSheet.show(
          context: context,
          transactions: budget.transactions,
          currency: currency,
          initialMonth: DateTime(now.year, now.month),
        ),
        borderRadius: BorderRadius.circular(24),
        child: Container(
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: cardBg,
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: cardBorder),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
                blurRadius: 16,
                offset: const Offset(0, 4),
              ),
            ],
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
                          'Spending by Category',
                          style: AppTypography.sectionTitle(
                            fontSize: 17,
                            color: textPrimaryColor,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$monthName · Tap for history',
                          style: TextStyle(fontSize: 12, color: AppColors.textHint(isDark)),
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    Icons.chevron_right_rounded,
                    size: 20,
                    color: textSecondaryColor,
                  ),
                ],
              ),
              const SizedBox(height: 20),
              if (entries.isEmpty)
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 22, horizontal: 12),
                  decoration: BoxDecoration(
                    color: isDark ? const Color(0xFF1E293B) : Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(16),
                    border: Border.all(color: cardBorder),
                  ),
                  child: Column(
                    children: [
                      Icon(
                        Icons.donut_large_rounded,
                        size: 32,
                        color: textSecondaryColor.withValues(alpha: 0.6),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        'No spending recorded in $monthName',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap to view previous months',
                        style: TextStyle(fontSize: 11, color: textSecondaryColor),
                      ),
                    ],
                  ),
                )
              else
                Row(
                  children: [
                    SizedBox(
                      width: 140,
                      height: 140,
                      child: PieChart(
                        PieChartData(
                          sectionsSpace: 2,
                          centerSpaceRadius: 36,
                          sections: entries.asMap().entries.map((item) {
                            final idx = item.key;
                            final e = item.value;
                            final percent = total > 0 ? (e.value / total) * 100 : 0.0;
                            return PieChartSectionData(
                              value: e.value,
                              color: colors[idx % colors.length],
                              radius: 30,
                              title: '${percent.toStringAsFixed(0)}%',
                              titleStyle: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.bold,
                                color: Colors.white,
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      child: Column(
                        children: entries.take(5).toList().asMap().entries.map((item) {
                          final idx = item.key;
                          final e = item.value;
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 3),
                            child: Row(
                              children: [
                                Container(
                                  width: 10,
                                  height: 10,
                                  decoration: BoxDecoration(
                                    color: colors[idx % colors.length],
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    e.key,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      fontSize: 12,
                                      color: textPrimaryColor,
                                      fontWeight: FontWeight.w500,
                                    ),
                                  ),
                                ),
                                Text(
                                  CurrencyFormatter.format(e.value, symbol: currency),
                                  style: TextStyle(
                                    fontSize: 12,
                                    fontWeight: FontWeight.bold,
                                    color: textPrimaryColor,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildAccountsSection(
    BuildContext context,
    List<AccountModel> accounts,
    String currency,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
    bool isDark,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Your Accounts',
                style: TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.bold,
                  color: textPrimaryColor,
                ),
              ),
              InkWell(
                onTap: () => _showAddAccount(context),
                borderRadius: BorderRadius.circular(10),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                  decoration: BoxDecoration(
                    gradient: AppColors.primaryGradient,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: const Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(Icons.add, size: 14, color: Colors.white),
                      SizedBox(width: 4),
                      Text(
                        'Add Account',
                        style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.bold,
                          color: Colors.white,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          if (accounts.isEmpty)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 20),
              child: Center(
                child: Column(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 40, color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                    const SizedBox(height: 8),
                    Text(
                      'No accounts yet. Create your first account!',
                      style: TextStyle(fontSize: 13, color: textSecondaryColor),
                    ),
                  ],
                ),
              ),
            )
          else
            ListView.separated(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: accounts.length,
              separatorBuilder: (_, _) => const SizedBox(height: 10),
              itemBuilder: (ctx, index) {
                final acc = accounts[index];
                return Material(
                  color: Colors.transparent,
                  child: InkWell(
                    onTap: () => _showAccountDetail(context, acc),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                      decoration: BoxDecoration(
                        color: AppColors.surfaceElevated(isDark),
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: AppColors.border(isDark)),
                      ),
                      child: Row(
                        children: [
                          Container(
                            width: 40,
                            height: 40,
                            decoration: BoxDecoration(
                              color: AppColors.accentTint(isDark),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Icon(
                              Icons.account_balance_rounded,
                              size: 20,
                              color: AppColors.accent(isDark),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  acc.name,
                                  style: AppTypography.body(
                                    fontSize: 14.5,
                                    fontWeight: FontWeight.w600,
                                    color: textPrimaryColor,
                                  ),
                                ),
                                Text(
                                  acc.type.replaceAll('_', ' ').toUpperCase(),
                                  style: TextStyle(
                                    fontSize: 11.5,
                                    fontWeight: FontWeight.w600,
                                    color: AppColors.textHint(isDark),
                                  ),
                                ),
                              ],
                            ),
                          ),
                          Text(
                            CurrencyFormatter.format(acc.balance, symbol: currency),
                            style: AppTypography.amount(
                              fontSize: 15.5,
                              color: textPrimaryColor,
                            ),
                          ),
                          const SizedBox(width: 4),
                          Icon(Icons.chevron_right_rounded, size: 18, color: AppColors.textHint(isDark)),
                        ],
                      ),
                    ),
                  ),
                );
              },
            ),
        ],
      ),
    );
  }
}
