import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/json_helpers.dart';
import '../models/news.dart';
import '../providers/notification_provider.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import 'common.dart';
import 'dialogs.dart';

/// Zvonce sa brojem nepročitanih; klik otvara listu zadnjih notifikacija.
class NotificationBell extends StatefulWidget {
  const NotificationBell({super.key});

  @override
  State<NotificationBell> createState() => _NotificationBellState();
}

class _NotificationBellState extends State<NotificationBell> {
  final _menu = MenuController();
  late final _provider = context.read<NotificationProvider>();
  Future<SearchResult<AppNotification>>? _latest;

  @override
  void initState() {
    super.initState();
    _provider.addListener(_refreshOpenMenu);
  }

  @override
  void dispose() {
    _provider.removeListener(_refreshOpenMenu);
    super.dispose();
  }

  /// Otvorena lista se osvježava čim stigne nova notifikacija ili se neka označi pročitanom.
  void _refreshOpenMenu() {
    if (_menu.isOpen) _loadLatest();
  }

  void _loadLatest() => setState(() {
        _latest = _provider.get(pageSize: 6);
      });

  Future<void> _markAll() async {
    try {
      await _provider.markAllRead();
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationProvider>().unreadCount;
    return MenuAnchor(
      controller: _menu,
      alignmentOffset: const Offset(-300, 8),
      style: const MenuStyle(
        backgroundColor: WidgetStatePropertyAll(Colors.white),
        padding: WidgetStatePropertyAll(EdgeInsets.zero),
        shape: WidgetStatePropertyAll(RoundedRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10)))),
      ),
      menuChildren: [SizedBox(width: 380, child: _panel())],
      child: IconButton(
        tooltip: 'Notifikacije',
        onPressed: () {
          if (_menu.isOpen) return _menu.close();
          _loadLatest();
          _menu.open();
        },
        icon: Badge(
          isLabelVisible: unread > 0,
          backgroundColor: AppColors.danger,
          label: Text(unread > 99 ? '99+' : '$unread'),
          child: const Icon(Icons.notifications_none, color: AppColors.muted),
        ),
      ),
    );
  }

  Widget _panel() => Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
            child: Row(
              children: [
                const Expanded(child: Text('Notifikacije', style: TextStyle(fontWeight: FontWeight.w600))),
                TextButton(onPressed: _markAll, child: const Text('Označi sve pročitano')),
              ],
            ),
          ),
          const Divider(),
          if (_latest != null)
            FutureView(
              future: _latest!,
              onRetry: _loadLatest,
              builder: (result) => result.items.isEmpty
                  ? const EmptyState('Nemate notifikacija.', icon: Icons.notifications_none)
                  : Column(children: [for (final n in result.items) NotificationTile(n, compact: true, onOpened: _menu.close)]),
            ),
          const Divider(),
          TextButton(
            onPressed: () {
              _menu.close();
              openSection(context, AppSection.notifications);
            },
            child: const Text('Prikaži sve notifikacije'),
          ),
        ],
      );
}

/// Jedna notifikacija; klik je označi pročitanom i otvori povezani zapis.
class NotificationTile extends StatelessWidget {
  const NotificationTile(this.notification, {super.key, this.compact = false, this.onOpened});
  final AppNotification notification;
  final bool compact;
  final VoidCallback? onOpened;

  Future<void> _markRead(BuildContext context) async {
    try {
      await context.read<NotificationProvider>().markRead(notification.id);
    } catch (e) {
      if (context.mounted) showError(context, e);
    }
  }

  Future<void> _open(BuildContext context) async {
    final provider = context.read<NotificationProvider>();
    final navigator = Navigator.of(context);
    try {
      if (!notification.isRead) await provider.markRead(notification.id);
    } catch (e) {
      if (context.mounted) showError(context, e);
      return;
    }
    onOpened?.call();
    if (navigator.mounted) await openNotificationLink(navigator.context, notification);
  }

  @override
  Widget build(BuildContext context) {
    final n = notification;
    return Material(
      color: n.isRead ? Colors.white : AppColors.primary50,
      child: InkWell(
        onTap: () => _open(context),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.rowLine))),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(n.type.icon, size: 19, color: AppColors.primary),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(n.title, style: TextStyle(fontWeight: n.isRead ? FontWeight.w500 : FontWeight.w700, fontSize: 13)),
                    Text(n.body,
                        maxLines: compact ? 2 : null,
                        overflow: compact ? TextOverflow.ellipsis : null,
                        style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    const SizedBox(height: 2),
                    Text(Fmt.dateTime(n.createdAt),
                        style: const TextStyle(fontSize: 11.5, color: AppColors.faint)),
                  ],
                ),
              ),
              if (!n.isRead)
                IconButton(
                  tooltip: 'Označi pročitano',
                  visualDensity: VisualDensity.compact,
                  onPressed: () => _markRead(context),
                  icon: const Icon(Icons.mark_email_read_outlined, size: 17, color: AppColors.primary),
                ),
            ],
          ),
        ),
      ),
    );
  }
}
