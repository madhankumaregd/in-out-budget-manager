import 'package:flutter/material.dart';
import '../models/account_model.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_typography.dart';
import '../core/utils/currency_formatter.dart';
import '../core/utils/date_formatter.dart';
import 'anchored_dropdown_field.dart';
import 'swipe_dismiss_bottom_sheet.dart';

typedef SplitTransferEntry = ({String fromAccountId, double amount});

typedef SplitTransferCallback = Future<void> Function({
  required List<SplitTransferEntry> splits,
  required String toAccountId,
  required DateTime date,
  required String description,
});

class _SplitRow {
  final Object keyToken = Object();
  String? fromAccountId;
  final TextEditingController controller;

  _SplitRow({this.fromAccountId, String initialAmount = ''})
      : controller = TextEditingController(text: initialAmount);
}

class TransferSheet extends StatefulWidget {
  final List<AccountModel> accounts;
  final String currencySymbol;
  final Function({
    required String type,
    required double amount,
    required String category,
    required String fromAccountId,
    required String toAccountId,
    required DateTime date,
    required String description,
  }) onSave;
  final SplitTransferCallback? onSplitSave;

  const TransferSheet({
    super.key,
    required this.accounts,
    this.currencySymbol = '₹',
    required this.onSave,
    this.onSplitSave,
  });

  static void show({
    required BuildContext context,
    required List<AccountModel> accounts,
    String currencySymbol = '₹',
    required Function({
      required String type,
      required double amount,
      required String category,
      required String fromAccountId,
      required String toAccountId,
      required DateTime date,
      required String description,
    }) onSave,
    SplitTransferCallback? onSplitSave,
  }) {
    SwipeDismissBottomSheet.show(
      context: context,
      title: 'Transfer Funds',
      subtitle: 'Move money from one or multiple accounts',
      child: TransferSheet(
        accounts: accounts,
        currencySymbol: currencySymbol,
        onSave: onSave,
        onSplitSave: onSplitSave,
      ),
    );
  }

  @override
  State<TransferSheet> createState() => _TransferSheetState();
}

class _TransferSheetState extends State<TransferSheet> {
  bool _isSplitMode = false;
  String? _fromAccountId;
  String? _toAccountId;
  DateTime _date = DateTime.now();

  final TextEditingController _amountController = TextEditingController();
  final TextEditingController _descriptionController = TextEditingController();
  final List<_SplitRow> _splits = [];

  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    if (widget.accounts.length >= 2) {
      _fromAccountId = widget.accounts[0].id;
      _toAccountId = widget.accounts[1].id;
      _splits.add(_SplitRow(fromAccountId: widget.accounts[0].id));
    } else if (widget.accounts.isNotEmpty) {
      _fromAccountId = widget.accounts[0].id;
      _splits.add(_SplitRow(fromAccountId: widget.accounts[0].id));
    }
  }

  @override
  void dispose() {
    _amountController.dispose();
    _descriptionController.dispose();
    for (final row in _splits) {
      row.controller.dispose();
    }
    super.dispose();
  }

  AccountModel? _findAccount(String? id) {
    if (id == null) return null;
    for (final acc in widget.accounts) {
      if (acc.id == id) return acc;
    }
    return null;
  }

  double get _totalSplitAmount {
    double sum = 0;
    for (final row in _splits) {
      final parsed = double.tryParse(row.controller.text.trim());
      if (parsed != null && parsed > 0) {
        sum += parsed;
      }
    }
    return sum;
  }

  String? _nextSuggestedSourceId() {
    final used = _splits.map((s) => s.fromAccountId).toSet();
    for (final acc in widget.accounts) {
      if (acc.id != _toAccountId && !used.contains(acc.id)) {
        return acc.id;
      }
    }
    for (final acc in widget.accounts) {
      if (acc.id != _toAccountId) {
        return acc.id;
      }
    }
    return null;
  }

  void _addSplitRow() {
    setState(() {
      _error = null;
      _splits.add(_SplitRow(fromAccountId: _nextSuggestedSourceId()));
    });
  }

  void _removeSplitRow(int index) {
    if (_splits.length <= 1) return;
    final removed = _splits[index];
    setState(() {
      _error = null;
      _splits.removeAt(index);
    });
    WidgetsBinding.instance.addPostFrameCallback((_) {
      removed.controller.dispose();
    });
  }

  void _toggleMode(bool splitMode) {
    if (_isSplitMode == splitMode) return;
    setState(() {
      _isSplitMode = splitMode;
      _error = null;
      if (_isSplitMode && _splits.isEmpty) {
        _splits.add(_SplitRow(fromAccountId: _nextSuggestedSourceId()));
      }
    });
  }

  Future<void> _handleSubmit() async {
    setState(() => _error = null);

    if (_isSplitMode) {
      await _submitSplitTransfer();
    } else {
      await _submitSingleTransfer();
    }
  }

  Future<void> _submitSingleTransfer() async {
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Please enter a valid amount greater than 0');
      return;
    }

    if (_fromAccountId == null || _toAccountId == null) {
      setState(
        () => _error = 'Please select both source and destination accounts',
      );
      return;
    }

    if (_fromAccountId == _toAccountId) {
      setState(
        () => _error = 'Source and destination accounts must be different',
      );
      return;
    }

    final fromAcc = _findAccount(_fromAccountId);
    if (fromAcc != null && fromAcc.balance < amount) {
      setState(
        () => _error =
            'Insufficient balance in "${fromAcc.name}" (${widget.currencySymbol}${fromAcc.balance.toStringAsFixed(2)} available).',
      );
      return;
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _isLoading = true);
    try {
      await widget.onSave(
        type: 'transfer',
        amount: amount,
        category: 'Transfer',
        fromAccountId: _fromAccountId!,
        toAccountId: _toAccountId!,
        date: _date,
        description: _descriptionController.text.trim(),
      );
      if (mounted) Navigator.of(context).pop();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Transfer completed'),
          backgroundColor: AppColors.transferBlue,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  Future<void> _submitSplitTransfer() async {
    if (_toAccountId == null) {
      setState(() => _error = 'Please select a destination account');
      return;
    }

    final parsedSplits = <SplitTransferEntry>[];
    final requestedBySource = <String, double>{};

    for (final row in _splits) {
      if (row.fromAccountId == null || row.fromAccountId!.isEmpty) {
        setState(() => _error = 'Please select a source account for every split');
        return;
      }
      if (row.fromAccountId == _toAccountId) {
        setState(
          () => _error = 'Source account cannot be the same as destination',
        );
        return;
      }
      final amt = double.tryParse(row.controller.text.trim());
      if (amt == null || amt <= 0) {
        setState(
          () => _error = 'Please enter a valid positive amount for each split',
        );
        return;
      }
      parsedSplits.add((fromAccountId: row.fromAccountId!, amount: amt));
      requestedBySource[row.fromAccountId!] =
          (requestedBySource[row.fromAccountId!] ?? 0) + amt;
    }

    for (final entry in requestedBySource.entries) {
      final acc = _findAccount(entry.key);
      if (acc != null && acc.balance < entry.value) {
        setState(
          () => _error =
              'Insufficient balance in "${acc.name}" (needs ${widget.currencySymbol}${entry.value.toStringAsFixed(2)}, has ${widget.currencySymbol}${acc.balance.toStringAsFixed(2)}).',
        );
        return;
      }
    }

    final messenger = ScaffoldMessenger.maybeOf(context);
    setState(() => _isLoading = true);
    try {
      final note = _descriptionController.text.trim();
      if (widget.onSplitSave != null) {
        await widget.onSplitSave!(
          splits: parsedSplits,
          toAccountId: _toAccountId!,
          date: _date,
          description: note,
        );
      } else {
        for (final split in parsedSplits) {
          await widget.onSave(
            type: 'transfer',
            amount: split.amount,
            category: 'Transfer (Split)',
            fromAccountId: split.fromAccountId,
            toAccountId: _toAccountId!,
            date: _date,
            description: note,
          );
        }
      }
      if (mounted) Navigator.of(context).pop();
      messenger?.showSnackBar(
        const SnackBar(
          content: Text('Split transfer completed'),
          backgroundColor: AppColors.transferBlue,
          duration: Duration(seconds: 2),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString().replaceAll('Exception: ', '');
        _isLoading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    if (widget.accounts.length < 2) {
      return Container(
        padding: const EdgeInsets.symmetric(vertical: 24),
        child: Text(
          'You need at least 2 accounts to make a transfer. Create another account first!',
          textAlign: TextAlign.center,
          style: AppTypography.body(color: AppColors.textSub(isDark)),
        ),
      );
    }

    final textPrimary = AppColors.textMain(isDark);
    final textSub = AppColors.textSub(isDark);
    final inputBg = AppColors.surfaceElevated(isDark);
    final inputBorder = AppColors.inputBorder(isDark);
    final dropdownBg = AppColors.surface(isDark);
    final transferAccent =
        isDark ? AppColors.darkTransferBlue : AppColors.transferBlue;
    final errorColor =
        isDark ? AppColors.darkExpenseRed : AppColors.expenseRed;
    final errorBg = errorColor.withValues(alpha: isDark ? 0.14 : 0.08);
    final errorBorder = errorColor.withValues(alpha: isDark ? 0.36 : 0.25);

    final singleAmount = double.tryParse(_amountController.text.trim()) ?? 0;
    final singleSourceAcc = _findAccount(_fromAccountId);
    final singleInsufficient = singleSourceAcc != null &&
        singleAmount > 0 &&
        singleSourceAcc.balance < singleAmount;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 14),
            decoration: BoxDecoration(
              color: errorBg,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: errorBorder),
            ),
            child: Row(
              children: [
                Icon(Icons.error_outline, color: errorColor, size: 20),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    style: AppTypography.body(
                      fontSize: 13,
                      color: errorColor,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // ── Mode Switcher (Single vs Split) ──
        Container(
          padding: const EdgeInsets.all(4),
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: inputBorder),
          ),
          child: Row(
            children: [
              Expanded(
                child: _ModeTabButton(
                  label: 'Single Account',
                  icon: Icons.swap_horiz_rounded,
                  selected: !_isSplitMode,
                  accent: AppColors.transferBlue,
                  isDark: isDark,
                  onTap: () => _toggleMode(false),
                ),
              ),
              const SizedBox(width: 6),
              Expanded(
                child: _ModeTabButton(
                  label: 'Split (Multiple)',
                  icon: Icons.call_split_rounded,
                  selected: _isSplitMode,
                  accent: AppColors.transferBlue,
                  isDark: isDark,
                  onTap: () => _toggleMode(true),
                ),
              ),
            ],
          ),
        ),

        const SizedBox(height: 16),

        if (!_isSplitMode) ...[
          // ── Single Transfer From ──
          AnchoredDropdownField<String>(
            value: _fromAccountId,
            dropdownColor: dropdownBg,
            style: AppTypography.body(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'From Account',
              filled: true,
              fillColor: inputBg,
            ),
            items: widget.accounts.map((acc) {
              return AnchoredDropdownOption(
                value: acc.id,
                child: Text(
                  '${acc.name} (${widget.currencySymbol}${acc.balance.toStringAsFixed(2)})',
                  style: TextStyle(color: textPrimary),
                ),
              );
            }).toList(),
            onChanged: (val) => setState(() {
              _fromAccountId = val;
              if (_toAccountId == val) {
                _toAccountId = widget.accounts
                    .where((a) => a.id != val)
                    .map((a) => a.id)
                    .firstOrNull;
              }
            }),
          ),

          const SizedBox(height: 14),

          // ── Single Transfer To ──
          AnchoredDropdownField<String>(
            key: ValueKey('transfer_to_${_fromAccountId}_$_toAccountId'),
            value: _toAccountId != _fromAccountId ? _toAccountId : null,
            dropdownColor: dropdownBg,
            style: AppTypography.body(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'To Account',
              filled: true,
              fillColor: inputBg,
            ),
            items: widget.accounts.map((acc) {
              return AnchoredDropdownOption(
                value: acc.id,
                enabled: acc.id != _fromAccountId,
                child: Text(
                  '${acc.name} (${widget.currencySymbol}${acc.balance.toStringAsFixed(2)})',
                  style: TextStyle(
                    color: acc.id != _fromAccountId
                        ? textPrimary
                        : AppColors.textHint(isDark),
                  ),
                ),
              );
            }).toList(),
            onChanged: (val) => setState(() => _toAccountId = val),
          ),

          const SizedBox(height: 14),

          // ── Single Amount ──
          TextField(
            controller: _amountController,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppTypography.kpiNumber(fontSize: 20, color: textPrimary),
            decoration: InputDecoration(
              labelText: 'Transfer Amount (${widget.currencySymbol})',
              prefixText: '${widget.currencySymbol} ',
              filled: true,
              fillColor: inputBg,
              prefixStyle: AppTypography.kpiNumber(
                fontSize: 20,
                color: textPrimary,
              ),
            ),
          ),

          if (singleInsufficient)
            Padding(
              padding: const EdgeInsets.only(top: 6, left: 4),
              child: Text(
                'Insufficient balance (${CurrencyFormatter.format(singleSourceAcc.balance, symbol: widget.currencySymbol)} available)',
                style: AppTypography.caption(color: errorColor),
              ),
            ),
        ] else ...[
          // ── Split Destination Account ──
          AnchoredDropdownField<String>(
            value: _toAccountId,
            dropdownColor: dropdownBg,
            style: AppTypography.body(color: textPrimary),
            decoration: InputDecoration(
              labelText: 'To Account (Destination)',
              filled: true,
              fillColor: inputBg,
            ),
            items: widget.accounts.map((acc) {
              return AnchoredDropdownOption(
                value: acc.id,
                child: Text(
                  '${acc.name} (${widget.currencySymbol}${acc.balance.toStringAsFixed(2)})',
                  style: TextStyle(color: textPrimary),
                ),
              );
            }).toList(),
            onChanged: (val) => setState(() {
              _toAccountId = val;
              for (final row in _splits) {
                if (row.fromAccountId == val) {
                  row.fromAccountId = null;
                }
              }
            }),
          ),

          const SizedBox(height: 16),

          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'From Accounts (Sources)',
                style: AppTypography.body(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w700,
                  color: textPrimary,
                ),
              ),
              Text(
                '${_splits.length} ${_splits.length == 1 ? 'source' : 'sources'}',
                style: AppTypography.caption(color: textSub),
              ),
            ],
          ),

          const SizedBox(height: 10),

          for (int i = 0; i < _splits.length; i++) ...[
            _buildSplitRowCard(
              index: i,
              row: _splits[i],
              isDark: isDark,
              textPrimary: textPrimary,
              inputBg: inputBg,
              inputBorder: inputBorder,
              dropdownBg: dropdownBg,
              errorColor: errorColor,
            ),
            const SizedBox(height: 10),
          ],

          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: _addSplitRow,
              icon: Icon(Icons.add_rounded, size: 18, color: transferAccent),
              label: Text(
                'Add another account',
                style: AppTypography.body(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w600,
                  color: transferAccent,
                ),
              ),
              style: TextButton.styleFrom(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
            ),
          ),

          if (_totalSplitAmount > 0) ...[
            const SizedBox(height: 6),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
              decoration: BoxDecoration(
                color: transferAccent.withValues(alpha: isDark ? 0.14 : 0.08),
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: transferAccent.withValues(alpha: isDark ? 0.35 : 0.22),
                ),
              ),
              child: Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    'Total Split Transfer',
                    style: AppTypography.body(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: transferAccent,
                    ),
                  ),
                  Text(
                    CurrencyFormatter.format(
                      _totalSplitAmount,
                      symbol: widget.currencySymbol,
                    ),
                    style: AppTypography.amount(
                      fontSize: 16,
                      color: transferAccent,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ],

        const SizedBox(height: 14),

        // ── Date Picker ──
        GestureDetector(
          onTap: () async {
            final picked = await showDatePicker(
              context: context,
              initialDate: _date,
              firstDate: DateTime(2020),
              lastDate: DateTime(2030),
              builder: (context, child) {
                return Theme(
                  data: Theme.of(context).copyWith(
                    colorScheme: isDark
                        ? const ColorScheme.dark(
                            primary: AppColors.primaryIndigo,
                            onPrimary: Colors.white,
                            surface: AppColors.darkSurface,
                            onSurface: Colors.white,
                          )
                        : const ColorScheme.light(
                            primary: AppColors.primaryIndigo,
                            onPrimary: Colors.white,
                            surface: Colors.white,
                            onSurface: AppColors.textPrimary,
                          ),
                  ),
                  child: child!,
                );
              },
            );
            if (picked != null) {
              setState(() {
                _date = DateTime(
                  picked.year,
                  picked.month,
                  picked.day,
                  _date.hour,
                  _date.minute,
                  _date.second,
                );
              });
            }
          },
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: inputBg,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: inputBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Text(
                  DateFormatter.formatDate(_date),
                  style: AppTypography.body(color: textPrimary),
                ),
                Icon(
                  Icons.calendar_today_rounded,
                  size: 18,
                  color:
                      isDark ? AppColors.darkAccent : AppColors.primaryIndigo,
                ),
              ],
            ),
          ),
        ),

        const SizedBox(height: 14),

        // ── Description ──
        TextField(
          controller: _descriptionController,
          style: AppTypography.body(color: textPrimary),
          decoration: InputDecoration(
            labelText: 'Note (Optional)',
            hintText: 'e.g. Monthly savings transfer...',
            filled: true,
            fillColor: inputBg,
          ),
        ),

        const SizedBox(height: 22),

        // ── Transfer Button ──
        Container(
          height: 50,
          decoration: BoxDecoration(
            color: AppColors.transferBlue,
            borderRadius: BorderRadius.circular(14),
            boxShadow: [
              BoxShadow(
                color: AppColors.transferBlue.withValues(alpha: 0.28),
                blurRadius: 10,
                offset: const Offset(0, 4),
              ),
            ],
          ),
          child: ElevatedButton(
            onPressed: _isLoading ? null : _handleSubmit,
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.transparent,
              foregroundColor: Colors.white,
              shadowColor: Colors.transparent,
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(14),
              ),
            ),
            child: _isLoading
                ? const SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(
                      color: Colors.white,
                      strokeWidth: 2,
                    ),
                  )
                : Text(
                    _isSplitMode ? 'Execute Split Transfer' : 'Execute Transfer',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
          ),
        ),
      ],
    );
  }

  Widget _buildSplitRowCard({
    required int index,
    required _SplitRow row,
    required bool isDark,
    required Color textPrimary,
    required Color inputBg,
    required Color inputBorder,
    required Color dropdownBg,
    required Color errorColor,
  }) {
    final rowAcc = _findAccount(row.fromAccountId);
    final rowAmt = double.tryParse(row.controller.text.trim()) ?? 0;
    final rowInsufficient =
        rowAcc != null && rowAmt > 0 && rowAcc.balance < rowAmt;

    return Container(
      key: ObjectKey(row.keyToken),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: AppColors.surface(isDark),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: rowInsufficient ? errorColor.withValues(alpha: 0.6) : inputBorder,
        ),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: AnchoredDropdownField<String>(
                  key: ValueKey('split_src_${row.keyToken}_$_toAccountId'),
                  value: row.fromAccountId != _toAccountId
                      ? row.fromAccountId
                      : null,
                  dropdownColor: dropdownBg,
                  style: AppTypography.body(fontSize: 13.5, color: textPrimary),
                  decoration: InputDecoration(
                    labelText: 'Source #${index + 1}',
                    isDense: true,
                    filled: true,
                    fillColor: inputBg,
                  ),
                  items: widget.accounts.map((acc) {
                    return AnchoredDropdownOption(
                      value: acc.id,
                      enabled: acc.id != _toAccountId,
                      child: Text(
                        '${acc.name} (${widget.currencySymbol}${acc.balance.toStringAsFixed(2)})',
                        style: TextStyle(
                          color: acc.id != _toAccountId
                              ? textPrimary
                              : AppColors.textHint(isDark),
                        ),
                      ),
                    );
                  }).toList(),
                  onChanged: (val) => setState(() => row.fromAccountId = val),
                ),
              ),
              if (_splits.length > 1) ...[
                const SizedBox(width: 6),
                IconButton(
                  tooltip: 'Remove source row',
                  onPressed: () => _removeSplitRow(index),
                  icon: Icon(
                    Icons.delete_outline_rounded,
                    color: errorColor,
                    size: 20,
                  ),
                  visualDensity: VisualDensity.compact,
                ),
              ],
            ],
          ),
          const SizedBox(height: 10),
          TextField(
            key: ValueKey('split_amt_${row.keyToken}'),
            controller: row.controller,
            onChanged: (_) => setState(() {}),
            keyboardType: const TextInputType.numberWithOptions(decimal: true),
            style: AppTypography.amount(fontSize: 16, color: textPrimary),
            decoration: InputDecoration(
              labelText: 'Amount (${widget.currencySymbol})',
              isDense: true,
              prefixText: '${widget.currencySymbol} ',
              filled: true,
              fillColor: inputBg,
            ),
          ),
          if (rowInsufficient)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'Insufficient balance (${CurrencyFormatter.format(rowAcc.balance, symbol: widget.currencySymbol)} available)',
                style: AppTypography.caption(color: errorColor),
              ),
            ),
        ],
      ),
    );
  }
}

class _ModeTabButton extends StatelessWidget {
  final String label;
  final IconData icon;
  final bool selected;
  final Color accent;
  final bool isDark;
  final VoidCallback onTap;

  const _ModeTabButton({
    required this.label,
    required this.icon,
    required this.selected,
    required this.accent,
    required this.isDark,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(vertical: 10, horizontal: 8),
        decoration: BoxDecoration(
          color: selected ? accent : Colors.transparent,
          borderRadius: BorderRadius.circular(10),
        ),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Icon(
              icon,
              size: 16,
              color: selected ? Colors.white : AppColors.textSub(isDark),
            ),
            const SizedBox(width: 6),
            Flexible(
              child: Text(
                label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: 12.5,
                  fontWeight: FontWeight.w600,
                  color: selected ? Colors.white : AppColors.textSub(isDark),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
