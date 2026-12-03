import 'package:flutter/material.dart';

/// Ghost-free, real-time finger-tracking horizontal swipe container for switching
/// between calendar months.
///
/// Swipe behavior (consistent with Transactions page):
/// - Dragging finger left-to-right pulls in the previous (past) month from the left edge.
/// - Dragging finger right-to-left pulls in the next (future) month from the right edge.
class MonthSwipeContainer extends StatefulWidget {
  final DateTime selectedMonth;
  final ValueChanged<DateTime> onMonthChanged;
  final Widget Function(BuildContext context, DateTime month) builder;
  final Color backgroundColor;

  const MonthSwipeContainer({
    super.key,
    required this.selectedMonth,
    required this.onMonthChanged,
    required this.builder,
    required this.backgroundColor,
  });

  @override
  State<MonthSwipeContainer> createState() => _MonthSwipeContainerState();
}

class _MonthSwipeContainerState extends State<MonthSwipeContainer>
    with SingleTickerProviderStateMixin {
  late AnimationController _controller;

  double _dragX = 0.0;
  double _animFromX = 0.0;
  double _animToX = 0.0;
  double _viewportWidth = 1.0;

  DateTime? _incomingMonth;
  bool _isDragging = false;
  bool _isAnimating = false;
  DateTime? _lastSwipeCommittedMonth;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(_onTick);
    _controller.addStatusListener(_onAnimStatus);
  }

  @override
  void didUpdateWidget(covariant MonthSwipeContainer oldWidget) {
    super.didUpdateWidget(oldWidget);
    final oldM = DateTime(oldWidget.selectedMonth.year, oldWidget.selectedMonth.month);
    final newM = DateTime(widget.selectedMonth.year, widget.selectedMonth.month);

    if (oldM != newM) {
      // If change originated from our own swipe commit, it is already positioned at x = 0.
      if (_lastSwipeCommittedMonth == newM) {
        _lastSwipeCommittedMonth = null;
        return;
      }

      // Triggered externally (e.g. arrow button or "Jump to Current Month")
      final width = _viewportWidth > 1.0 ? _viewportWidth : 360.0;
      final goingToPrev = newM.isBefore(oldM);
      _incomingMonth = oldM; // Outgoing content slides away
      _isDragging = false;
      _isAnimating = true;
      // Slide new month smoothly in from left (-width -> 0) or right (+width -> 0)
      _animFromX = goingToPrev ? -width : width;
      _animToX = 0.0;
      _dragX = _animFromX;
      _controller.forward(from: 0.0);
    }
  }

  void _onTick() {
    if (!mounted) return;
    final t = Curves.easeOutCubic.transform(_controller.value);
    setState(() {
      _dragX = _animFromX + (_animToX - _animFromX) * t;
    });
  }

  void _onAnimStatus(AnimationStatus status) {
    if (status != AnimationStatus.completed || !mounted) return;

    final pendingCommit = _pendingCommitMonth;
    _pendingCommitMonth = null;

    if (pendingCommit != null) {
      _lastSwipeCommittedMonth = pendingCommit;
      setState(() {
        _isAnimating = false;
        _isDragging = false;
        _dragX = 0.0;
        _incomingMonth = null;
      });
      widget.onMonthChanged(pendingCommit);
    } else {
      setState(() {
        _isAnimating = false;
        _isDragging = false;
        _dragX = 0.0;
        _incomingMonth = null;
      });
    }
  }

  DateTime? _pendingCommitMonth;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _handleDragStart(DragStartDetails details) {
    if (_isAnimating) {
      _controller.stop();
      _pendingCommitMonth = null;
      _isAnimating = false;
    }
    setState(() {
      _isDragging = true;
      _dragX = 0.0;
      _incomingMonth = null;
    });
  }

  void _handleDragUpdate(DragUpdateDetails details) {
    setState(() {
      _dragX = (_dragX + details.delta.dx).clamp(-_viewportWidth, _viewportWidth);
      if (_dragX > 0) {
        _incomingMonth = DateTime(widget.selectedMonth.year, widget.selectedMonth.month - 1);
      } else if (_dragX < 0) {
        _incomingMonth = DateTime(widget.selectedMonth.year, widget.selectedMonth.month + 1);
      } else {
        _incomingMonth = null;
      }
    });
  }

  void _handleDragEnd(DragEndDetails details) {
    final width = _viewportWidth > 1.0 ? _viewportWidth : 360.0;
    final velocity = details.primaryVelocity ?? 0.0;

    final prevMonth = DateTime(widget.selectedMonth.year, widget.selectedMonth.month - 1);
    final nextMonth = DateTime(widget.selectedMonth.year, widget.selectedMonth.month + 1);

    final goPrev = _dragX > width * 0.22 || (velocity > 260 && _dragX >= 0);
    final goNext = _dragX < -width * 0.22 || (velocity < -260 && _dragX <= 0);

    if (goPrev) {
      _incomingMonth = prevMonth;
      _pendingCommitMonth = prevMonth;
      _animFromX = _dragX;
      _animToX = width;
    } else if (goNext) {
      _incomingMonth = nextMonth;
      _pendingCommitMonth = nextMonth;
      _animFromX = _dragX;
      _animToX = -width;
    } else {
      _pendingCommitMonth = null;
      _animFromX = _dragX;
      _animToX = 0.0;
    }

    _isDragging = false;
    _isAnimating = true;
    _controller.forward(from: 0.0);
  }

  void _handleDragCancel() {
    _pendingCommitMonth = null;
    _animFromX = _dragX;
    _animToX = 0.0;
    _isDragging = false;
    _isAnimating = true;
    _controller.forward(from: 0.0);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        _viewportWidth = constraints.maxWidth.isFinite && constraints.maxWidth > 0
            ? constraints.maxWidth
            : MediaQuery.of(context).size.width;

        final showAdjacent =
            (_isDragging || _isAnimating) && _incomingMonth != null && _dragX.abs() > 0.5;

        // Calculate clean non-overlapping offsets for the two solid opaque pages
        final bool isProgrammaticSlideIn =
            _isAnimating && _pendingCommitMonth == null && _incomingMonth != null && _animToX == 0.0 && _animFromX.abs() > 1.0;

        double currentOffset;
        double adjacentOffset;
        DateTime currentMonth;
        DateTime? adjacentMonth = _incomingMonth;

        if (isProgrammaticSlideIn) {
          // widget.selectedMonth is sliding in from _animFromX -> 0; old (_incomingMonth) slides out 0 -> -_animFromX
          currentMonth = widget.selectedMonth;
          currentOffset = _dragX;
          final dir = _animFromX > 0 ? 1.0 : -1.0;
          adjacentOffset = _dragX - dir * _viewportWidth;
        } else {
          // Live swipe or snap-back: widget.selectedMonth shifts by _dragX; _incomingMonth sits beside it edge-to-edge
          currentMonth = widget.selectedMonth;
          currentOffset = _dragX;
          adjacentOffset = _dragX >= 0 ? _dragX - _viewportWidth : _dragX + _viewportWidth;
        }

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onHorizontalDragStart: _handleDragStart,
          onHorizontalDragUpdate: _handleDragUpdate,
          onHorizontalDragEnd: _handleDragEnd,
          onHorizontalDragCancel: _handleDragCancel,
          child: ClipRect(
            child: Stack(
              children: [
                Transform.translate(
                  offset: Offset(currentOffset, 0),
                  child: ColoredBox(
                    color: widget.backgroundColor,
                    child: KeyedSubtree(
                      key: ValueKey('swipe_page_${currentMonth.year}_${currentMonth.month}'),
                      child: widget.builder(context, currentMonth),
                    ),
                  ),
                ),
                if (showAdjacent && adjacentMonth != null)
                  Positioned(
                    top: 0,
                    left: 0,
                    right: 0,
                    child: Transform.translate(
                      offset: Offset(adjacentOffset, 0),
                      child: ColoredBox(
                        color: widget.backgroundColor,
                        child: KeyedSubtree(
                          key: ValueKey('swipe_adj_${adjacentMonth.year}_${adjacentMonth.month}'),
                          child: widget.builder(context, adjacentMonth),
                        ),
                      ),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
