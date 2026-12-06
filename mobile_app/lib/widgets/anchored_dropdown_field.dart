import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Option model for [AnchoredDropdownField].
class AnchoredDropdownOption<T> {
  final T value;
  final Widget child;
  final bool enabled;

  const AnchoredDropdownOption({
    required this.value,
    required this.child,
    this.enabled = true,
  });
}

class _DropdownSelection<T> {
  final T? value;
  const _DropdownSelection(this.value);
}

/// A dropdown form field that always opens its option menu anchored directly
/// below the selection box (matching its width), instead of centering over it.
class AnchoredDropdownField<T> extends StatefulWidget {
  final T? value;
  final List<AnchoredDropdownOption<T>> items;
  final ValueChanged<T?> onChanged;
  final InputDecoration? decoration;
  final TextStyle? style;
  final Color? dropdownColor;
  final Color? iconColor;
  final EdgeInsetsGeometry? compactPadding;
  final String? hintText;
  final bool isCompact;
  final bool isExpanded;
  final double maxMenuHeight;

  const AnchoredDropdownField({
    super.key,
    required this.value,
    required this.items,
    required this.onChanged,
    this.decoration,
    this.style,
    this.dropdownColor,
    this.iconColor,
    this.compactPadding,
    this.hintText,
    this.isCompact = false,
    this.isExpanded = true,
    this.maxMenuHeight = 260,
  });

  @override
  State<AnchoredDropdownField<T>> createState() =>
      _AnchoredDropdownFieldState<T>();
}

class _AnchoredDropdownFieldState<T> extends State<AnchoredDropdownField<T>> {
  final GlobalKey _anchorKey = GlobalKey();
  bool _isOpen = false;

  AnchoredDropdownOption<T>? get _selectedOption {
    for (final item in widget.items) {
      if (item.value == widget.value) {
        return item;
      }
    }
    return null;
  }

  Future<void> _openMenu() async {
    if (_isOpen || widget.items.isEmpty) return;

    final nav = Navigator.of(context);
    final mediaQuery = MediaQuery.of(context);
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final menuBg = widget.dropdownColor ??
        (isDark ? const Color(0xFF1E293B) : Colors.white);
    final borderColor =
        isDark ? const Color(0xFF334155) : const Color(0xFFE2E8F0);
    final textStyle = widget.style ??
        TextStyle(
          fontSize: 14,
          color: isDark ? Colors.white : AppColors.textPrimary,
        );

    final primaryFocus = FocusManager.instance.primaryFocus;
    final hadKeyboard = mediaQuery.viewInsets.bottom > 0;
    if (primaryFocus != null) {
      primaryFocus.unfocus();
    }
    if (hadKeyboard) {
      await Future<void>.delayed(const Duration(milliseconds: 60));
      if (!mounted) return;
    }

    var fieldCtx = _anchorKey.currentContext;
    if (fieldCtx == null || !fieldCtx.mounted) return;

    final overlayObj = nav.overlay?.context.findRenderObject();
    if (overlayObj is! RenderBox) return;

    RenderBox? box = fieldCtx.findRenderObject() as RenderBox?;
    if (box == null || !box.hasSize) return;

    Offset topLeft = box.localToGlobal(Offset.zero, ancestor: overlayObj);
    Size boxSize = box.size;
    final Size overlaySize = overlayObj.size;
    final double safeBottom =
        math.max(mediaQuery.padding.bottom, mediaQuery.viewInsets.bottom);

    double anchorTop = topLeft.dy + boxSize.height + 4.0;
    double availableBelow = overlaySize.height - safeBottom - 10.0 - anchorTop;

    // If selection box sits near bottom edge, scroll it upward smoothly so the
    // dropdown menu has room to expand directly beneath the box.
    if (availableBelow < 140.0) {
      await Scrollable.ensureVisible(
        fieldCtx,
        alignment: 0.20,
        duration: const Duration(milliseconds: 220),
        curve: Curves.easeOutCubic,
      );
      if (!mounted) return;
      fieldCtx = _anchorKey.currentContext;
      if (fieldCtx == null || !fieldCtx.mounted) return;
      box = fieldCtx.findRenderObject() as RenderBox?;
      if (box == null || !box.hasSize) return;
      topLeft = box.localToGlobal(Offset.zero, ancestor: overlayObj);
      boxSize = box.size;
      anchorTop = topLeft.dy + boxSize.height + 4.0;
      availableBelow = overlaySize.height - safeBottom - 10.0 - anchorTop;
    }

    final double menuWidth = math.min(boxSize.width, overlaySize.width - 16.0);
    final double menuLeft = topLeft.dx.clamp(
      8.0,
      math.max(8.0, overlaySize.width - menuWidth - 8.0),
    );
    final double resolvedMaxHeight = math.min(
      widget.maxMenuHeight,
      math.max(88.0, availableBelow),
    );

    setState(() => _isOpen = true);
    try {
      final result = await nav.push<_DropdownSelection<T>>(
        _AnchoredDropdownRoute<T>(
          left: menuLeft,
          top: anchorTop,
          width: menuWidth,
          maxHeight: resolvedMaxHeight,
          items: widget.items,
          selectedValue: widget.value,
          backgroundColor: menuBg,
          borderColor: borderColor,
          textStyle: textStyle,
          isDark: isDark,
        ),
      );
      if (mounted && result != null) {
        widget.onChanged(result.value);
      }
    } finally {
      if (mounted) {
        setState(() => _isOpen = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final textPrimary = isDark ? Colors.white : AppColors.textPrimary;
    final effectiveStyle = widget.style ??
        TextStyle(
          fontSize: 14,
          color: textPrimary,
        );
    final effectiveIconColor = widget.iconColor ??
        (isDark ? const Color(0xFF94A3B8) : AppColors.textMuted);

    final selected = _selectedOption;
    final Widget displayChild = selected != null
        ? selected.child
        : Text(
            widget.hintText ?? 'Select...',
            style: effectiveStyle.copyWith(
              color: isDark ? const Color(0xFF94A3B8) : AppColors.textMuted,
            ),
          );

    final textChild = DefaultTextStyle.merge(
      style: effectiveStyle,
      maxLines: 1,
      overflow: TextOverflow.ellipsis,
      child: displayChild,
    );

    final row = Row(
      mainAxisSize: widget.isExpanded ? MainAxisSize.max : MainAxisSize.min,
      children: [
        if (widget.isExpanded) Expanded(child: textChild) else Flexible(child: textChild),
        const SizedBox(width: 6),
        AnimatedRotation(
          turns: _isOpen ? 0.5 : 0.0,
          duration: const Duration(milliseconds: 160),
          child: Icon(
            Icons.keyboard_arrow_down_rounded,
            size: 20,
            color: _isOpen ? AppColors.primaryIndigo : effectiveIconColor,
          ),
        ),
      ],
    );

    if (widget.isCompact) {
      return GestureDetector(
        key: _anchorKey,
        behavior: HitTestBehavior.opaque,
        onTap: _openMenu,
        child: Padding(
          padding: widget.compactPadding ??
              const EdgeInsets.symmetric(vertical: 12),
          child: row,
        ),
      );
    }

    final effectiveDecoration =
        (widget.decoration ?? const InputDecoration()).copyWith(
      suffixIconConstraints: const BoxConstraints(minHeight: 20, minWidth: 20),
    );

    return GestureDetector(
      key: _anchorKey,
      behavior: HitTestBehavior.opaque,
      onTap: _openMenu,
      child: InputDecorator(
        decoration: effectiveDecoration,
        isFocused: _isOpen,
        child: row,
      ),
    );
  }
}

class _AnchoredDropdownRoute<T> extends PopupRoute<_DropdownSelection<T>> {
  final double left;
  final double top;
  final double width;
  final double maxHeight;
  final List<AnchoredDropdownOption<T>> items;
  final T? selectedValue;
  final Color backgroundColor;
  final Color borderColor;
  final TextStyle textStyle;
  final bool isDark;

  _AnchoredDropdownRoute({
    required this.left,
    required this.top,
    required this.width,
    required this.maxHeight,
    required this.items,
    required this.selectedValue,
    required this.backgroundColor,
    required this.borderColor,
    required this.textStyle,
    required this.isDark,
  });

  @override
  Color? get barrierColor => Colors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  String? get barrierLabel => 'Dismiss dropdown menu';

  @override
  Duration get transitionDuration => const Duration(milliseconds: 160);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: Curves.easeOutCubic,
      reverseCurve: Curves.easeIn,
    );

    return Stack(
      children: [
        Positioned(
          left: left,
          top: top,
          width: width,
          child: FadeTransition(
            opacity: curved,
            child: ScaleTransition(
              alignment: Alignment.topCenter,
              scale: Tween<double>(begin: 0.96, end: 1.0).animate(curved),
              child: Material(
                color: backgroundColor,
                elevation: 10,
                shadowColor:
                    Colors.black.withValues(alpha: isDark ? 0.50 : 0.18),
                borderRadius: BorderRadius.circular(14),
                clipBehavior: Clip.antiAlias,
                child: Container(
                  decoration: BoxDecoration(
                    color: backgroundColor,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: borderColor, width: 1.2),
                  ),
                  constraints: BoxConstraints(maxHeight: maxHeight),
                  child: ListView.separated(
                    shrinkWrap: true,
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    itemCount: items.length,
                    separatorBuilder: (_, _) => Divider(
                      height: 1,
                      thickness: 0.5,
                      color: borderColor.withValues(alpha: 0.5),
                    ),
                    itemBuilder: (itemCtx, index) {
                      final item = items[index];
                      final isSelected = item.value == selectedValue;
                      return InkWell(
                        onTap: item.enabled
                            ? () => Navigator.of(context)
                                .pop(_DropdownSelection<T>(item.value))
                            : null,
                        child: Opacity(
                          opacity: item.enabled ? 1.0 : 0.45,
                          child: Container(
                            color: isSelected
                                ? AppColors.primaryIndigo.withValues(
                                    alpha: isDark ? 0.22 : 0.08,
                                  )
                                : Colors.transparent,
                            padding: const EdgeInsets.symmetric(
                              horizontal: 14,
                              vertical: 12,
                            ),
                            child: Row(
                              children: [
                                Expanded(
                                  child: DefaultTextStyle.merge(
                                    style: textStyle.copyWith(
                                      fontWeight: isSelected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                    child: item.child,
                                  ),
                                ),
                                if (isSelected && width >= 140) ...[
                                  const SizedBox(width: 8),
                                  const Icon(
                                    Icons.check_rounded,
                                    size: 18,
                                    color: AppColors.primaryIndigo,
                                  ),
                                ],
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  ),
                ),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
