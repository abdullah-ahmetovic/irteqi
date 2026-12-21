import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/news.dart';
import '../providers/notification_provider.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/dialogs.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Notifikacije učenika; nove stižu same preko SignalR-a. Dodir otvara povezani zapis.
class NotificationsScreen extends StatelessWidget {
  const NotificationsScreen({super.key});

  Future<void> _markAll(BuildContext context) async {
    try {
      await context.read<NotificationProvider>().markAllRead();
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<NotificationProvider>();
    final unread = context.watch<NotificationProvider>().unreadCount;
    return MasterScreen(
      section: AppSection.home,
      title: 'Notifikacije',
      isDetails: true,
      showBell: false,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 6, 8, 0),
            child: Row(
              children: [
                Expanded(child: Text(unread == 0 ? 'Sve je pročitano' : 'Nepročitanih: $unread', style: const TextStyle(color: AppColors.muted))),
                TextButton(onPressed: unread == 0 ? null : () => _markAll(context), child: const Text('Označi sve')),
              ],
            ),
          ),
          Expanded(
            child: PagedList<AppNotification>(
              load: (page) => provider.get(page: page, pageSize: 20),
              refreshOn: [provider],
              emptyText: 'Nemate notifikacija.',
              itemBuilder: _NotificationTile.new,
            ),
          ),
        ],
      ),
    );
  }
}

class _NotificationTile extends StatelessWidget {
  const _NotificationTile(this.notification);
  final AppNotification notification;

  Future<void> _markRead(BuildContext context) async {
    try {
      await context.read<NotificationProvider>().markRead(notification.id);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _open(BuildContext context) async {
    final navigator = Navigator.of(context);
    try {
      if (!notification.isRead) await context.read<NotificationProvider>().markRead(notification.id);
      if (navigator.mounted) await openNotificationLink(navigator.context, notification);
    } catch (e) {
      if (navigator.mounted) showError(navigator.context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: Material(
        color: n.isRead ? Colors.white : AppColors.primary50,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12), side: const BorderSide(color: AppColors.border)),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _open(context),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Icon(n.type.icon, size: 20, color: AppColors.primary),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700)),
                      Text(n.body, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                      const SizedBox(height: 3),
                      Text(Fmt.dateTime(n.createdAt),
                          style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                    ],
                  ),
                ),
                if (!n.isRead)
                  IconButton(
                    tooltip: 'Označi pročitano',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _markRead(context),
                    icon: const Icon(Icons.mark_email_read_outlined, size: 19, color: AppColors.primary),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
