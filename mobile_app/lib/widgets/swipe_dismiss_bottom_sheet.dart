import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Provides the scrollable sheet viewport's inner height so swipe containers
/// inside [SwipeDismissBottomSheet] can expand their hit-testable area down
/// to the bottom edge of the modal even when content is short.
class SheetViewportScope extends InheritedWidget {
  final double minContentHeight;

  const SheetViewportScope({
    super.key,
    required this.minContentHeight,
    required super.child,
  });

  static SheetViewportScope? maybeOf(BuildContext context) {
    return context.dependOnInheritedWidgetOfExactType<SheetViewportScope>();
  }

  @override
  bool updateShouldNotify(covariant SheetViewportScope oldWidget) {
    return minContentHeight != oldWidget.minContentHeight;
  }
}

class SwipeDismissBottomSheet extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget child;
  final bool isDark;
  final bool showHeader;
  final ScrollController? scrollController;

  const SwipeDismissBottomSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.child,
    this.isDark = false,
    this.showHeader = true,
    this.scrollController,
  });

  static Future<T?> show<T>({
    required BuildContext context,
    String title = '',
    String? subtitle,
    Widget? leading,
    required Widget child,
    bool isDark = false,
    bool showHeader = true,
  }) {
    return showModalBottomSheet<T>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      enableDrag: true,
      builder: (ctx) => DraggableScrollableSheet(
        initialChildSize: 0.80, // Exactly 80% at initial stage regardless of details
        minChildSize: 0.35,
        maxChildSize: 1.00,    // Seamlessly drag up to complete top 100%
        expand: false,
        builder: (sheetContext, scrollController) => SwipeDismissBottomSheet(
          title: title,
          subtitle: subtitle,
          leading: leading,
          isDark: isDark,
          showHeader: showHeader,
          scrollController: scrollController,
          child: child,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final effectiveDark = isDark || Theme.of(context).brightness == Brightness.dark;
    final bgColor = effectiveDark ? const Color(0xFF0F172A) : Colors.white;
    final titleColor = effectiveDark ? Colors.white : AppColors.textPrimary;
    final subColor = effectiveDark ? const Color(0xFF94A3B8) : AppColors.textMuted;
    final handleColor = effectiveDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1);
    final dividerColor = effectiveDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9);

    return Container(
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
        border: Border(top: BorderSide(color: dividerColor, width: 1)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: effectiveDark ? 0.35 : 0.15),
            blurRadius: 20,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          // ── Swipe Down Handle (Pull Pill) ──
          Center(
            child: Container(
              margin: const EdgeInsets.only(top: 12, bottom: 8),
              width: 48,
              height: 5,
              decoration: BoxDecoration(
                color: handleColor,
                borderRadius: BorderRadius.circular(10),
              ),
            ),
          ),

          // ── Header (Title, Subtitle, X Button) ──
          if (showHeader && title.isNotEmpty) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
              child: Row(
                children: [
                  if (leading != null) ...[
                    leading!,
                    const SizedBox(width: 12),
                  ],
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          title,
                          style: TextStyle(
                            fontSize: 18,
                            fontWeight: FontWeight.bold,
                            color: titleColor,
                          ),
                        ),
                        if (subtitle != null)
                          Text(
                            subtitle!,
                            style: TextStyle(
                              fontSize: 12,
                              color: subColor,
                            ),
                          ),
                      ],
                    ),
                  ),
                  // ── Preserved 'X' Button ──
                  IconButton(
                    icon: Icon(
                      Icons.close_rounded,
                      color: effectiveDark ? Colors.grey[400] : Colors.grey[600],
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                    tooltip: 'Close',
                  ),
                ],
              ),
            ),
            Divider(height: 1, color: dividerColor),
          ],

          // ── Sheet Content (Attached to DraggableScrollableSheet controller) ──
          Expanded(
            child: LayoutBuilder(
              builder: (context, constraints) {
                const double topInset = 16.0;
                final double bottomInset =
                    MediaQuery.of(context).viewInsets.bottom + 20.0;
                final double minContentHeight =
                    (constraints.maxHeight - topInset - bottomInset)
                        .clamp(0.0, double.infinity);
                return SheetViewportScope(
                  minContentHeight: minContentHeight,
                  child: SingleChildScrollView(
                    controller: scrollController,
                    padding: EdgeInsets.only(
                      left: 20,
                      right: 20,
                      top: topInset,
                      bottom: bottomInset,
                    ),
                    child: child,
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
