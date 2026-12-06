import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/constants/app_constants.dart';
import 'anchored_dropdown_field.dart';
import 'swipe_dismiss_bottom_sheet.dart';

class EditProfileSheet extends StatefulWidget {
  final String initialDisplayName;
  final String email;
  final String initialPhone;
  final String initialCurrency;
  final Future<void> Function({
    required String displayName,
    required String phone,
    required String currency,
  }) onSave;

  const EditProfileSheet({
    super.key,
    required this.initialDisplayName,
    required this.email,
    required this.initialPhone,
    required this.initialCurrency,
    required this.onSave,
  });

  static void show({
    required BuildContext context,
    required String initialDisplayName,
    required String email,
    required String initialPhone,
    required String initialCurrency,
    required Future<void> Function({
      required String displayName,
      required String phone,
      required String currency,
    }) onSave,
  }) {
    SwipeDismissBottomSheet.show(
      context: context,
      title: 'Edit Profile',
      subtitle: 'Update your display name, phone number, and currency',
      leading: Container(
        width: 44,
        height: 44,
        decoration: BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.circular(14),
        ),
        child: const Icon(
          Icons.person_rounded,
          color: Colors.white,
          size: 22,
        ),
      ),
      child: EditProfileSheet(
        initialDisplayName: initialDisplayName,
        email: email,
        initialPhone: initialPhone,
        initialCurrency: initialCurrency,
        onSave: onSave,
      ),
    );
  }

  @override
  State<EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<EditProfileSheet> {
  late TextEditingController _nameController;
  late TextEditingController _phoneController;
  late String _selectedCurrency;
  bool _isLoading = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController(text: widget.initialDisplayName);
    _phoneController = TextEditingController(text: widget.initialPhone);
    final hasCurrency = AppConstants.currencyOptions.any(
      (c) => c['code'] == widget.initialCurrency,
    );
    _selectedCurrency = hasCurrency ? widget.initialCurrency : 'INR';
  }

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _handleSubmit() async {
    setState(() => _error = null);

    final name = _nameController.text.trim();
    final phone = _phoneController.text.trim();

    if (name.isEmpty) {
      setState(() => _error = 'Display name is required');
      return;
    }

    if (phone.isNotEmpty && !phone.startsWith('+')) {
      setState(
        () => _error = 'Phone must include country code (e.g. +91...)',
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      await widget.onSave(
        displayName: name,
        phone: phone,
        currency: _selectedCurrency,
      );
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = e.toString().replaceAll('Exception: ', '');
          _isLoading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textColor = isDark ? Colors.white : AppColors.textPrimary;
    final mutedColor = isDark ? const Color(0xFF94A3B8) : AppColors.textSecondary;
    final inputBg = isDark ? const Color(0xFF1E293B) : Colors.grey.shade100;
    final borderColor = isDark ? const Color(0xFF334155) : Colors.grey.shade300;
    final sheetBg = isDark ? const Color(0xFF0F172A) : Colors.white;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_error != null)
          Container(
            padding: const EdgeInsets.all(12),
            margin: const EdgeInsets.only(bottom: 16),
            decoration: BoxDecoration(
              color: AppColors.expenseRed.withValues(alpha: 0.1),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: AppColors.expenseRed.withValues(alpha: 0.3),
              ),
            ),
            child: Row(
              children: [
                const Icon(
                  Icons.error_outline,
                  color: AppColors.expenseRed,
                  size: 20,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    _error!,
                    style: const TextStyle(
                      color: AppColors.expenseRed,
                      fontSize: 13,
                    ),
                  ),
                ),
              ],
            ),
          ),

        // Full Name
        TextField(
          controller: _nameController,
          textInputAction: TextInputAction.next,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          decoration: InputDecoration(
            labelText: 'Full Name',
            labelStyle: TextStyle(color: mutedColor),
            prefixIcon: const Icon(Icons.person_outline, size: 20),
            filled: true,
            fillColor: inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Email (Read-only)
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
          decoration: BoxDecoration(
            color: inputBg.withValues(alpha: 0.7),
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: borderColor),
          ),
          child: Row(
            children: [
              Icon(Icons.email_outlined, size: 20, color: mutedColor),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Email',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      widget.email.isNotEmpty ? widget.email : 'Not available',
                      style: TextStyle(
                        fontSize: 14,
                        fontWeight: FontWeight.w600,
                        color: mutedColor,
                      ),
                    ),
                  ],
                ),
              ),
              Icon(Icons.lock_outline_rounded, size: 16, color: mutedColor),
            ],
          ),
        ),
        const SizedBox(height: 14),

        // Phone Number
        TextField(
          controller: _phoneController,
          keyboardType: TextInputType.phone,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          decoration: InputDecoration(
            labelText: 'Phone Number',
            hintText: '+919876543210',
            labelStyle: TextStyle(color: mutedColor),
            prefixIcon: const Icon(Icons.phone_outlined, size: 20),
            filled: true,
            fillColor: inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
        ),
        const SizedBox(height: 14),

        // Preferred Currency
        AnchoredDropdownField<String>(
          value: _selectedCurrency,
          dropdownColor: sheetBg,
          style: TextStyle(
            fontSize: 15,
            fontWeight: FontWeight.w600,
            color: textColor,
          ),
          decoration: InputDecoration(
            labelText: 'Preferred Currency',
            labelStyle: TextStyle(color: mutedColor),
            prefixIcon: const Icon(Icons.monetization_on_outlined, size: 20),
            filled: true,
            fillColor: inputBg,
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(14),
              borderSide: BorderSide(color: borderColor),
            ),
          ),
          items: AppConstants.currencyOptions.map((c) {
            return AnchoredDropdownOption(
              value: c['code']!,
              child: Text('${c['label']} (${c['symbol']})'),
            );
          }).toList(),
          onChanged: (val) {
            if (val != null) {
              setState(() => _selectedCurrency = val);
            }
          },
        ),
        const SizedBox(height: 24),

        // Action buttons
        Row(
          children: [
            Expanded(
              child: OutlinedButton(
                onPressed: _isLoading ? null : () => Navigator.of(context).pop(),
                style: OutlinedButton.styleFrom(
                  foregroundColor: mutedColor,
                  side: BorderSide(color: borderColor),
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
                child: const Text(
                  'Cancel',
                  style: TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              flex: 2,
              child: ElevatedButton.icon(
                onPressed: _isLoading ? null : _handleSubmit,
                icon: _isLoading
                    ? const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                          color: Colors.white,
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.check_rounded, size: 18),
                label: Text(_isLoading ? 'Saving...' : 'Save Changes'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primaryPurple,
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 14),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
