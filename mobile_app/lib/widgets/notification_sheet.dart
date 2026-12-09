import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';
import '../providers/notification_provider.dart';
import '../services/notification_service.dart';
import '../core/constants/app_colors.dart';
import '../core/theme/app_typography.dart';
import 'confirm_dialog.dart';

class NotificationSheet extends StatelessWidget {
  const NotificationSheet({super.key});

  static bool _isOpen = false;

  static Future<void> show(BuildContext context) {
    if (_isOpen) return Future.value();
    _isOpen = true;
    final isDark = Theme.of(context).brightness == Brightness.dark;
    return showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => Container(
        decoration: BoxDecoration(
          color: AppColors.surface(isDark),
          borderRadius: const BorderRadius.vertical(top: Radius.circular(24)),
          border: Border.all(
            color: AppColors.border(isDark),
            width: 1,
          ),
        ),
        child: const NotificationSheet(),
      ),
    ).whenComplete(() {
      _isOpen = false;
    });
  }

  String _formatTime(DateTime date) {
    final now = DateTime.now();
    final diff = now.difference(date);
    if (diff.inMinutes < 1) return 'Just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes}m ago';
    if (diff.inHours < 24) return '${diff.inHours}h ago';
    if (diff.inDays < 7) return '${diff.inDays}d ago';
    return DateFormat('MMM dd').format(date);
  }

  IconData _getIconForType(String type) {
    switch (type) {
      case 'security_low_balance':
      case 'weekly_low_balance':
        return Icons.security_rounded;
      case 'overdraft':
        return Icons.warning_amber_rounded;
      case 'daily_summary':
      case 'weekly_summary':
        return Icons.insert_chart_outlined_rounded;
      case 'high_expense':
      case 'expense':
        return Icons.trending_down_rounded;
      case 'income':
        return Icons.trending_up_rounded;
      case 'transfer':
        return Icons.swap_horiz_rounded;
      case 'daily_7pm':
        return Icons.schedule_rounded;
      default:
        return Icons.notifications_none_rounded;
    }
  }

  Color _getColorForSeverity(String severity, bool isDark) {
    switch (severity) {
      case 'danger':
      case 'warning':
        return AppColors.expense(isDark);
      case 'success':
        return AppColors.income(isDark);
      case 'info':
      default:
        return AppColors.accent(isDark);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDark = Theme.of(context).brightness == Brightness.dark;
    final notifProv = context.watch<NotificationProvider>();
    final notifications = notifProv.notifications;
    final unreadCount = notifProv.unreadCount;

    return DraggableScrollableSheet(
      initialChildSize: 0.80,
      minChildSize: 0.35,
      maxChildSize: 1.00,
      expand: false,
      builder: (context, scrollController) {
        return Column(
          children: [
            // Handle bar
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12, bottom: 8),
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: isDark ? const Color(0xFF334155) : const Color(0xFFCBD5E1),
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),

            // Header
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 16, 12),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(8),
                    decoration: BoxDecoration(
                      color: AppColors.accentTint(isDark),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(
                      Icons.notifications_rounded,
                      size: 20,
                      color: AppColors.accent(isDark),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Text(
                    'Notifications',
                    style: AppTypography.sectionTitle(
                      fontSize: 18,
                      color: AppColors.textMain(isDark),
                    ),
                  ),
                  if (unreadCount > 0) ...[
                    const SizedBox(width: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                      decoration: BoxDecoration(
                        color: AppColors.expenseTint(isDark),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: AppColors.expense(isDark).withValues(alpha: 0.35),
                        ),
                      ),
                      child: Text(
                        '$unreadCount new',
                        style: TextStyle(
                          fontSize: 11.5,
                          fontWeight: FontWeight.w700,
                          color: AppColors.expense(isDark),
                        ),
                      ),
                    ),
                  ],
                  const Spacer(),

                  // Mark all read button
                  if (unreadCount > 0)
                    IconButton(
                      tooltip: 'Mark all as read',
                      icon: Icon(
                        Icons.done_all_rounded,
                        size: 20,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                      onPressed: () => notifProv.markAllAsRead(),
                    ),

                  // Clear all button (requires explicit confirmation so old notifications aren't wiped accidentally)
                  if (notifications.isNotEmpty)
                    IconButton(
                      tooltip: 'Clear all',
                      icon: Icon(
                        Icons.delete_sweep_outlined,
                        size: 20,
                        color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                      ),
                      onPressed: () async {
                        final confirmed = await ConfirmDialog.show(
                          context: context,
                          title: 'Clear All Notifications?',
                          message:
                              'This will permanently clear all notifications from your history.',
                          confirmLabel: 'Clear All',
                          isDestructive: true,
                        );
                        if (confirmed) {
                          await notifProv.clearAll();
                        }
                      },
                    ),

                  IconButton(
                    tooltip: 'Close',
                    icon: Icon(
                      Icons.close_rounded,
                      size: 20,
                      color: isDark ? const Color(0xFF94A3B8) : const Color(0xFF64748B),
                    ),
                    onPressed: () => Navigator.of(context).pop(),
                  ),
                ],
              ),
            ),

            Divider(
              height: 1,
              color: isDark ? const Color(0xFF1E293B) : const Color(0xFFF1F5F9),
            ),

            // Content
            Expanded(
              child: notifications.isEmpty
                  ? Center(
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Container(
                            padding: const EdgeInsets.all(16),
                            decoration: BoxDecoration(
                              color: isDark
                                  ? const Color(0xFF1E293B).withValues(alpha: 0.5)
                                  : const Color(0xFFF1F5F9),
                              shape: BoxShape.circle,
                            ),
                            child: Icon(
                              Icons.notifications_off_outlined,
                              size: 36,
                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            "You're all caught up!",
                            style: TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w600,
                              color: isDark ? Colors.white : const Color(0xFF0F172A),
                            ),
                          ),
                          const SizedBox(height: 4),
                          Text(
                            'No notifications at the moment.',
                            style: TextStyle(
                              fontSize: 13,
                              color: isDark ? const Color(0xFF64748B) : const Color(0xFF94A3B8),
                            ),
                          ),
                        ],
                      ),
                    )
                  : ListView.separated(
                      controller: scrollController,
                      padding: EdgeInsets.fromLTRB(
                        16,
                        8,
                        16,
                        MediaQuery.paddingOf(context).bottom + 16,
                      ),
                      itemCount: notifications.length,
                      separatorBuilder: (_, index) => const SizedBox(height: 6),
                      itemBuilder: (context, index) {
                        final notif = notifications[index];
                        final accentColor = _getColorForSeverity(notif.severity, isDark);
                        final icon = _getIconForType(notif.type);

                        return Dismissible(
                          key: Key('notif_${notif.id}'),
                          direction: DismissDirection.endToStart,
                          confirmDismiss: (_) => ConfirmDialog.show(
                            context: context,
                            title: 'Delete Notification?',
                            message:
                                'Remove "${notif.title}" from your notification history?',
                            confirmLabel: 'Delete',
                            isDestructive: true,
                          ),
                          background: Container(
                            alignment: Alignment.centerRight,
                            padding: const EdgeInsets.only(right: 16),
                            decoration: BoxDecoration(
                              color: const Color(0xFFEF4444).withValues(alpha: 0.15),
                              borderRadius: BorderRadius.circular(14),
                            ),
                            child: const Icon(Icons.delete_outline, color: Color(0xFFEF4444)),
                          ),
                          onDismissed: (_) {
                            notifProv.deleteNotification(notif.id);
                          },
                          child: InkWell(
                            onTap: () {
                              if (!notif.read) {
                                notifProv.markAsRead(notif.id);
                              }
                              final isQuickAddPrompt = notif.type == 'daily_7pm' ||
                                  notif.metadata?['action'] ==
                                      NotificationService.openAddTransactionPayload;
                              if (isQuickAddPrompt) {
                                Navigator.of(context).pop();
                                NotificationService.instance
                                    .triggerNotificationAction(
                                  NotificationService.openAddTransactionPayload,
                                );
                              }
                            },
                            borderRadius: BorderRadius.circular(14),
                            child: Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: notif.read
                                    ? (isDark ? const Color(0xFF090D16) : const Color(0xFFF8FAFC))
                                    : (isDark
                                        ? const Color(0xFF1E293B).withValues(alpha: 0.7)
                                        : Colors.white),
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                  color: notif.read
                                      ? (isDark ? const Color(0xFF1E293B) : const Color(0xFFE2E8F0))
                                      : accentColor.withValues(alpha: 0.35),
                                  width: notif.read ? 1 : 1.5,
                                ),
                              ),
                              child: Row(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  // Icon badge
                                  Container(
                                    padding: const EdgeInsets.all(8),
                                    decoration: BoxDecoration(
                                      color: accentColor.withValues(alpha: 0.12),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(icon, size: 18, color: accentColor),
                                  ),
                                  const SizedBox(width: 12),

                                  // Content
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Row(
                                          children: [
                                            Expanded(
                                              child: Text(
                                                notif.title,
                                                style: TextStyle(
                                                  fontSize: 13,
                                                  fontWeight: notif.read
                                                      ? FontWeight.w600
                                                      : FontWeight.w700,
                                                  color: isDark
                                                      ? Colors.white
                                                      : const Color(0xFF0F172A),
                                                ),
                                              ),
                                            ),
                                            const SizedBox(width: 6),
                                            Text(
                                              _formatTime(notif.createdAt),
                                              style: TextStyle(
                                                fontSize: 11,
                                                color: isDark
                                                    ? const Color(0xFF64748B)
                                                    : const Color(0xFF94A3B8),
                                              ),
                                            ),
                                            if (!notif.read) ...[
                                              const SizedBox(width: 6),
                                              Container(
                                                width: 7,
                                                height: 7,
                                                decoration: BoxDecoration(
                                                  color: accentColor,
                                                  shape: BoxShape.circle,
                                                ),
                                              ),
                                            ],
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          notif.message,
                                          style: TextStyle(
                                            fontSize: 12,
                                            height: 1.35,
                                            color: isDark
                                                ? const Color(0xFF94A3B8)
                                                : const Color(0xFF64748B),
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ),
                        );
                      },
                    ),
            ),
          ],
        );
      },
    );
  }
}
