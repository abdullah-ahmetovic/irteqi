import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../utils/app_theme.dart';
import '../utils/config.dart';
import '../utils/navigation.dart';
import 'common.dart';
import 'dialogs.dart';
import 'notification_bell.dart';
import 'profile_dialog.dart';

/// Zajednički raspored svih ekrana: lijevi meni (po ulozi), gornja traka i sadržaj.
class MasterScreen extends StatelessWidget {
  const MasterScreen({super.key, required this.section, required this.title, this.subtitle, required this.child});

  final AppSection section;
  final String title;
  final String? subtitle;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Row(
        children: [
          _SideMenu(section),
          Expanded(
            child: Column(
              children: [
                _TopBar(title: title, subtitle: subtitle),
                Expanded(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 22),
                    child: Align(alignment: Alignment.topLeft, child: child),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _SideMenu extends StatelessWidget {
  const _SideMenu(this.selected);
  final AppSection selected;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final counters = context.watch<NotificationProvider>();
    final sections = auth.isAdmin ? AppSection.admin : AppSection.teacher;
    int count(AppSection s) => switch (s) {
          AppSection.submissions => counters.pendingSubmissions,
          AppSection.appointments => counters.pendingAppointments,
          AppSection.enrollments => counters.pendingEnrollments,
          _ => 0,
        };

    return Material(
      color: AppColors.primaryDark,
      child: SizedBox(
        width: 236,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 18),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Padding(padding: EdgeInsets.fromLTRB(10, 4, 10, 16), child: AppLogo()),
              const Divider(color: Color(0x1FFFFFFF)),
              const SizedBox(height: 14),
              Padding(
                padding: const EdgeInsets.fromLTRB(10, 6, 10, 6),
                child: Text(auth.isAdmin ? 'ADMINISTRACIJA' : 'UČITELJ',
                    style: const TextStyle(fontSize: 11, letterSpacing: 0.8, color: Color(0xFF9DBFB3))),
              ),
              for (final s in sections) _MenuItem(section: s, selected: s == selected, count: count(s)),
              const Spacer(),
              const Padding(
                padding: EdgeInsets.all(10),
                child: Text(Config.academyName, style: TextStyle(fontSize: 12, color: Color(0xFF9DBFB3))),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class AppLogo extends StatelessWidget {
  const AppLogo({super.key, this.color = Colors.white});
  final Color color;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Text('Irteqi', style: TextStyle(fontSize: 22, fontWeight: FontWeight.w700, color: color)),
          const SizedBox(width: 12),
          const Text('اِرْتَقِ',
              textDirection: TextDirection.rtl,
              style: TextStyle(fontFamily: AppTheme.arabicFontFamily, fontSize: 24, height: 1.2, color: AppColors.accent)),
        ],
      );
}

class _MenuItem extends StatelessWidget {
  const _MenuItem({required this.section, required this.selected, required this.count});
  final AppSection section;
  final bool selected;
  final int count;

  @override
  Widget build(BuildContext context) {
    final color = selected ? Colors.white : const Color(0xFFDCEBE5);
    return Padding(
      padding: const EdgeInsets.only(bottom: 2),
      child: Material(
        color: selected ? const Color(0x1FFFFFFF) : Colors.transparent,
        borderRadius: BorderRadius.circular(8),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => openSection(context, section),
          child: Container(
            decoration: BoxDecoration(
              border: Border(left: BorderSide(width: 3, color: selected ? AppColors.accent : Colors.transparent)),
            ),
            padding: const EdgeInsets.fromLTRB(8, 9, 10, 9),
            child: Row(
              children: [
                Icon(section.icon, size: 19, color: color),
                const SizedBox(width: 11),
                Expanded(
                  child: Text(section.label, style: TextStyle(color: color, fontWeight: selected ? FontWeight.w600 : FontWeight.w400)),
                ),
                if (count > 0)
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 7, vertical: 1),
                    decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(10)),
                    child: Text('$count', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: Color(0xFF1B1404))),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.title, this.subtitle});
  final String title;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final auth = context.watch<AuthProvider>();
    final user = auth.user;
    return Container(
      height: 62,
      padding: const EdgeInsets.symmetric(horizontal: 28),
      decoration: const BoxDecoration(color: Colors.white, border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(
        children: [
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: const TextStyle(fontSize: 19, fontWeight: FontWeight.w600, height: 1.25)),
                if (subtitle != null)
                  Text(subtitle!, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
              ],
            ),
          ),
          const NotificationBell(),
          const SizedBox(width: 14),
          if (user != null)
            Tooltip(
              message: 'Moj profil',
              child: InkWell(
                borderRadius: BorderRadius.circular(8),
                onTap: () => showDialog(context: context, builder: (_) => const ProfileDialog()),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                  child: Row(
                    children: [
                      UserAvatar(userId: user.id, name: user.fullName, imagePath: user.imagePath),
                      const SizedBox(width: 10),
                      Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(user.fullName, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13)),
                          Text(user.roles.map(Roles.label).join(', '), style: const TextStyle(fontSize: 11.5, color: AppColors.faint)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            ),
          const SizedBox(width: 10),
          IconButton.outlined(
            tooltip: 'Odjava',
            icon: const Icon(Icons.logout, size: 17),
            style: IconButton.styleFrom(
              side: const BorderSide(color: AppColors.border),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
            ),
            onPressed: () async {
              final confirmed = await confirmAction(
                context,
                title: 'Odjava',
                message: hasUnsavedReview ? 'Započeti pregled predaje nije poslan i bit će izgubljen. Želite li se odjaviti?' : 'Želite li se odjaviti?',
                confirmLabel: 'Odjavi me',
                onConfirm: () async {},
              );
              // Odjava mijenja ekran, zato ide tek kad se dijalog zatvori.
              if (confirmed) await auth.logout();
            },
          ),
        ],
      ),
    );
  }
}

/// Red iznad sadržaja detalja: dugme „Nazad“ i kratak opis.
class BackRow extends StatelessWidget {
  const BackRow({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 14),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            ActionButton(label: 'Nazad', icon: Icons.chevron_left, small: true, onPressed: () => Navigator.maybePop(context)),
            ...children,
          ],
        ),
      );
}
