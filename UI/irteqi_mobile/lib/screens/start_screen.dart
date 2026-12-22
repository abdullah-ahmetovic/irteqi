import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enrollment.dart';
import '../models/enums.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/master_screen.dart';
import 'academy_screen.dart';
import 'enrollment_form_screen.dart';
import 'home_screen.dart';
import 'news_screen.dart';

/// Prvi ekran poslije prijave: upisan učenik vidi početnu, a ostali stanje svog zahtjeva za upis.
class StartScreen extends StatefulWidget {
  const StartScreen({super.key});

  @override
  State<StartScreen> createState() => _StartScreenState();
}

class _StartScreenState extends State<StartScreen> {
  late final _enrollments = context.read<EnrollmentProvider>();
  late final _notifications = context.read<NotificationProvider>();
  bool _loaded = false;
  Object? _error;

  @override
  void initState() {
    super.initState();
    // Kad administrator odluči o upisu, stigne notifikacija i ekran se sam promijeni.
    _notifications.addListener(_load);
    unawaited(_load(first: true));
  }

  @override
  void dispose() {
    _notifications.removeListener(_load);
    super.dispose();
  }

  Future<void> _load({bool first = false}) async {
    final wasEnrolled = _enrollments.isEnrolled;
    try {
      final enrollment = await _enrollments.loadMine();
      if (!mounted) return;
      setState(() {
        _loaded = true;
        _error = null;
      });
      if (first && enrollment == null) await openDetails<void>(context, const EnrollmentFormScreen());
      if (!first && mounted && wasEnrolled != _enrollments.isEnrolled) Navigator.of(context).popUntil((r) => r.isFirst);
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  @override
  Widget build(BuildContext context) {
    final provider = context.watch<EnrollmentProvider>();
    if (!_loaded) {
      return Scaffold(
        body: SafeArea(
          child: _error == null
              ? const Center(child: CircularProgressIndicator())
              : EmptyState(
                  errorText(_error!),
                  icon: Icons.cloud_off_outlined,
                  action: Wrap(
                    spacing: 10,
                    children: [
                      OutlinedButton(onPressed: () => _load(first: true), child: const Text('Pokušaj ponovo')),
                      TextButton(onPressed: context.read<AuthProvider>().logout, child: const Text('Odjavi se')),
                    ],
                  ),
                ),
        ),
      );
    }
    return provider.isEnrolled ? const HomeScreen() : _EnrollmentStatus(provider.mine);
  }
}

/// Stanje zahtjeva: nije poslan, na čekanju, odbijen (sa razlogom), otkazan ili je članstvo završeno.
class _EnrollmentStatus extends StatelessWidget {
  const _EnrollmentStatus(this.enrollment);
  final Enrollment? enrollment;

  Future<void> _withdraw(BuildContext context, Enrollment e) async {
    final done = await confirmAction(
      context,
      title: 'Povlačenje zahtjeva',
      message: 'Da li želite povući zahtjev za upis? Kasnije možete poslati novi.',
      confirmLabel: 'Povuci zahtjev',
      danger: true,
      onConfirm: () => context.read<EnrollmentProvider>().withdraw(e.id),
    );
    if (done && context.mounted) showSuccess(context, 'Zahtjev je povučen.');
  }

  @override
  Widget build(BuildContext context) {
    final e = enrollment;
    final user = context.watch<AuthProvider>().user;
    final (title, text) = switch (e?.status) {
      null => ('Dobro došli u Irteqi', 'Da biste dobili učitelja i plan učenja, popunite zahtjev za upis.'),
      EnrollmentStatus.pending => (
          'Zahtjev je na čekanju',
          'Poslan ${Fmt.dateTime(e!.createdAt)}. Kad administrator odluči, dobit ćete notifikaciju i e-mail.',
        ),
      EnrollmentStatus.rejected => ('Zahtjev je odbijen', 'Odluka od ${Fmt.date(e!.decidedAt)} Možete poslati novi zahtjev.'),
      EnrollmentStatus.cancelled => ('Zahtjev je povučen', 'Možete poslati novi zahtjev kad god želite.'),
      _ => ('Članstvo je završeno', 'Ako želite nastaviti učenje, pošaljite novi zahtjev.'),
    };
    return MasterScreen(
      section: AppSection.home,
      title: 'Irteqi',
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text('Es-selamu alejkum${user == null ? '' : ', ${user.firstName}'}',
              style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
          const SizedBox(height: 14),
          AppCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (e != null) ...[StatusBadge(e.status.label, e.status.colors), const SizedBox(height: 10)],
                Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                Text(text, style: const TextStyle(color: AppColors.muted)),
                if (e?.rejectionReason != null) ...[
                  const SizedBox(height: 12),
                  InfoBox('Razlog: ${e!.rejectionReason}', background: AppColors.danger50),
                ],
                const SizedBox(height: 16),
                if (e?.status == EnrollmentStatus.pending)
                  WideButton(label: 'Povuci zahtjev', outlined: true, onPressed: () => _withdraw(context, e!))
                else
                  WideButton(
                    label: e == null ? 'Popuni zahtjev' : 'Novi zahtjev',
                    onPressed: () => openDetails<void>(context, const EnrollmentFormScreen()),
                  ),
              ],
            ),
          ),
          AppCard(
            onTap: () => openDetails<void>(context, const AcademyScreen()),
            child: const ListRow(
              leading: IconBox(Icons.menu_book_outlined),
              title: 'O akademiji',
              subtitle: 'Program, termini i učitelji',
              trailing: [Icon(Icons.chevron_right, color: AppColors.faint)],
            ),
          ),
          AppCard(
            onTap: () => openDetails<void>(context, const NewsScreen()),
            child: const ListRow(
              leading: IconBox(Icons.campaign_outlined),
              title: 'Obavijesti',
              subtitle: 'Vijesti akademije',
              trailing: [Icon(Icons.chevron_right, color: AppColors.faint)],
            ),
          ),
        ],
      ),
    );
  }
}
