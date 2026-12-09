import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../l10n/l10n.dart';
import '../services/notification_api_service.dart';
import '../services/notification_inbox.dart';
import '../services/session_controller.dart';
import '../theme/app_theme.dart';
import '../widgets/empty_state.dart';
import '../widgets/error_banner.dart';
import 'agent/commande_details_screen.dart';
import 'business_client/order_details_screen.dart';

class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key, this.active = true, this.service});

  final bool active;
  final NotificationApiService? service;

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  late final NotificationApiService _notifService =
      widget.service ?? NotificationApiService();

  List<NotificationItem> _notifications = [];
  bool _isLoading = true;
  String? _error;

  bool get _live => widget.service == null;

  @override
  void initState() {
    super.initState();
    if (_live) {
      final inbox = NotificationInbox.instance;
      _notifications = inbox.items;
      _isLoading = !inbox.hasLoaded;
      inbox.addListener(_syncInbox);
    } else {
      _fetchNotifications(blocking: true);
    }
  }

  @override
  void dispose() {
    if (_live) NotificationInbox.instance.removeListener(_syncInbox);
    super.dispose();
  }

  @override
  void didUpdateWidget(NotificationsScreen oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.active && !oldWidget.active) {
      if (_live) {
        NotificationInbox.instance.refresh();
      } else {
        _fetchNotifications();
      }
    }
  }

  void _syncInbox() {
    final inbox = NotificationInbox.instance;
    if (!mounted) return;
    setState(() {
      _notifications = inbox.items;
      _isLoading = !inbox.hasLoaded;
      _error = inbox.hasError ? context.s.cannotLoadNotifications : null;
    });
  }

  Future<void> _fetchNotifications({bool blocking = false}) async {
    final showSpinner = blocking && _notifications.isEmpty;
    if (showSpinner && mounted) setState(() => _isLoading = true);
    try {
      final notifications = await _notifService.listNotifications();
      if (!mounted) return;
      setState(() {
        _notifications = notifications;
        _isLoading = false;
        _error = null;
      });
    } catch (e) {
      if (mounted) {
        setState(() {
          _isLoading = false;
          _error = context.s.cannotLoadNotifications;
        });
      }
    }
  }

  Future<void> _markAllRead() async {
    try {
      await _notifService.markAllRead();
      if (!mounted) return;
      if (_live) {
        NotificationInbox.instance.markAllReadLocal();
      } else {
        setState(() {
          _notifications = [
            for (final item in _notifications) item.copyWith(isRead: true),
          ];
        });
      }
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.allMarkedRead)),
      );
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.cannotMarkRead)),
      );
    }
  }

  Future<void> _markRead(NotificationItem notif, int index) async {
    if (notif.isRead) return;
    try {
      await _notifService.markRead(notif.id);
      if (!mounted) return;
      if (_live) {
        NotificationInbox.instance.markReadLocal(notif.id);
      } else if (mounted) {
        setState(() {
          _notifications[index] = notif.copyWith(isRead: true);
        });
      }
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(context.s.cannotMarkRead)),
      );
    }
  }

  Future<void> _open(NotificationItem notif, int index) async {
    await _markRead(notif, index);
    final orderId = notif.orderId;
    if (orderId == null || orderId.isEmpty || !mounted) return;
    final role = SessionController.instance.role;
    final page = role == 'business_client'
        ? OrderDetailsScreen(orderId: orderId)
        : CommandeDetailsScreen(commandeId: orderId);
    await Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  Future<void> _deleteNotification(String id, int index) async {
    try {
      await _notifService.deleteNotification(id);
      if (!mounted) return;
      if (_live) {
        NotificationInbox.instance.removeLocal(id);
      } else if (mounted) {
        setState(() => _notifications.removeAt(index));
      }
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text(context.s.notificationDeleted)));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(context.s.cannotDeleteNotification),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Column(
        children: [
          if (_isLoading) const LinearProgressIndicator(minHeight: 2),
          Expanded(child: _body()),
        ],
      ),
    );
  }

  Widget _body() {
    if (_error != null && _notifications.isEmpty) {
      return ErrorBanner(
        message: _error!,
        onRetry: () => _live
            ? NotificationInbox.instance.refresh()
            : _fetchNotifications(blocking: true),
      );
    }
    if (_notifications.isEmpty) {
      if (_isLoading) return const SizedBox.shrink();
      return EmptyState(
        message: context.s.notificationsNone,
        icon: Icons.notifications_off_outlined,
      );
    }
    final unread = _notifications.any((item) => !item.isRead);
    return Column(
      children: [
        if (unread)
          Align(
            alignment: AlignmentDirectional.centerEnd,
            child: TextButton.icon(
              onPressed: _markAllRead,
              icon: const Icon(Icons.done_all, size: 18),
              label: Text(context.s.markAllRead),
            ),
          ),
        Expanded(
          child: RefreshIndicator(
      color: AppColors.brand,
      onRefresh: _live ? NotificationInbox.instance.refresh : _fetchNotifications,
      child: ListView.builder(
        padding: const EdgeInsets.all(12),
        itemCount: _notifications.length,
        itemBuilder: (context, index) {
          final notif = _notifications[index];

          return Dismissible(
            key: Key(notif.id),
            direction: DismissDirection.endToStart,
            background: Container(
              decoration: BoxDecoration(
                color: AppColors.error,
                borderRadius: BorderRadius.circular(16),
              ),
              alignment: Alignment.centerRight,
              padding: const EdgeInsets.symmetric(horizontal: 20),
              child: const Icon(
                Icons.delete_outline,
                color: Colors.white,
                size: 28,
              ),
            ),
            onDismissed: (_) => _deleteNotification(notif.id, index),
            child: Container(
              margin: const EdgeInsets.only(bottom: 10),
              decoration: WebSurfaces.card(radius: 16).copyWith(
                color: notif.isRead
                    ? Colors.white
                    : AppColors.brand.withValues(alpha: 0.05),
              ),
              child: ListTile(
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 8,
                  horizontal: 14,
                ),
                leading: CircleAvatar(
                  backgroundColor: notif.isRead
                      ? AppColors.field
                      : AppColors.brand,
                  child: Icon(
                    Icons.notifications_outlined,
                    color: notif.isRead
                        ? AppColors.textMedium
                        : Colors.white,
                  ),
                ),
                title: Text(
                  notif.title,
                  style: TextStyle(
                    fontWeight: FontWeight.w800,
                    fontSize: 15,
                    color: notif.isRead
                        ? AppColors.textMedium
                        : AppColors.espresso,
                  ),
                ),
                subtitle: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const SizedBox(height: 4),
                    Text(
                      notif.body,
                      style: const TextStyle(
                        fontSize: 14,
                        color: AppColors.textMedium,
                      ),
                    ),
                    const SizedBox(height: 6),
                    Text(
                      DateFormat('dd MMM yyyy, HH:mm').format(notif.sentAt),
                      style: const TextStyle(
                        fontSize: 12,
                        color: AppColors.textLight,
                      ),
                    ),
                  ],
                ),
                trailing: notif.isRead
                    ? const Icon(
                        Icons.check_circle_outline,
                        color: AppColors.textLight,
                      )
                    : const Icon(
                        Icons.circle,
                        color: AppColors.brand,
                        size: 10,
                      ),
                onTap: () => _open(notif, index),
              ),
            ),
          );
        },
      ),
          ),
        ),
      ],
    );
  }
}
