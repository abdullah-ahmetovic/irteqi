import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';

/// Bijela kartica sa naslovom i (opcionalno) linkom desno.
class AppCard extends StatelessWidget {
  const AppCard({super.key, this.title, this.action, required this.child, this.color = AppColors.surface, this.onTap});

  final String? title;
  final Widget? action;
  final Widget child;
  final Color color;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => Container(
        margin: const EdgeInsets.only(bottom: 14),
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: color,
          border: Border.all(color: AppColors.border),
          borderRadius: BorderRadius.circular(14),
          boxShadow: const [BoxShadow(color: Color(0x0F102820), blurRadius: 6, offset: Offset(0, 2))],
        ),
        child: Material(
          type: MaterialType.transparency,
          child: InkWell(
            onTap: onTap,
            child: Padding(
              padding: const EdgeInsets.all(15),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  if (title != null) ...[SectionTitle(title!, action: action), const SizedBox(height: 10)],
                  child,
                ],
              ),
            ),
          ),
        ),
      );
}

/// Naslov dijela ekrana sa linkom desno („Sve“, „Plan“).
class SectionTitle extends StatelessWidget {
  const SectionTitle(this.text, {super.key, this.action});
  final String text;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Row(
        children: [
          Expanded(child: Text(text, style: const TextStyle(fontSize: 15.5, fontWeight: FontWeight.w600))),
          ?action,
        ],
      );
}

/// Tekst na koji se klikne, npr. „Sve“.
class LinkText extends StatelessWidget {
  const LinkText(this.text, {super.key, required this.onTap});
  final String text;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
          child: Text(text, style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary)),
        ),
      );
}

/// Red u listi: ikonica ili slika, naslov, opis i oznaka desno.
class ListRow extends StatelessWidget {
  const ListRow({super.key, required this.leading, required this.title, this.subtitle, this.trailing = const [], this.onTap});

  final Widget leading;
  final String title;
  final String? subtitle;
  final List<Widget> trailing;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) => InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 11),
          child: Row(
            children: [
              leading,
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                    if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                  ],
                ),
              ),
              for (final t in trailing) Padding(padding: const EdgeInsets.only(left: 6), child: t),
            ],
          ),
        ),
      );
}

/// Ikonica u obojenom kvadratu (lijevo u redu liste).
class IconBox extends StatelessWidget {
  const IconBox(this.icon, {super.key, this.color = AppColors.primary, this.background = AppColors.primary50});

  /// Novo gradivo je zeleno, a ponavljanje zlatno.
  IconBox.task(TaskType type, {super.key})
      : icon = type.icon,
        color = type == TaskType.newMaterial ? AppColors.primary : const Color(0xFF8A6A12),
        background = type == TaskType.newMaterial ? AppColors.primary50 : AppColors.accent50;

  final IconData icon;
  final Color color, background;

  @override
  Widget build(BuildContext context) => Container(
        width: 40,
        height: 40,
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(9)),
        child: Icon(icon, size: 18, color: color),
      );
}

/// Oznaka statusa u boji.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.colors, {super.key});

  /// Crvena oznaka za isteklo i zakašnjelo.
  const StatusBadge.late(this.label, {super.key}) : colors = StatusColors.rejected;

  final String label;
  final StatusColors colors;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: colors.background, borderRadius: BorderRadius.circular(20)),
        child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: colors.foreground)),
      );
}

/// Zlatna oznaka sa objašnjenjem prijedloga za ponavljanje.
class ReasonChip extends StatelessWidget {
  const ReasonChip(this.text, {super.key});
  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: AppColors.accent50,
        border: Border.all(color: const Color(0xFFEADCB0)),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          const Icon(Icons.info_outline, size: 13, color: Color(0xFF6B5310)),
          const SizedBox(width: 6),
          Flexible(child: Text(text, style: const TextStyle(fontSize: 11.5, color: Color(0xFF6B5310)))),
        ],
      ),
    );
  }
}

/// Slika korisnika; ako je nema (ili se ne može učitati), prikazuju se inicijali.
class UserAvatar extends StatelessWidget {
  const UserAvatar({super.key, required this.userId, required this.name, this.imagePath, this.size = 34});

  final int userId;
  final String name;
  final String? imagePath;
  final double size;

  static const _gradients = [
    [Color(0xFF3B8C76), Color(0xFF1F6F5C)],
    [Color(0xFFC59B3A), Color(0xFF97701A)],
    [Color(0xFF5B7FB8), Color(0xFF36578C)],
    [Color(0xFFB86A5B), Color(0xFF8C4236)],
    [Color(0xFF7A6BB8), Color(0xFF544493)],
    [Color(0xFF4F9AA8), Color(0xFF2E6E7A)],
  ];

  String get _initials =>
      name.split(' ').where((p) => p.isNotEmpty).take(2).map((p) => p.characters.first.toUpperCase()).join();

  @override
  Widget build(BuildContext context) {
    final initials = Container(
      alignment: Alignment.center,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: _gradients[userId % _gradients.length],
        ),
      ),
      child: Text(_initials, style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: size * 0.37)),
    );
    return SizedBox.square(
      dimension: size,
      child: imagePath == null
          ? initials
          : ClipOval(child: ApiImage('Users/$userId/image', version: imagePath!, fallback: initials)),
    );
  }
}

/// Slika koju API vraća samo prijavljenom korisniku (token ide u zaglavlju zahtjeva).
class ApiImage extends StatelessWidget {
  const ApiImage(this.path, {super.key, required this.version, required this.fallback});

  final String path;

  /// Dio adrese koji se mijenja sa novom slikom, da se stara ne uzme iz keša.
  final String version;
  final Widget fallback;

  @override
  Widget build(BuildContext context) {
    final api = context.read<AuthProvider>().api;
    return Image.network(
      api.uri(path, {'v': version}).toString(),
      headers: api.authHeaders,
      fit: BoxFit.cover,
      errorBuilder: (_, _, _) => fallback,
      frameBuilder: (_, child, frame, sync) => frame == null && !sync ? fallback : child,
    );
  }
}

/// Traka napretka (0–1).
class ProgressLine extends StatelessWidget {
  const ProgressLine(this.value, {super.key, this.color = AppColors.primary, this.height = 7});
  final double value;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) => ClipRRect(
        borderRadius: BorderRadius.circular(height),
        child: LinearProgressIndicator(
          value: value.clamp(0, 1),
          minHeight: height,
          color: color,
          backgroundColor: const Color(0xFFE7ECEA),
        ),
      );
}

/// Poruka kad nema podataka.
class EmptyState extends StatelessWidget {
  const EmptyState(this.message, {super.key, this.icon = Icons.inbox_outlined, this.action});
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) => Center(
        child: Padding(
          padding: const EdgeInsets.all(28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(icon, size: 34, color: AppColors.borderStrong),
              const SizedBox(height: 10),
              Text(message, textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
              if (action != null) Padding(padding: const EdgeInsets.only(top: 14), child: action),
            ],
          ),
        ),
      );
}

/// Ocjena kao zvjezdice.
class GradeStars extends StatelessWidget {
  const GradeStars(this.grade, {super.key, this.size = 18});
  final int grade;
  final double size;

  @override
  Widget build(BuildContext context) => Semantics(
        label: 'Ocjena $grade od 5',
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            for (var i = 1; i <= 5; i++)
              Icon(i <= grade ? Icons.star : Icons.star_border,
                  size: size, color: i <= grade ? AppColors.accent : AppColors.borderStrong),
          ],
        ),
      );
}

/// Naziv podatka lijevo, vrijednost desno.
class InfoRow extends StatelessWidget {
  const InfoRow(this.label, this.value, {super.key});
  final String label, value;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(flex: 2, child: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.muted))),
            Expanded(
              flex: 3,
              child: Text(value, textAlign: TextAlign.right, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w600)),
            ),
          ],
        ),
      );
}

/// Kratko objašnjenje u obojenom okviru.
class InfoBox extends StatelessWidget {
  const InfoBox(this.text, {super.key, this.icon = Icons.info_outline, this.background = AppColors.primary50});
  final String text;
  final IconData icon;
  final Color background;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 17, color: AppColors.primaryDark),
            const SizedBox(width: 8),
            Expanded(child: Text(text, style: const TextStyle(fontSize: 12.5))),
          ],
        ),
      );
}

/// Dugme preko cijele širine. Kad je onemogućeno, ispod piše zašto.
class WideButton extends StatelessWidget {
  const WideButton({super.key, required this.label, this.icon, required this.onPressed, this.disabledReason, this.busy = false, this.outlined = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final String? disabledReason;
  final bool busy, outlined;

  @override
  Widget build(BuildContext context) {
    final action = busy || disabledReason != null ? null : onPressed;
    final child = busy
        ? const SizedBox.square(dimension: 20, child: CircularProgressIndicator(strokeWidth: 2.5))
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              if (icon != null) ...[Icon(icon, size: 19), const SizedBox(width: 8)],
              Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
            ],
          );
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        outlined ? OutlinedButton(onPressed: action, child: child) : FilledButton(onPressed: action, child: child),
        if (disabledReason != null)
          Padding(
            padding: const EdgeInsets.only(top: 8),
            child: Text(disabledReason!, textAlign: TextAlign.center, style: const TextStyle(fontSize: 12.5, color: AppColors.faint)),
          ),
      ],
    );
  }
}
