import 'package:flutter/services.dart';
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
      builder: (ctx) => _DraggableSheetHost(
        title: title,
        subtitle: subtitle,
        leading: leading,
        isDark: isDark,
        showHeader: showHeader,
        child: child,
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
                final media = MediaQuery.of(context);
                final double bottomInset =
                    media.viewInsets.bottom + media.padding.bottom + 20.0;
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

class _DraggableSheetHost extends StatefulWidget {
  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget child;
  final bool isDark;
  final bool showHeader;

  const _DraggableSheetHost({
    required this.title,
    this.subtitle,
    this.leading,
    required this.child,
    required this.isDark,
    required this.showHeader,
  });

  @override
  State<_DraggableSheetHost> createState() => _DraggableSheetHostState();
}

class _DraggableSheetHostState extends State<_DraggableSheetHost>
    with WidgetsBindingObserver {
  final DraggableScrollableController _sheetController =
      DraggableScrollableController();
  bool _isExpanding = false;
  double _lastViewInsetBottom = 0.0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    FocusManager.instance.addListener(_handleFocusChange);
    HardwareKeyboard.instance.addHandler(_handleHardwareKey);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _lastViewInsetBottom = MediaQuery.viewInsetsOf(context).bottom;
  }

  @override
  void didChangeMetrics() {
    super.didChangeMetrics();
    if (!mounted) return;
    final view = View.maybeOf(context);
    if (view == null) return;
    final currentBottom = view.viewInsets.bottom / view.devicePixelRatio;
    final grew = currentBottom > _lastViewInsetBottom + 12.0;
    _lastViewInsetBottom = currentBottom;
    if (grew && _hasEditableFocusInSheet()) {
      _expandToFull();
    }
  }

  bool _isEditableInThisSheet(BuildContext? focusCtx) {
    if (focusCtx == null || !mounted) return false;
    final hostState =
        focusCtx.findAncestorStateOfType<_DraggableSheetHostState>();
    if (hostState != this) return false;
    return focusCtx.widget is EditableText ||
        focusCtx.findAncestorStateOfType<EditableTextState>() != null ||
        focusCtx.findAncestorWidgetOfExactType<TextField>() != null;
  }

  bool _hasEditableFocusInSheet() {
    final primary = FocusManager.instance.primaryFocus;
    return _isEditableInThisSheet(primary?.context);
  }

  void _handleFocusChange() {
    if (_hasEditableFocusInSheet()) {
      _expandToFull();
    }
  }

  bool _handleHardwareKey(KeyEvent event) {
    if (event is KeyDownEvent && _hasEditableFocusInSheet()) {
      _expandToFull();
    }
    return false;
  }

  Future<void> _expandToFull() async {
    if (!mounted || _isExpanding || !_sheetController.isAttached) return;
    if (_sheetController.size >= 0.99) return;
    _isExpanding = true;
    try {
      await _sheetController.animateTo(
        1.00,
        duration: const Duration(milliseconds: 380),
        curve: Curves.easeOutCubic,
      );
    } catch (_) {
      // Safe no-op if sheet is dismissed mid-animation
    } finally {
      if (mounted) {
        _isExpanding = false;
      }
    }
  }

  @override
  void dispose() {
    FocusManager.instance.removeListener(_handleFocusChange);
    HardwareKeyboard.instance.removeHandler(_handleHardwareKey);
    WidgetsBinding.instance.removeObserver(this);
    _sheetController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return DraggableScrollableSheet(
      controller: _sheetController,
      initialChildSize: 0.80,
      minChildSize: 0.35,
      maxChildSize: 1.00,
      expand: false,
      builder: (sheetContext, scrollController) => SwipeDismissBottomSheet(
        title: widget.title,
        subtitle: widget.subtitle,
        leading: widget.leading,
        isDark: widget.isDark,
        showHeader: widget.showHeader,
        scrollController: scrollController,
        child: widget.child,
      ),
    );
  }
}
