import 'package:flutter/material.dart';
import '../models/transaction_model.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';

class TransactionTile extends StatelessWidget {
  final TransactionModel transaction;
  final String fromAccountName;
  final String? toAccountName;
  final String currencySymbol;
  final String? currency;
  final VoidCallback? onEdit;
  final VoidCallback? onDelete;
  final VoidCallback? onTap;

  const TransactionTile({
    super.key,
    required this.transaction,
    this.fromAccountName = '',
    this.toAccountName,
    this.currencySymbol = '₹',
    this.currency,
    this.onEdit,
    this.onDelete,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveSymbol = currency ?? currencySymbol;
    final isIncome = transaction.type == 'income';
    final isExpense = transaction.type == 'expense';
    final isTransfer = transaction.type == 'transfer';

    final Color badgeColor = isIncome
        ? AppColors.incomeTint(isDark)
        : isExpense
            ? AppColors.expenseTint(isDark)
            : AppColors.transferTint(isDark);

    final Color iconColor = isIncome
        ? AppColors.income(isDark)
        : isExpense
            ? AppColors.expense(isDark)
            : AppColors.transfer(isDark);

    final IconData iconData = isIncome
        ? Icons.arrow_outward_rounded
        : isExpense
            ? Icons.arrow_downward_rounded
            : Icons.swap_horiz_rounded;

    final effectiveFrom = fromAccountName.isNotEmpty
        ? fromAccountName
        : (transaction.fromAccountName.isNotEmpty
            ? transaction.fromAccountName
            : 'Account');

    final cardBg = AppColors.surface(isDark);
    final cardBorder = AppColors.border(isDark);
    final titleColor = AppColors.textMain(isDark);
    final subtitleColor = AppColors.textSub(isDark);
    final hintColor = AppColors.textHint(isDark);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.025),
            blurRadius: 8,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: onTap ?? onEdit,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
            child: Row(
              children: [
                // Category Icon Badge
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(
                    color: badgeColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(iconData, color: iconColor, size: 20),
                ),
                const SizedBox(width: 12),

                // Details (Category, Date, Transfer path / Account)
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Text(
                              transaction.category.isNotEmpty
                                  ? transaction.category
                                  : (isTransfer ? 'Transfer' : 'General'),
                              style: AppTypography.body(
                                fontSize: 14.5,
                                fontWeight: FontWeight.w600,
                                color: titleColor,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 6,
                              vertical: 2,
                            ),
                            decoration: BoxDecoration(
                              color: badgeColor,
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              transaction.type.toUpperCase(),
                              style: TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w700,
                                letterSpacing: 0.3,
                                color: iconColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 3),
                      Row(
                        children: [
                          Text(
                            DateFormatter.formatTime(transaction.effectiveTime),
                            style: TextStyle(
                              fontSize: 12,
                              color: subtitleColor,
                            ),
                          ),
                          const SizedBox(width: 6),
                          Text('•',
                              style: TextStyle(
                                  fontSize: 11, color: subtitleColor)),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              isTransfer && toAccountName != null && toAccountName!.isNotEmpty
                                    ? '$effectiveFrom → $toAccountName'
                                    : effectiveFrom,
                              style: TextStyle(
                                fontSize: 12,
                                color: subtitleColor,
                                fontWeight: FontWeight.w500,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                      if (transaction.description.isNotEmpty) ...[
                        const SizedBox(height: 2),
                        Text(
                          transaction.description,
                          style: TextStyle(
                            fontSize: 12.5,
                            color: hintColor,
                          ),
                          overflow: TextOverflow.ellipsis,
                        ),
                      ],
                    ],
                  ),
                ),
                const SizedBox(width: 8),

                // Prominent Tabular Amount & Clean Chevron
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      '${isIncome ? '+' : isExpense ? '−' : ''}${CurrencyFormatter.format(transaction.amount, symbol: effectiveSymbol)}',
                      style: AppTypography.amount(
                        fontSize: 15.5,
                        color: iconColor,
                      ),
                    ),
                    const SizedBox(width: 4),
                    Icon(
                      Icons.chevron_right_rounded,
                      size: 20,
                      color: hintColor,
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
