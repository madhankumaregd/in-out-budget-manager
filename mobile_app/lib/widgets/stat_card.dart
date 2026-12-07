import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_typography.dart';

class StatCard extends StatelessWidget {
  final String title;
  final String? amount;
  final String? amountText;
  final String subtitle;
  final IconData icon;
  final LinearGradient gradient;
  final bool isHero;
  final bool useTonalSurface;
  final Color? accentColor;
  final Color? iconTintColor;
  final VoidCallback? onTap;

  const StatCard({
    super.key,
    required this.title,
    this.amount,
    this.amountText,
    required this.subtitle,
    required this.icon,
    required this.gradient,
    this.isHero = false,
    this.useTonalSurface = false,
    this.accentColor,
    this.iconTintColor,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final effectiveAmount = amountText ?? amount ?? '0';

    if (useTonalSurface) {
      final surface = AppColors.surface(isDark);
      final border = AppColors.border(isDark);
      final fgAccent = accentColor ?? AppColors.accent(isDark);
      final badgeBg = iconTintColor ?? fgAccent.withValues(alpha: 0.12);

      return GestureDetector(
        onTap: onTap,
        child: Container(
          decoration: BoxDecoration(
            color: surface,
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: border),
            boxShadow: [
              BoxShadow(
                color: Colors.black.withValues(alpha: isDark ? 0.16 : 0.03),
                blurRadius: 10,
                offset: const Offset(0, 3),
              ),
            ],
          ),
          padding: const EdgeInsets.all(18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Container(
                    width: 36,
                    height: 36,
                    decoration: BoxDecoration(
                      color: badgeBg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, color: fgAccent, size: 19),
                  ),
                  Flexible(
                    child: Text(
                      title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      textAlign: TextAlign.right,
                      style: AppTypography.caption(
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textSub(isDark),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  effectiveAmount,
                  maxLines: 1,
                  style: AppTypography.kpiNumber(
                    fontSize: 20,
                    fontWeight: FontWeight.w700,
                    color: fgAccent,
                  ),
                ),
              ),
              const SizedBox(height: 6),
              Text(
                subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: AppTypography.caption(
                  fontSize: 12,
                  fontWeight: FontWeight.w500,
                  color: AppColors.textHint(isDark),
                ),
              ),
            ],
          ),
        ),
      );
    }

    return GestureDetector(
      onTap: onTap,
      child: Container(
        decoration: BoxDecoration(
          gradient: gradient,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: Colors.white.withValues(alpha: isDark ? 0.10 : 0.12),
          ),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.12),
              blurRadius: 14,
              offset: const Offset(0, 6),
            ),
          ],
        ),
        padding: EdgeInsets.all(isHero ? 20 : 18),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Container(
                  width: 36,
                  height: 36,
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Icon(icon, color: Colors.white, size: 20),
                ),
                Text(
                  title,
                  style: AppTypography.caption(
                    fontSize: isHero ? 13 : 12.5,
                    fontWeight: FontWeight.w600,
                    color: Colors.white.withValues(alpha: 0.85),
                  ),
                ),
              ],
            ),
            SizedBox(height: isHero ? 16 : 14),
            FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.centerLeft,
              child: Text(
                effectiveAmount,
                maxLines: 1,
                style: isHero
                    ? AppTypography.heroNumber(fontSize: 30)
                    : AppTypography.kpiNumber(fontSize: 22, color: Colors.white),
              ),
            ),
            const SizedBox(height: 6),
            Text(
              subtitle,
              style: AppTypography.caption(
                fontSize: 12,
                fontWeight: FontWeight.w500,
                color: Colors.white.withValues(alpha: 0.78),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
