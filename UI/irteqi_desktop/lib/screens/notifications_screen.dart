import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/news.dart';
import '../providers/notification_provider.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/notification_bell.dart';
import '../widgets/paged_table.dart';

/// Sve notifikacije prijavljenog korisnika.
class NotificationsScreen extends StatefulWidget {
  const NotificationsScreen({super.key});

  @override
  State<NotificationsScreen> createState() => _NotificationsScreenState();
}

class _NotificationsScreenState extends State<NotificationsScreen> {
  bool? _onlyUnread;

  Future<void> _markAll() async {
    try {
      await context.read<NotificationProvider>().markAllRead();
      if (mounted) showSuccess(context, 'Sve notifikacije su označene kao pročitane.');
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.read<NotificationProvider>();
    final unread = context.watch<NotificationProvider>().unreadCount;
    return MasterScreen(
      section: AppSection.notifications,
      title: 'Notifikacije',
      subtitle: unread == 0 ? 'Sve je pročitano' : 'Nepročitanih: $unread',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              FilterDropdown<bool>(
                label: 'Prikaz',
                allLabel: 'Sve',
                value: _onlyUnread,
                options: const {true: 'Nepročitane'},
                onChanged: (v) => setState(() => _onlyUnread = v),
              ),
              const Spacer(),
              ActionButton(
                label: 'Označi sve pročitano',
                icon: Icons.done_all,
                onPressed: _markAll,
                disabledReason: unread == 0 ? 'Nema nepročitanih notifikacija.' : null,
              ),
            ],
          ),
          const SizedBox(height: 14),
          PagedTable<AppNotification>(
            filter: _onlyUnread,
            refreshOn: provider,
            load: (page, size) => provider.get(filter: {'onlyUnread': _onlyUnread}, page: page, pageSize: size),
            emptyText: 'Nemate notifikacija.',
            columns: [TableColumnDef('Notifikacija', (n) => NotificationTile(n))],
          ),
        ],
      ),
    );
  }
}
