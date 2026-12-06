import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import '../models/user_profile_model.dart';
import '../providers/auth_provider.dart';
import 'anchored_dropdown_field.dart';

/// Shared category dropdown + "+ / Edit Categories" trigger used in Add/Edit Transaction sheets.
class CategorySelectorField extends StatelessWidget {
  final String type; // 'income' | 'expense'
  final String selectedCategory;
  final List<String> categories;
  final Color dropdownBg;
  final Color inputBg;
  final Color inputBorder;
  final Color textPrimary;
  final ValueChanged<String> onCategorySelected;
  final void Function(String oldName, String newName)? onCategoryRenamed;
  final void Function(String addedName)? onCategoryAdded;

  const CategorySelectorField({
    super.key,
    required this.type,
    required this.selectedCategory,
    required this.categories,
    required this.dropdownBg,
    required this.inputBg,
    required this.inputBorder,
    required this.textPrimary,
    required this.onCategorySelected,
    this.onCategoryRenamed,
    this.onCategoryAdded,
  });

  void _openManager(BuildContext context) {
    CategoryManagerDialog.show(
      context: context,
      type: type,
      currentSelection: selectedCategory,
      onSelected: onCategorySelected,
      onRenamed: onCategoryRenamed,
      onAdded: onCategoryAdded,
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveValue =
        categories.contains(selectedCategory) ? selectedCategory : categories.first;

    return Row(
      children: [
        Expanded(
          child: AnchoredDropdownField<String>(
            value: effectiveValue,
            dropdownColor: dropdownBg,
            style: TextStyle(color: textPrimary, fontSize: 14),
            decoration: InputDecoration(
              labelText: 'Category',
              filled: true,
              fillColor: inputBg,
            ),
            items: [
              ...categories.map((cat) {
                return AnchoredDropdownOption(
                  value: cat,
                  child: Text(cat, style: TextStyle(color: textPrimary)),
                );
              }),
              const AnchoredDropdownOption(
                value: '__manage_categories__',
                child: Row(
                  children: [
                    Icon(Icons.tune_rounded, size: 16, color: AppColors.primaryIndigo),
                    SizedBox(width: 8),
                    Text(
                      'Add / Edit Categories...',
                      style: TextStyle(
                        color: AppColors.primaryIndigo,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            onChanged: (val) {
              if (val == '__manage_categories__') {
                _openManager(context);
              } else if (val != null) {
                onCategorySelected(val);
              }
            },
          ),
        ),
        const SizedBox(width: 8),
        Container(
          height: 52,
          width: 52,
          decoration: BoxDecoration(
            color: inputBg,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: inputBorder),
          ),
          child: IconButton(
            onPressed: () => _openManager(context),
            icon: const Icon(
              Icons.add_rounded,
              color: AppColors.primaryIndigo,
              size: 24,
            ),
            tooltip: 'Add or Edit Categories',
          ),
        ),
      ],
    );
  }
}

/// Popup dialog allowing the user to add new categories or rename existing ones
/// for either 'income' or 'expense'. Renaming propagates across matching transactions.
class CategoryManagerDialog extends StatefulWidget {
  final String type; // 'income' | 'expense'
  final String currentSelection;
  final ValueChanged<String> onSelected;
  final void Function(String oldName, String newName)? onRenamed;
  final void Function(String addedName)? onAdded;

  const CategoryManagerDialog({
    super.key,
    required this.type,
    required this.currentSelection,
    required this.onSelected,
    this.onRenamed,
    this.onAdded,
  });

  static Future<void> show({
    required BuildContext context,
    required String type,
    required String currentSelection,
    required ValueChanged<String> onSelected,
    void Function(String oldName, String newName)? onRenamed,
    void Function(String addedName)? onAdded,
  }) {
    return showDialog<void>(
      context: context,
      useRootNavigator: false,
      builder: (_) => CategoryManagerDialog(
        type: type,
        currentSelection: currentSelection,
        onSelected: onSelected,
        onRenamed: onRenamed,
        onAdded: onAdded,
      ),
    );
  }

  @override
  State<CategoryManagerDialog> createState() => _CategoryManagerDialogState();
}

class _CategoryManagerDialogState extends State<CategoryManagerDialog> {
  final TextEditingController _newController = TextEditingController();
  TextEditingController? _editController;
  String? _editingCategory;
  bool _isAdding = false;
  bool _isSavingEdit = false;
  String? _error;
  String? _successMsg;

  @override
  void dispose() {
    _newController.dispose();
    _editController?.dispose();
    super.dispose();
  }

  Future<void> _handleAdd() async {
    final text = _newController.text.trim();
    if (text.isEmpty) {
      setState(() => _error = 'Please enter a category name');
      return;
    }

    final auth = context.read<AuthProvider>();
    final existing = UserProfileModel.getCategoriesForType(
      widget.type,
      auth.userProfile,
    );
    final dup = existing.where((c) => c.toLowerCase() == text.toLowerCase());
    if (dup.isNotEmpty) {
      widget.onSelected(dup.first);
      if (mounted) Navigator.of(context).pop();
      return;
    }

    setState(() {
      _isAdding = true;
      _error = null;
      _successMsg = null;
    });

    try {
      await auth.addCustomCategory(text, widget.type);
      widget.onAdded?.call(text);
      widget.onSelected(text);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isAdding = false;
        });
      }
    }
  }

  void _startEdit(String cat) {
    _editController?.dispose();
    _editController = TextEditingController(text: cat);
    setState(() {
      _editingCategory = cat;
      _error = null;
      _successMsg = null;
    });
  }

  void _cancelEdit() {
    setState(() {
      _editingCategory = null;
      _error = null;
    });
  }

  Future<void> _saveEdit(String oldName) async {
    final newName = _editController?.text.trim() ?? '';
    if (newName.isEmpty) {
      setState(() => _error = 'Category name cannot be empty');
      return;
    }
    if (newName == oldName) {
      _cancelEdit();
      return;
    }

    setState(() {
      _isSavingEdit = true;
      _error = null;
      _successMsg = null;
    });

    try {
      final count = await context.read<AuthProvider>().renameCategory(
            type: widget.type,
            oldCategory: oldName,
            newCategory: newName,
          );
      widget.onRenamed?.call(oldName, newName);
      if (mounted) {
        setState(() {
          _editingCategory = null;
          _isSavingEdit = false;
          _successMsg = count > 0
              ? 'Updated "$oldName" → "$newName" ($count transaction${count == 1 ? '' : 's'} synced)'
              : 'Updated "$oldName" → "$newName"';
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isSavingEdit = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final auth = context.watch<AuthProvider>();
    final categories = UserProfileModel.getCategoriesForType(
      widget.type,
      auth.userProfile,
    );
    final defaultList = widget.type == 'income'
        ? AppConstants.incomeCategories
        : AppConstants.expenseCategories;

    final dialogBg = isDark ? const Color(0xFF1E293B) : Colors.white;
    final fieldBg = isDark ? const Color(0xFF0F172A) : const Color(0xFFF8FAFC);
    final borderCol = isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final textMuted = isDark ? const Color(0xFF94A3B8) : Colors.grey.shade600;

    return AlertDialog(
      backgroundColor: dialogBg,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      titlePadding: const EdgeInsets.fromLTRB(20, 20, 20, 6),
      contentPadding: const EdgeInsets.fromLTRB(20, 6, 20, 12),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
      title: Text(
        '${widget.type == 'income' ? 'Income' : 'Expense'} Categories',
        style: TextStyle(
          fontSize: 17,
          fontWeight: FontWeight.bold,
          color: textPrimary,
        ),
      ),
      content: SizedBox(
        width: double.maxFinite,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(
              'Add a new category or tap the edit icon to rename an existing one across all transactions.',
              style: TextStyle(fontSize: 12, color: textMuted),
            ),
            const SizedBox(height: 12),

            if (_error != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.expenseRed.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.expenseRed.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _error!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.expenseRed,
                    fontWeight: FontWeight.w500,
                  ),
                ),
              ),

            if (_successMsg != null)
              Container(
                margin: const EdgeInsets.only(bottom: 10),
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                decoration: BoxDecoration(
                  color: AppColors.incomeGreen.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(
                    color: AppColors.incomeGreen.withValues(alpha: 0.35),
                  ),
                ),
                child: Text(
                  _successMsg!,
                  style: const TextStyle(
                    fontSize: 12,
                    color: AppColors.incomeGreen,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),

            // ── Add New Category Row ──
            Row(
              children: [
                Expanded(
                  child: TextField(
                    controller: _newController,
                    textInputAction: TextInputAction.done,
                    onSubmitted: (_) => _isAdding ? null : _handleAdd(),
                    style: TextStyle(color: textPrimary, fontSize: 14),
                    decoration: InputDecoration(
                      hintText: 'Add new category...',
                      hintStyle: TextStyle(color: textMuted, fontSize: 13),
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 11,
                      ),
                      filled: true,
                      fillColor: fieldBg,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderCol),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(12),
                        borderSide: BorderSide(color: borderCol),
                      ),
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                SizedBox(
                  height: 42,
                  child: ElevatedButton(
                    onPressed: _isAdding ? null : _handleAdd,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primaryIndigo,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    child: _isAdding
                        ? const SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Text(
                            'Add',
                            style: TextStyle(fontWeight: FontWeight.w600),
                          ),
                  ),
                ),
              ],
            ),

            const SizedBox(height: 14),
            Text(
              'EXISTING CATEGORIES',
              style: TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w700,
                letterSpacing: 0.6,
                color: textMuted,
              ),
            ),
            const SizedBox(height: 6),

            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 240),
              child: ListView.separated(
                shrinkWrap: true,
                itemCount: categories.length,
                separatorBuilder: (_, _) => Divider(
                  height: 1,
                  color: borderCol.withValues(alpha: 0.5),
                ),
                itemBuilder: (_, index) {
                  final cat = categories[index];
                  final isEditing = _editingCategory == cat;
                  final isSelected = cat == widget.currentSelection;
                  final isCustom = !defaultList.contains(cat);

                  if (isEditing) {
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Row(
                        children: [
                          Expanded(
                            child: TextField(
                              controller: _editController,
                              autofocus: true,
                              textInputAction: TextInputAction.done,
                              onSubmitted: (_) =>
                                  _isSavingEdit ? null : _saveEdit(cat),
                              style: TextStyle(color: textPrimary, fontSize: 14),
                              decoration: InputDecoration(
                                isDense: true,
                                contentPadding: const EdgeInsets.symmetric(
                                  horizontal: 10,
                                  vertical: 9,
                                ),
                                filled: true,
                                fillColor: fieldBg,
                                border: OutlineInputBorder(
                                  borderRadius: BorderRadius.circular(10),
                                  borderSide: const BorderSide(
                                    color: AppColors.primaryIndigo,
                                  ),
                                ),
                              ),
                            ),
                          ),
                          const SizedBox(width: 4),
                          _isSavingEdit
                              ? const Padding(
                                  padding: EdgeInsets.all(8),
                                  child: SizedBox(
                                    width: 18,
                                    height: 18,
                                    child: CircularProgressIndicator(
                                      strokeWidth: 2,
                                      color: AppColors.incomeGreen,
                                    ),
                                  ),
                                )
                              : IconButton(
                                  icon: const Icon(
                                    Icons.check_rounded,
                                    color: AppColors.incomeGreen,
                                    size: 20,
                                  ),
                                  tooltip: 'Save category name',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () => _saveEdit(cat),
                                ),
                          IconButton(
                            icon: Icon(
                              Icons.close_rounded,
                              color: textMuted,
                              size: 20,
                            ),
                            tooltip: 'Cancel',
                            visualDensity: VisualDensity.compact,
                            onPressed: _isSavingEdit ? null : _cancelEdit,
                          ),
                        ],
                      ),
                    );
                  }

                  return InkWell(
                    borderRadius: BorderRadius.circular(10),
                    onTap: () {
                      widget.onSelected(cat);
                      Navigator.of(context).pop();
                    },
                    child: Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 6,
                        vertical: 4,
                      ),
                      child: Row(
                        children: [
                          Expanded(
                            child: Row(
                              children: [
                                Flexible(
                                  child: Text(
                                    cat,
                                    style: TextStyle(
                                      fontSize: 14,
                                      fontWeight: isSelected
                                          ? FontWeight.w700
                                          : FontWeight.w500,
                                      color: isSelected
                                          ? AppColors.primaryIndigo
                                          : textPrimary,
                                    ),
                                    overflow: TextOverflow.ellipsis,
                                  ),
                                ),
                                if (isCustom) ...[
                                  const SizedBox(width: 6),
                                  Container(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 6,
                                      vertical: 2,
                                    ),
                                    decoration: BoxDecoration(
                                      color: AppColors.primaryIndigo
                                          .withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(6),
                                    ),
                                    child: const Text(
                                      'Custom',
                                      style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: AppColors.primaryIndigo,
                                      ),
                                    ),
                                  ),
                                ],
                              ],
                            ),
                          ),
                          IconButton(
                            icon: Icon(
                              Icons.edit_outlined,
                              size: 18,
                              color: AppColors.primaryIndigo,
                            ),
                            tooltip: 'Edit "$cat"',
                            visualDensity: VisualDensity.compact,
                            onPressed: () => _startEdit(cat),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: const Text(
            'Done',
            style: TextStyle(fontWeight: FontWeight.w600),
          ),
        ),
      ],
    );
  }
}
