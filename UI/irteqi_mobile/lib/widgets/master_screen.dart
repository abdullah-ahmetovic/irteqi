import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../screens/notifications_screen.dart';
import '../utils/app_theme.dart';
import '../utils/navigation.dart';
import 'dialogs.dart';

/// Okvir svih ekrana poslije prijave: naslov, zvonce i donji meni.
class MasterScreen extends StatelessWidget {
  const MasterScreen({
    super.key,
    required this.section,
    required this.title,
    required this.child,
    this.isDetails = false,
    this.showBell = true,
    this.confirmLeave,
  });

  /// Stavka menija kojoj ekran pripada.
  final AppSection section;
  final String title;
  final Widget child;

  /// Podekran ima strelicu „Nazad“.
  final bool isDetails, showBell;

  /// Pita korisnika prije napuštanja ekrana (npr. snimak koji nije predan).
  final Future<bool> Function()? confirmLeave;

  @override
  Widget build(BuildContext context) {
    // Plan i termini su dostupni tek kad je upis odobren.
    final isEnrolled = context.watch<EnrollmentProvider>().isEnrolled;
    return PopScope(
      canPop: confirmLeave == null,
      onPopInvokedWithResult: (didPop, _) async {
        if (!didPop && await confirmLeave!() && context.mounted) Navigator.of(context).pop();
      },
      child: Scaffold(
        appBar: AppBar(
          automaticallyImplyLeading: isDetails,
          titleSpacing: isDetails ? 0 : 16,
          title: Text(title),
          actions: [if (showBell) _NotificationBell(confirmLeave), const SizedBox(width: 6)],
        ),
        body: SafeArea(child: child),
        bottomNavigationBar: isEnrolled || !isDetails
            ? DecoratedBox(
                decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
                child: BottomNavigationBar(
                  currentIndex: section.index,
                  onTap: (i) async {
                    if (!isEnrolled && AppSection.values[i].needsEnrollment) return showInfo(context, AppSection.lockedMessage);
                    if (confirmLeave != null && !await confirmLeave!()) return;
                    if (context.mounted) openSection(context, AppSection.values[i]);
                  },
                  items: [for (final s in AppSection.values) 
                    BottomNavigationBarItem(icon: Icon(!isEnrolled && s.needsEnrollment ? Icons.lock_outline : s.icon), label: s.label),
                  ],
                ),
              )
            : null,
      ),
    );
  }
}

class _NotificationBell extends StatelessWidget {
  const _NotificationBell(this.confirmLeave);
  final Future<bool> Function()? confirmLeave;

  Future<void> _open(BuildContext context) async {
    if (confirmLeave == null) return openDetails<void>(context, const NotificationsScreen());
    if (!await confirmLeave!() || !context.mounted) return;
    unawaited(Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => const NotificationsScreen())));
  }

  @override
  Widget build(BuildContext context) {
    final unread = context.watch<NotificationProvider>().unreadCount;
    return IconButton(
      tooltip: 'Notifikacije',
      onPressed: () => _open(context),
      icon: Badge(
        isLabelVisible: unread > 0,
        backgroundColor: AppColors.danger,
        label: Text(unread > 99 ? '99+' : '$unread'),
        child: const Icon(Icons.notifications_none, color: AppColors.muted),
      ),
    );
  }
}
