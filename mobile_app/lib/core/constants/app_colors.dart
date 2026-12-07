import 'package:flutter/material.dart';

class AppColors {
  // ─── RESTRAINED HUMAN-ADAPTIVE BRAND & SEMANTIC PALETTE ───
  // 1. Signature Brand Ink (Deep Indigo-Iris for primary buttons, active nav, focus states)
  static const Color primaryViolet = Color(0xFF4F46E5); // Indigo 600 (6.29:1 on white)
  static const Color primaryPurple = Color(0xFF4338CA); // Indigo 700 (7.90:1 on white)
  static const Color primaryIndigo = Color(0xFF4F46E5);
  static const Color primaryDark = Color(0xFF3730A3);   // Indigo 800
  static const Color primaryPink = Color(0xFF6366F1);   // Compatibility alias
  static const Color darkAccent = Color(0xFF818CF8);    // Calm Periwinkle (5.8:1 on dark card)

  // 2. Income (Natural Forest Emerald — accessible light & calm dark)
  static const Color incomeGreen = Color(0xFF047857);   // Emerald 700 (5.48:1 on white)
  static const Color incomeDark = Color(0xFF065F46);
  static const Color incomeBg = Color(0xFFECFDF5);
  static const Color darkIncomeGreen = Color(0xFF34D399); // Emerald 400 (9.0:1 on dark card)

  // 3. Expense (Grounded Crimson / Soft Dark Coral)
  static const Color expenseRed = Color(0xFFDC2626);    // Red 600 (4.83:1 on white)
  static const Color expenseDark = Color(0xFFB91C1C);
  static const Color expenseBg = Color(0xFFFEF2F2);
  static const Color darkExpenseRed = Color(0xFFF87171); // Red 400 (6.25:1 on dark card)

  // 4. Transfer (Distinct Steel / Cobalt Blue — visually separated from brand accent)
  static const Color transferBlue = Color(0xFF0369A1);  // Sky 700 (5.8:1 on white)
  static const Color transferViolet = transferBlue;
  static const Color transferBg = Color(0xFFE0F2FE);
  static const Color darkTransferBlue = Color(0xFF38BDF8); // Sky 400 (8.07:1 on dark card)

  // 5. Caution / Low-Balance Warning (Warm Amber)
  static const Color warningAmber = Color(0xFFB45309);  // Amber 700 (5.02:1 on white)
  static const Color darkWarningAmber = Color(0xFFFBBF24);

  // ─── PURPOSEFUL GRADIENTS ───
  static const LinearGradient brandGradient = LinearGradient(
    colors: [Color(0xFF4F46E5), Color(0xFF4338CA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  static const LinearGradient primaryGradient = brandGradient;

  static const LinearGradient backgroundGradient = LinearGradient(
    colors: [Color(0xFF1E1B4B), Color(0xFF312E81), Color(0xFF4338CA)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );

  // Executive Midnight Graphite Hero Gradient (strong hierarchy, zero neon glare)
  static const LinearGradient cardBalanceGradient = LinearGradient(
    colors: [Color(0xFF181C2E), Color(0xFF262D48)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient balanceCardGradient = cardBalanceGradient;

  static const LinearGradient cardIncomeGradient = LinearGradient(
    colors: [Color(0xFF059669), Color(0xFF047857)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient incomeCardGradient = cardIncomeGradient;

  static const LinearGradient cardExpenseGradient = LinearGradient(
    colors: [Color(0xFFDC2626), Color(0xFFB91C1C)],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
  static const LinearGradient expenseCardGradient = cardExpenseGradient;

  // ─── LIGHT MODE NEUTRAL SURFACES & TEXT ───
  static const Color scaffoldBg = Color(0xFFF6F7F9);
  static const Color scaffoldBgEnd = Color(0xFFEDF0F5);
  static const Color surfaceWhite = Colors.white;
  static const Color surfaceSubtle = Color(0xFFF1F4F8);
  static const Color cardBorder = Color(0xFFE6E9EF);
  static const Color dividerColor = Color(0xFFE2E6EE);

  static const Color textPrimary = Color(0xFF111827);
  static const Color textSecondary = Color(0xFF4B5563);
  static const Color textMuted = Color(0xFF5B6475); // >5:1 WCAG AA on white & scaffold

  // ─── DARK MODE NEUTRAL SURFACES & TEXT (Soft charcoal-slate, never stark #000000) ───
  static const Color darkScaffoldBg = Color(0xFF0D1117);
  static const Color darkSurface = Color(0xFF161B22);
  static const Color darkSurfaceElevated = Color(0xFF1E2530);
  static const Color darkNavBarBg = Color(0xFF131820);
  static const Color darkBorder = Color(0xFF272E3A);
  static const Color darkInputBorder = Color(0xFF333D4D);

  static const Color darkTextPrimary = Color(0xFFF3F4F6);
  static const Color darkTextSecondary = Color(0xFFCBD5E1);
  static const Color darkTextMuted = Color(0xFF94A3B8);

  // ─── ADAPTIVE HELPERS ───
  static Color scaffold(bool isDark) => isDark ? darkScaffoldBg : scaffoldBg;
  static Color surface(bool isDark) => isDark ? darkSurface : surfaceWhite;
  static Color surfaceElevated(bool isDark) =>
      isDark ? darkSurfaceElevated : surfaceSubtle;
  static Color border(bool isDark) => isDark ? darkBorder : cardBorder;
  static Color inputBorder(bool isDark) =>
      isDark ? darkInputBorder : dividerColor;
  static Color navBar(bool isDark) => isDark ? darkNavBarBg : surfaceWhite;

  static Color textMain(bool isDark) => isDark ? darkTextPrimary : textPrimary;
  static Color textSub(bool isDark) =>
      isDark ? darkTextSecondary : textSecondary;
  static Color textHint(bool isDark) => isDark ? darkTextMuted : textMuted;

  static Color accent(bool isDark) => isDark ? darkAccent : primaryIndigo;
  static Color accentTint(bool isDark) =>
      isDark ? const Color(0x26818CF8) : const Color(0x144F46E5);

  static Color income(bool isDark) => isDark ? darkIncomeGreen : incomeGreen;
  static Color incomeTint(bool isDark) =>
      isDark ? const Color(0x2434D399) : incomeBg;

  static Color expense(bool isDark) => isDark ? darkExpenseRed : expenseRed;
  static Color expenseTint(bool isDark) =>
      isDark ? const Color(0x24F87171) : expenseBg;

  static Color transfer(bool isDark) =>
      isDark ? darkTransferBlue : transferBlue;
  static Color transferTint(bool isDark) =>
      isDark ? const Color(0x2438BDF8) : transferBg;

  static Color warning(bool isDark) =>
      isDark ? darkWarningAmber : warningAmber;

  // ─── ADMIN CONSOLE THEME ───
  static const Color adminBg = darkScaffoldBg;
  static const Color adminBgDark = adminBg;
  static const Color adminSurface = darkSurface;
  static const Color adminCardDark = adminSurface;
  static const Color adminSurfaceDark = darkSurfaceElevated;
  static const Color adminBorder = darkBorder;
  static const Color adminBorderDark = darkInputBorder;
  static const Color adminPrimary = primaryIndigo;
  static const Color adminPurpleGlow = primaryIndigo;
  static const Color adminGold = warningAmber;
  static const Color adminAccent = primaryIndigo;

  static Color getAdminBg(bool isDark) => isDark ? darkScaffoldBg : scaffoldBg;
  static Color getAdminSurface(bool isDark) =>
      isDark ? darkSurface : surfaceWhite;
  static Color getAdminCard(bool isDark) =>
      isDark ? darkSurfaceElevated : surfaceWhite;
  static Color getAdminBorder(bool isDark) =>
      isDark ? darkBorder : dividerColor;
  static Color getAdminText(bool isDark) => isDark ? darkTextPrimary : textPrimary;
  static Color getAdminTextMuted(bool isDark) =>
      isDark ? darkTextMuted : textMuted;
}
