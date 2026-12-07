import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/constants/app_colors.dart';
import '../../core/theme/app_typography.dart';
import '../../core/utils/currency_formatter.dart';
import '../../models/account_model.dart';
import '../../providers/app_lock_provider.dart';
import '../../providers/auth_provider.dart';
import '../../providers/budget_provider.dart';
import '../../providers/theme_provider.dart';
import '../../widgets/account_detail_sheet.dart';
import '../../widgets/add_account_sheet.dart';
import '../../widgets/edit_account_sheet.dart';
import '../../widgets/edit_profile_sheet.dart';
import '../../widgets/confirm_dialog.dart';
import '../../widgets/circular_theme_explosion.dart';

class AccountsScreen extends StatelessWidget {
  const AccountsScreen({super.key});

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
        _showEditAccount(context, account);
      },
      onDelete: () async {
        try {
          await budget.deleteAccount(account.id);
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('Account deleted'),
                backgroundColor: AppColors.incomeGreen,
                duration: Duration(seconds: 2),
              ),
            );
          }
        } catch (e) {
          if (context.mounted) {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('Failed to delete account: $e'),
                backgroundColor: AppColors.expenseRed,
              ),
            );
          }
        }
      },
    );
  }

  void _showEditAccount(BuildContext context, AccountModel account) {
    final budget = context.read<BudgetProvider>();
    final currency = context.read<AuthProvider>().currencySymbol;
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
  }

  void _showAddAccount(BuildContext context) {
    final budget = context.read<BudgetProvider>();
    final currency = context.read<AuthProvider>().currencySymbol;
    AddAccountSheet.show(
      context: context,
      currencySymbol: currency,
      onSave: (name, type, balance) async {
        await budget.addAccount(
          name: name,
          type: type,
          initialBalance: balance,
        );
      },
    );
  }

  void _showEditProfilePopup(BuildContext context, AuthProvider auth) {
    final profile = auth.userProfile;
    EditProfileSheet.show(
      context: context,
      initialDisplayName: profile?.displayName ?? '',
      email: profile?.email ?? auth.currentUser?.email ?? '',
      initialPhone: profile?.phone ?? '',
      initialCurrency: profile?.currency ?? 'INR',
      onSave: ({
        required displayName,
        required phone,
        required currency,
      }) async {
        final ok = await auth.updateProfile(
          displayName: displayName,
          currency: currency,
          phone: phone,
        );
        if (!ok) {
          throw Exception(auth.errorMessage ?? 'Failed to update profile');
        }
        if (context.mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Profile updated successfully!'),
              backgroundColor: AppColors.incomeGreen,
            ),
          );
        }
      },
    );
  }

  void _confirmLogout(BuildContext context) {
    showDialog(
      context: context,
      useRootNavigator: false,
      builder: (ctx) => ConfirmDialog(
        title: 'Sign Out?',
        message: 'Are you sure you want to end your current session?',
        confirmLabel: 'Sign Out',
        isDestructive: true,
        onConfirm: () async {
          await context.read<AuthProvider>().signOut();
          if (!context.mounted) return;
          Navigator.of(context, rootNavigator: true)
              .pushNamedAndRemoveUntil('/auth', (_) => false);
        },
      ),
    );
  }

  IconData _getAccountIcon(String type) {
    switch (type.toLowerCase()) {
      case 'bank':
        return Icons.account_balance_rounded;
      case 'credit_card':
        return Icons.credit_card_rounded;
      case 'investment':
        return Icons.show_chart_rounded;
      case 'savings':
        return Icons.savings_rounded;
      default:
        return Icons.account_balance_wallet_rounded;
    }
  }

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final budget = context.watch<BudgetProvider>();
    final themeProv = context.watch<ThemeProvider>();
    AppLockProvider? appLock;
    try {
      appLock = context.watch<AppLockProvider>();
    } catch (_) {
      appLock = null;
    }
    final isDark = themeProv.isDark(context);

    final cardBg = AppColors.surface(isDark);
    final cardBorder = AppColors.border(isDark);
    final textPrimaryColor = AppColors.textMain(isDark);
    final textSecondaryColor = AppColors.textSub(isDark);

    final profile = auth.userProfile;
    final currency = auth.currencySymbol;
    final accounts = budget.accounts;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      body: RefreshIndicator(
        color: AppColors.primaryIndigo,
        onRefresh: () async {
          final user = auth.currentUser;
          if (user != null) {
            await budget.refreshData(currencySymbol: auth.currencySymbol);
            await auth.reloadUser();
          }
        },
        child: SingleChildScrollView(
          key: const PageStorageKey('accounts_scroll_view'),
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 20),
          child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // ── Profile Settings Section ─────────────────────────────
            _buildProfileSection(context, auth, profile, cardBg, cardBorder, textPrimaryColor, textSecondaryColor),
            const SizedBox(height: 20),

            // ── Theme / Appearance Section ───────────────────────────
            _buildThemeSettingsSection(context, themeProv, isDark, cardBg, cardBorder, textPrimaryColor, textSecondaryColor),
            const SizedBox(height: 20),

            // ── Security & App Lock Section ──────────────────────────
            if (appLock != null) ...[
              _buildSecuritySettingsSection(
                context,
                appLock,
                isDark,
                cardBg,
                cardBorder,
                textPrimaryColor,
                textSecondaryColor,
              ),
              const SizedBox(height: 24),
            ] else
              const SizedBox(height: 4),

            // ── Your Accounts Header ─────────────────────────────────
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Your Accounts',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: textPrimaryColor,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        'Tap any account to view balance trend graph & activity',
                        style: TextStyle(
                          fontSize: 12,
                          color: textSecondaryColor,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 12),
                InkWell(
                  onTap: () => _showAddAccount(context),
                  borderRadius: BorderRadius.circular(12),
                  child: Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
                    decoration: BoxDecoration(
                      gradient: AppColors.primaryGradient,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: AppColors.primaryIndigo.withValues(alpha: 0.3),
                          blurRadius: 8,
                          offset: const Offset(0, 3),
                        ),
                      ],
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add, size: 16, color: Colors.white),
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

            // ── Accounts List (Mobile View: Just Account Value & Name Visible) ──
            // Specification: "in mobile view: just account value only has to visible in the account page
            // if the account is clicked then in the popup section has to display edit, delete option, graph and recent transactions"
            if (accounts.isEmpty)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(32),
                decoration: BoxDecoration(
                  color: cardBg,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: cardBorder),
                ),
                child: Column(
                  children: [
                    Icon(Icons.account_balance_wallet_outlined, size: 52, color: isDark ? Colors.grey.shade700 : Colors.grey.shade300),
                    const SizedBox(height: 12),
                    Text(
                      'No accounts found',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'Add your bank, cash, or credit accounts to get started.',
                      textAlign: TextAlign.center,
                      style: TextStyle(fontSize: 13, color: textSecondaryColor),
                    ),
                  ],
                ),
              )
            else
              ListView.separated(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: accounts.length,
                separatorBuilder: (_, _) => const SizedBox(height: 12),
                itemBuilder: (ctx, index) {
                  final acc = accounts[index];
                  final icon = _getAccountIcon(acc.type);

                  return Material(
                    color: Colors.transparent,
                    child: InkWell(
                      onTap: () => _showAccountDetail(context, acc),
                      borderRadius: BorderRadius.circular(20),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        decoration: BoxDecoration(
                          color: cardBg,
                          borderRadius: BorderRadius.circular(20),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withValues(alpha: isDark ? 0.2 : 0.03),
                              blurRadius: 10,
                              offset: const Offset(0, 3),
                            ),
                          ],
                          border: Border.all(color: cardBorder),
                        ),
                        child: Row(
                          children: [
                            Container(
                              width: 46,
                              height: 46,
                              decoration: BoxDecoration(
                                gradient: LinearGradient(
                                  colors: [
                                    AppColors.primaryIndigo.withValues(alpha: 0.12),
                                    AppColors.primaryPurple.withValues(alpha: 0.08),
                                  ],
                                ),
                                borderRadius: BorderRadius.circular(14),
                              ),
                              child: Icon(icon, color: AppColors.primaryIndigo, size: 24),
                            ),
                            const SizedBox(width: 14),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    acc.name,
                                    style: TextStyle(
                                      fontSize: 16,
                                      fontWeight: FontWeight.bold,
                                      color: textPrimaryColor,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    acc.type.replaceAll('_', ' ').toUpperCase(),
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w600,
                                      color: textSecondaryColor,
                                    ),
                                  ),
                                ],
                              ),
                            ),

                            // Mobile View: Clean Tabular Account Value
                            Text(
                              CurrencyFormatter.format(acc.balance, currency: currency),
                              style: AppTypography.kpiNumber(
                                fontSize: 17.5,
                                color: textPrimaryColor,
                              ),
                            ),
                            const SizedBox(width: 8),
                            Icon(Icons.chevron_right_rounded, size: 20, color: AppColors.textHint(isDark)),
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            const SizedBox(height: 32),

            // Logout Button
            SizedBox(
              width: double.infinity,
              height: 48,
              child: OutlinedButton.icon(
                onPressed: () => _confirmLogout(context),
                icon: const Icon(Icons.logout_rounded, size: 18, color: AppColors.expenseRed),
                label: const Text(
                  'Sign Out',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.bold,
                    color: AppColors.expenseRed,
                  ),
                ),
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: AppColors.expenseRed.withValues(alpha: 0.3)),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    ),
  );
}

  Widget _buildProfileSection(
    BuildContext context,
    AuthProvider auth,
    dynamic profile,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
  ) {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: cardBg == Colors.white ? 0.04 : 0.2),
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
                child: Text(
                  'Profile Settings',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                    color: textPrimaryColor,
                  ),
                ),
              ),
              TextButton.icon(
                onPressed: () => _showEditProfilePopup(context, auth),
                icon: const Icon(Icons.edit_outlined, size: 16, color: AppColors.primaryIndigo),
                label: const Text(
                  'Edit Profile',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: AppColors.primaryIndigo,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // View Profile details (editing opens in EditProfileSheet popup)
          _profileDetailRow(
            Icons.person_outline,
            'Display Name',
            (profile?.displayName.isNotEmpty == true) ? profile!.displayName : 'Not set',
            textPrimaryColor,
            textSecondaryColor,
          ),
          const Divider(height: 20),
          _profileDetailRow(
            Icons.email_outlined,
            'Email',
            (profile?.email.isNotEmpty == true)
                ? profile!.email
                : (auth.currentUser?.email ?? ''),
            textPrimaryColor,
            textSecondaryColor,
          ),
          const Divider(height: 20),
          _profileDetailRow(
            Icons.phone_outlined,
            'Phone',
            (profile?.phone.isNotEmpty == true) ? profile!.phone : 'Not set',
            textPrimaryColor,
            textSecondaryColor,
          ),
          const Divider(height: 20),
          _profileDetailRow(
            Icons.monetization_on_outlined,
            'Preferred Currency',
            '${profile?.currency ?? "INR"} (${auth.currencySymbol})',
            textPrimaryColor,
            textSecondaryColor,
          ),
        ],
      ),
    );
  }

  Widget _profileDetailRow(IconData icon, String label, String value, Color textPrimaryColor, Color textSecondaryColor) {
    return Row(
      children: [
        Icon(icon, size: 18, color: textSecondaryColor),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: TextStyle(fontSize: 11, color: textSecondaryColor, fontWeight: FontWeight.w500)),
              Text(
                value,
                style: TextStyle(fontSize: 14, fontWeight: FontWeight.bold, color: textPrimaryColor),
                overflow: TextOverflow.ellipsis,
                maxLines: 2,
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _buildSecuritySettingsSection(
    BuildContext context,
    AppLockProvider appLock,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
  ) {
    final enabled = appLock.isEnabled;
    final busy = appLock.isAuthenticating;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: cardBg == Colors.white ? 0.04 : 0.2),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: (enabled ? AppColors.incomeGreen : AppColors.primaryIndigo)
                  .withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              enabled ? Icons.lock_rounded : Icons.fingerprint_rounded,
              size: 22,
              color: enabled ? AppColors.incomeGreen : AppColors.primaryIndigo,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Text(
                      'App Lock',
                      style: TextStyle(
                        fontSize: 17,
                        fontWeight: FontWeight.bold,
                        color: textPrimaryColor,
                      ),
                    ),
                    if (enabled) ...[
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 2),
                        decoration: BoxDecoration(
                          color: AppColors.incomeGreen.withValues(alpha: 0.14),
                          borderRadius: BorderRadius.circular(6),
                        ),
                        child: const Text(
                          'Active',
                          style: TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.bold,
                            color: AppColors.incomeGreen,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 3),
                Text(
                  'Require biometrics, pattern, PIN, or password on launch & after 1 min away',
                  style: TextStyle(
                    fontSize: 12,
                    color: textSecondaryColor,
                    height: 1.3,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Switch.adaptive(
            value: enabled,
            activeThumbColor: AppColors.primaryIndigo,
            activeTrackColor: AppColors.primaryIndigo.withValues(alpha: 0.45),
            onChanged: busy
                ? null
                : (val) async {
                    final res = await appLock.setEnabled(val);
                    if (!context.mounted) return;
                    if (res.error != null) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(res.error!),
                          backgroundColor: AppColors.expenseRed,
                        ),
                      );
                    } else if (res.enabled == val) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(
                            val
                                ? 'App Lock enabled (biometrics / pattern / PIN, 1 min grace).'
                                : 'App Lock disabled.',
                          ),
                          backgroundColor: AppColors.incomeGreen,
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
          ),
        ],
      ),
    );
  }

  Widget _buildThemeSettingsSection(
    BuildContext context,
    ThemeProvider themeProv,
    bool isDark,
    Color cardBg,
    Color cardBorder,
    Color textPrimaryColor,
    Color textSecondaryColor,
  ) {
    final currentMode = themeProv.themeMode;
    final currentTextScale = themeProv.textScaleOption;
    final accentColor = AppColors.accent(isDark);

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: cardBg,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: cardBorder),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.18 : 0.03),
            blurRadius: 12,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: AppColors.accentTint(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(Icons.palette_outlined, size: 20, color: accentColor),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Appearance & Text Size',
                      style: AppTypography.sectionTitle(
                        fontSize: 17,
                        color: textPrimaryColor,
                      ),
                    ),
                    Text(
                      'Theme mode & readable text scale',
                      style: AppTypography.caption(
                        fontSize: 12.5,
                        color: textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),

          // 3-Option Selectors
          Row(
            children: [
              Expanded(
                child: _themeOptionCard(
                  title: 'Light',
                  icon: Icons.light_mode_rounded,
                  isSelected: currentMode == ThemeMode.light,
                  activeColor: AppColors.accent(isDark),
                  onSelect: (origin) => _selectThemeMode(context, themeProv, ThemeMode.light, origin),
                  isDark: isDark,
                  textPrimaryColor: textPrimaryColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _themeOptionCard(
                  title: 'Dark',
                  icon: Icons.dark_mode_rounded,
                  isSelected: currentMode == ThemeMode.dark,
                  activeColor: AppColors.accent(isDark),
                  onSelect: (origin) => _selectThemeMode(context, themeProv, ThemeMode.dark, origin),
                  isDark: isDark,
                  textPrimaryColor: textPrimaryColor,
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: _themeOptionCard(
                  title: 'System',
                  icon: Icons.brightness_auto_rounded,
                  isSelected: currentMode == ThemeMode.system,
                  activeColor: AppColors.accent(isDark),
                  onSelect: (origin) => _selectThemeMode(context, themeProv, ThemeMode.system, origin),
                  isDark: isDark,
                  textPrimaryColor: textPrimaryColor,
                ),
              ),
            ],
          ),

          const SizedBox(height: 18),
          Divider(height: 1, color: cardBorder),
          const SizedBox(height: 16),

          // Manual Text Size Selector
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Text Size',
                      style: AppTypography.body(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w600,
                        color: textPrimaryColor,
                      ),
                    ),
                    const SizedBox(height: 2),
                    Text(
                      'Scales amounts & labels for comfort',
                      style: AppTypography.caption(
                        fontSize: 12,
                        color: textSecondaryColor,
                      ),
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: AppColors.accentTint(isDark),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Text(
                  currentTextScale.percentageLabel,
                  style: AppTypography.caption(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: accentColor,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),

          // Live preview strip showing the active scale
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.surfaceElevated(isDark),
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: cardBorder),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Sample Expense',
                        style: AppTypography.body(
                          fontSize: 13.5,
                          fontWeight: FontWeight.w600,
                          color: textPrimaryColor,
                        ),
                      ),
                      Text(
                        'Groceries • Savings Account',
                        style: AppTypography.caption(
                          fontSize: 11.5,
                          color: AppColors.textHint(isDark),
                        ),
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '-${context.read<AuthProvider>().currencySymbol}2,450.00',
                  style: AppTypography.amount(
                    fontSize: 15,
                    color: AppColors.expense(isDark),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),

          Row(
            children: AppTextScaleOption.values.asMap().entries.map((entry) {
              final opt = entry.value;
              final isSelected = currentTextScale == opt;
              return Expanded(
                child: Padding(
                  padding: EdgeInsets.only(
                    right: entry.key < AppTextScaleOption.values.length - 1 ? 8 : 0,
                  ),
                  child: InkWell(
                    key: ValueKey('text_scale_${opt.name}'),
                    onTap: () => themeProv.setTextScaleOption(opt),
                    borderRadius: BorderRadius.circular(12),
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 180),
                      padding: const EdgeInsets.symmetric(vertical: 9, horizontal: 4),
                      decoration: BoxDecoration(
                        color: isSelected
                            ? accentColor.withValues(alpha: 0.14)
                            : AppColors.surfaceElevated(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: isSelected
                              ? accentColor
                              : AppColors.inputBorder(isDark),
                          width: isSelected ? 1.8 : 1,
                        ),
                      ),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            'Aa',
                            style: TextStyle(
                              fontFamily: AppTypography.displayFont,
                              fontSize: 12 * opt.scale,
                              fontWeight: FontWeight.w700,
                              color: isSelected ? accentColor : textSecondaryColor,
                            ),
                          ),
                          const SizedBox(height: 2),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              opt.label,
                              maxLines: 1,
                              style: TextStyle(
                                fontSize: 11.5,
                                fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
                                color: isSelected ? accentColor : textPrimaryColor,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  void _selectThemeMode(
    BuildContext context,
    ThemeProvider themeProv,
    ThemeMode targetMode,
    Offset origin,
  ) {
    if (themeProv.themeMode == targetMode) return;
    final wasDark = themeProv.isDark(context);
    final sysDark = MediaQuery.platformBrightnessOf(context) == Brightness.dark;
    final targetIsDark = targetMode == ThemeMode.dark ||
        (targetMode == ThemeMode.system && sysDark);

    if (wasDark == targetIsDark) {
      themeProv.setThemeMode(targetMode);
      return;
    }

    final effect = ThemeExplosionEffect.of(context);
    if (effect != null) {
      if (effect.isLocked) return;
      effect.explode(
        origin: origin,
        toDarkMode: targetIsDark,
        onTrigger: () => themeProv.setThemeMode(targetMode),
      );
    } else {
      themeProv.setThemeMode(targetMode);
    }
  }

  Widget _themeOptionCard({
    required String title,
    required IconData icon,
    required bool isSelected,
    required Color activeColor,
    required void Function(Offset origin) onSelect,
    required bool isDark,
    required Color textPrimaryColor,
  }) {
    return GestureDetector(
      onTapDown: (details) => onSelect(details.globalPosition),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          color: isSelected
              ? activeColor.withValues(alpha: 0.12)
              : (isDark ? const Color(0xFF1E293B) : const Color(0xFFF8FAFC)),
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isSelected ? activeColor : (isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0)),
            width: isSelected ? 2 : 1,
          ),
        ),
        child: Column(
          children: [
            Icon(
              icon,
              size: 24,
              color: isSelected ? activeColor : (isDark ? Colors.grey.shade400 : Colors.grey.shade600),
            ),
            const SizedBox(height: 6),
            Text(
              title,
              style: TextStyle(
                fontSize: 13,
                fontWeight: isSelected ? FontWeight.bold : FontWeight.w500,
                color: isSelected ? activeColor : textPrimaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
