import 'package:flutter/material.dart';
import '../core/constants/app_colors.dart';

/// Descriptor for a single tab entry in [SwipeableBottomNavBar].
class NavTabItem {
  final IconData icon;
  final String label;

  const NavTabItem({
    required this.icon,
    required this.label,
  });
}

/// Bottom navigation bar that supports both taps and horizontal swipe gestures
/// (right-to-left advances to the next tab on the right; left-to-right moves
/// back to the tab on the left) while animating a sliding highlight pill synced
/// directly with [pageController].
class SwipeableBottomNavBar extends StatefulWidget {
  final PageController pageController;
  final ValueNotifier<int> tabIndexNotifier;
  final List<NavTabItem> items;
  final ValueChanged<int> onTabTapped;
  final VoidCallback? onBeforeHorizontalDrag;
  final ValueChanged<int>? onHorizontalDragSettled;
  final bool isDark;

  const SwipeableBottomNavBar({
    super.key,
    required this.pageController,
    required this.tabIndexNotifier,
    required this.items,
    required this.onTabTapped,
    this.onBeforeHorizontalDrag,
    this.onHorizontalDragSettled,
    required this.isDark,
  });

  @override
  State<SwipeableBottomNavBar> createState() => _SwipeableBottomNavBarState();
}

class _SwipeableBottomNavBarState extends State<SwipeableBottomNavBar> {
  int _dragStartPage = 0;
  double _dragTotalDx = 0;

  double _currentPageOffset() {
    final maxPage = (widget.items.length - 1).toDouble();
    final controller = widget.pageController;
    if (controller.hasClients &&
        controller.position.hasContentDimensions &&
        controller.page != null) {
      return controller.page!.clamp(0.0, maxPage);
    }
    return widget.tabIndexNotifier.value.toDouble().clamp(0.0, maxPage);
  }

  void _handleHorizontalDragStart(DragStartDetails details) {
    widget.onBeforeHorizontalDrag?.call();
    _dragStartPage = _currentPageOffset().round().clamp(0, widget.items.length - 1);
    _dragTotalDx = 0;
  }

  void _handleHorizontalDragUpdate(DragUpdateDetails details) {
    _dragTotalDx += details.delta.dx;
    final controller = widget.pageController;
    if (!controller.hasClients || !controller.position.hasContentDimensions) {
      return;
    }
    final position = controller.position;
    final nextPixels = (position.pixels - details.delta.dx).clamp(
      position.minScrollExtent,
      position.maxScrollExtent,
    );
    position.jumpTo(nextPixels);
  }

  void _handleHorizontalDragEnd(DragEndDetails details) {
    final maxIndex = widget.items.length - 1;
    final controller = widget.pageController;
    final viewportWidth = (controller.hasClients &&
            controller.position.hasViewportDimension &&
            controller.position.viewportDimension > 0)
        ? controller.position.viewportDimension
        : (context.size?.width ?? 360.0);

    final currentOffset = _currentPageOffset();
    final roundedPage = currentOffset.round().clamp(0, maxIndex);
    final velocity = details.primaryVelocity ?? 0.0;

    int targetPage = roundedPage;
    if (velocity < -180) {
      // Swiped right-to-left: advance to the page on the right.
      targetPage =
          (roundedPage > _dragStartPage ? roundedPage : _dragStartPage + 1)
              .clamp(0, maxIndex);
    } else if (velocity > 180) {
      // Swiped left-to-right: move to the page on the left.
      targetPage =
          (roundedPage < _dragStartPage ? roundedPage : _dragStartPage - 1)
              .clamp(0, maxIndex);
    } else if (roundedPage == _dragStartPage) {
      final threshold = (viewportWidth * 0.12).clamp(40.0, 88.0);
      if (_dragTotalDx <= -threshold) {
        targetPage = (_dragStartPage + 1).clamp(0, maxIndex);
      } else if (_dragTotalDx >= threshold) {
        targetPage = (_dragStartPage - 1).clamp(0, maxIndex);
      }
    }

    _settleToPage(targetPage);
  }

  void _handleHorizontalDragCancel() {
    final targetPage =
        _currentPageOffset().round().clamp(0, widget.items.length - 1);
    _settleToPage(targetPage);
  }

  void _settleToPage(int targetPage) {
    if (widget.tabIndexNotifier.value != targetPage) {
      widget.tabIndexNotifier.value = targetPage;
    }
    final controller = widget.pageController;
    if (controller.hasClients) {
      controller
          .animateToPage(
            targetPage,
            duration: const Duration(milliseconds: 280),
            curve: Curves.easeOutCubic,
          )
          .whenComplete(() {
            if (!mounted) return;
            widget.onHorizontalDragSettled?.call(targetPage);
          });
    } else {
      widget.onHorizontalDragSettled?.call(targetPage);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = widget.isDark;
    final barBgColor = AppColors.navBar(isDark);
    final unselectedColor = AppColors.textHint(isDark);
    final selectedLabelColor = AppColors.accent(isDark);
    final clampedScale =
        MediaQuery.textScalerOf(context).clamp(minScaleFactor: 0.9, maxScaleFactor: 1.15);

    return Container(
      decoration: BoxDecoration(
        color: barBgColor,
        border: Border(
          top: BorderSide(
            color: AppColors.border(isDark),
            width: 1,
          ),
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withValues(alpha: isDark ? 0.25 : 0.04),
            blurRadius: 12,
            offset: const Offset(0, -2),
          ),
        ],
      ),
      child: SafeArea(
        top: false,
        child: MediaQuery(
          data: MediaQuery.of(context).copyWith(textScaler: clampedScale),
          child: GestureDetector(
            key: const ValueKey('bottom_nav_swipe_detector'),
            behavior: HitTestBehavior.opaque,
            onHorizontalDragStart: _handleHorizontalDragStart,
            onHorizontalDragUpdate: _handleHorizontalDragUpdate,
            onHorizontalDragEnd: _handleHorizontalDragEnd,
            onHorizontalDragCancel: _handleHorizontalDragCancel,
            child: SizedBox(
              height: 68,
              child: LayoutBuilder(
              builder: (context, constraints) {
                final count = widget.items.length;
                final slotWidth =
                    count > 0 ? constraints.maxWidth / count : 0.0;
                final pillWidth = (slotWidth - 16).clamp(38.0, 58.0);

                return Stack(
                  children: [
                    Center(
                      child: AnimatedBuilder(
                        animation: Listenable.merge([
                          widget.pageController,
                          widget.tabIndexNotifier,
                        ]),
                        builder: (_, _) {
                          final pageOffset = _currentPageOffset();
                          final pillLeft =
                              ((pageOffset + 0.5) * slotWidth) - (pillWidth / 2);

                          return Column(
                            mainAxisSize: MainAxisSize.min,
                            mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            SizedBox(
                              height: 30,
                              child: Stack(
                                children: [
                                  Positioned(
                                    key: const ValueKey('bottom_nav_active_pill'),
                                    left: pillLeft,
                                    top: 0,
                                    width: pillWidth,
                                    height: 30,
                                    child: DecoratedBox(
                                      decoration: BoxDecoration(
                                        gradient: AppColors.primaryGradient,
                                        borderRadius: BorderRadius.circular(14),
                                        boxShadow: [
                                          BoxShadow(
                                            color: AppColors.primaryIndigo
                                                .withValues(
                                                    alpha: isDark ? 0.35 : 0.25),
                                            blurRadius: 8,
                                            offset: const Offset(0, 2),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  Row(
                                    children: List.generate(count, (i) {
                                      final weight =
                                          (1.0 - (pageOffset - i).abs())
                                              .clamp(0.0, 1.0);
                                      return Expanded(
                                        child: Center(
                                          child: Icon(
                                            widget.items[i].icon,
                                            size: 22,
                                            color: Color.lerp(
                                              unselectedColor,
                                              Colors.white,
                                              weight,
                                            ),
                                          ),
                                        ),
                                      );
                                    }),
                                  ),
                                ],
                              ),
                            ),
                            const SizedBox(height: 4),
                            Row(
                              children: List.generate(count, (i) {
                                final weight =
                                    (1.0 - (pageOffset - i).abs())
                                        .clamp(0.0, 1.0);
                                return Expanded(
                                  child: Padding(
                                    padding: const EdgeInsets.symmetric(
                                      horizontal: 4,
                                    ),
                                    child: Center(
                                      child: FittedBox(
                                        fit: BoxFit.scaleDown,
                                        child: Text(
                                          widget.items[i].label,
                                          maxLines: 1,
                                          softWrap: false,
                                          style: TextStyle(
                                            fontSize: 11.5,
                                            fontWeight: weight >= 0.5
                                                ? FontWeight.w700
                                                : FontWeight.w500,
                                            color: Color.lerp(
                                              unselectedColor,
                                              selectedLabelColor,
                                              weight,
                                            ),
                                            letterSpacing: -0.2,
                                          ),
                                        ),
                                      ),
                                    ),
                                  ),
                                );
                              }),
                            ),
                          ],
                        );
                      },
                    ),
                    ),
                    Positioned.fill(
                      child: Row(
                        children: List.generate(count, (i) {
                          return Expanded(
                            child: Semantics(
                              button: true,
                              label: widget.items[i].label,
                              child: Material(
                                color: Colors.transparent,
                                child: InkWell(
                                  key: ValueKey('bottom_nav_item_$i'),
                                  onTap: () => widget.onTabTapped(i),
                                  splashColor: AppColors.primaryIndigo
                                      .withValues(alpha: 0.1),
                                  highlightColor: Colors.transparent,
                                  child: const SizedBox.expand(),
                                ),
                              ),
                            ),
                          );
                        }),
                      ),
                    ),
                  ],
                );
              },
            ),
          ),
        ),
      ),
      ),
    );
  }
}

/// Top-level tab [PageView] that smoothly slides between pages on center swipes
/// for tabs other than [lockedCenterSwipeIndex] (Transactions), while keeping
/// center swipes locked on [lockedCenterSwipeIndex] so inner horizontal views
/// (month swiping) receive all center swipe gestures.
class SwipeableTabPageView extends StatelessWidget {
  final PageController pageController;
  final ValueNotifier<int> tabIndexNotifier;
  final ValueNotifier<bool> lockCenterSwipeNotifier;
  final List<Widget> screens;
  final int lockedCenterSwipeIndex;
  final bool keepAlive;

  const SwipeableTabPageView({
    super.key,
    required this.pageController,
    required this.tabIndexNotifier,
    required this.lockCenterSwipeNotifier,
    required this.screens,
    this.lockedCenterSwipeIndex = 1,
    this.keepAlive = true,
  });

  @override
  Widget build(BuildContext context) {
    return NotificationListener<ScrollNotification>(
      onNotification: (notification) {
        if (notification.depth != 0) return false;
        if (notification is ScrollEndNotification) {
          final maxIndex = screens.length - 1;
          final settled = (pageController.hasClients &&
                  pageController.position.hasContentDimensions &&
                  pageController.page != null
              ? pageController.page!
              : tabIndexNotifier.value.toDouble())
              .round()
              .clamp(0, maxIndex);
          if (tabIndexNotifier.value != settled) {
            tabIndexNotifier.value = settled;
          }
          final shouldLock = settled == lockedCenterSwipeIndex;
          if (lockCenterSwipeNotifier.value != shouldLock) {
            lockCenterSwipeNotifier.value = shouldLock;
          }
        }
        return false;
      },
      child: ValueListenableBuilder<bool>(
        valueListenable: lockCenterSwipeNotifier,
        builder: (_, isCenterLocked, _) => PageView(
          key: const ValueKey('main_tab_page_view'),
          controller: pageController,
          physics: isCenterLocked
              ? const NeverScrollableScrollPhysics()
              : const PageScrollPhysics(),
          onPageChanged: (index) {
            if (tabIndexNotifier.value != index) {
              tabIndexNotifier.value = index;
            }
          },
          children: screens
              .map((s) => keepAlive ? _KeepAliveTabPage(child: s) : s)
              .toList(),
        ),
      ),
    );
  }
}

class _KeepAliveTabPage extends StatefulWidget {
  final Widget child;
  const _KeepAliveTabPage({required this.child});

  @override
  State<_KeepAliveTabPage> createState() => _KeepAliveTabPageState();
}

class _KeepAliveTabPageState extends State<_KeepAliveTabPage>
    with AutomaticKeepAliveClientMixin {
  @override
  bool get wantKeepAlive => true;

  @override
  Widget build(BuildContext context) {
    super.build(context);
    return widget.child;
  }
}
