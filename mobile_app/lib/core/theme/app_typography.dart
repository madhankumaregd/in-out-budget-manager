import 'package:flutter/material.dart';

/// Shared typography hierarchy pairing Plus Jakarta Sans (headings & financial
/// numbers) with Inter (body text, forms, and dense metadata lists).
class AppTypography {
  AppTypography._();

  static const String displayFont = 'PlusJakartaSans';
  static const String bodyFont = 'Inter';

  static const List<FontFeature> tabularNumbers = [
    FontFeature.tabularFigures(),
  ];

  static TextStyle heroNumber({
    double fontSize = 30,
    FontWeight fontWeight = FontWeight.w800,
    Color color = Colors.white,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: -0.6,
      height: 1.15,
      fontFeatures: tabularNumbers,
    );
  }

  static TextStyle kpiNumber({
    double fontSize = 20,
    FontWeight fontWeight = FontWeight.w700,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: -0.4,
      height: 1.2,
      fontFeatures: tabularNumbers,
    );
  }

  static TextStyle amount({
    double fontSize = 15.5,
    FontWeight fontWeight = FontWeight.w700,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: -0.25,
      fontFeatures: tabularNumbers,
    );
  }

  static TextStyle heading({
    double fontSize = 22,
    FontWeight fontWeight = FontWeight.w700,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: -0.35,
      height: 1.25,
    );
  }

  static TextStyle sectionTitle({
    double fontSize = 17,
    FontWeight fontWeight = FontWeight.w700,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: displayFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      letterSpacing: -0.2,
      height: 1.3,
    );
  }

  static TextStyle body({
    double fontSize = 14,
    FontWeight fontWeight = FontWeight.w500,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: 1.4,
    );
  }

  static TextStyle caption({
    double fontSize = 12,
    FontWeight fontWeight = FontWeight.w500,
    required Color color,
  }) {
    return TextStyle(
      fontFamily: bodyFont,
      fontSize: fontSize,
      fontWeight: fontWeight,
      color: color,
      height: 1.35,
    );
  }

  static TextTheme buildTextTheme(Color primaryColor, Color secondaryColor) {
    return TextTheme(
      displaySmall: TextStyle(
        fontFamily: displayFont,
        fontSize: 30,
        fontWeight: FontWeight.w800,
        color: primaryColor,
        letterSpacing: -0.6,
        fontFeatures: tabularNumbers,
      ),
      headlineMedium: TextStyle(
        fontFamily: displayFont,
        fontSize: 22,
        fontWeight: FontWeight.w700,
        color: primaryColor,
        letterSpacing: -0.35,
      ),
      headlineSmall: TextStyle(
        fontFamily: displayFont,
        fontSize: 19,
        fontWeight: FontWeight.w700,
        color: primaryColor,
        letterSpacing: -0.25,
      ),
      titleLarge: TextStyle(
        fontFamily: displayFont,
        fontSize: 17,
        fontWeight: FontWeight.w700,
        color: primaryColor,
        letterSpacing: -0.2,
      ),
      titleMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      bodyLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 15,
        fontWeight: FontWeight.w400,
        color: primaryColor,
        height: 1.4,
      ),
      bodyMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 13.5,
        fontWeight: FontWeight.w400,
        color: secondaryColor,
        height: 1.4,
      ),
      bodySmall: TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        fontWeight: FontWeight.w500,
        color: secondaryColor,
        height: 1.35,
      ),
      labelLarge: TextStyle(
        fontFamily: bodyFont,
        fontSize: 14,
        fontWeight: FontWeight.w600,
        color: primaryColor,
      ),
      labelMedium: TextStyle(
        fontFamily: bodyFont,
        fontSize: 12,
        fontWeight: FontWeight.w600,
        color: secondaryColor,
      ),
    );
  }
}
