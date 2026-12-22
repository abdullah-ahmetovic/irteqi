import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../utils/app_theme.dart';

/// Bijela kartica sa naslovom i (opcionalno) akcijama desno.
class AppCard extends StatelessWidget {
  const AppCard({super.key, this.title, this.subtitle, this.actions = const [], required this.child, this.padding = const EdgeInsets.all(18)});

  final String? title, subtitle;
  final List<Widget> actions;
  final Widget child;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(10),
        boxShadow: const [BoxShadow(color: Color(0x0F102820), blurRadius: 8, offset: Offset(0, 2))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          if (title != null) ...[
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
              child: Row(
                children: [
                  Expanded(
                    child: Wrap(
                      crossAxisAlignment: WrapCrossAlignment.center,
                      spacing: 10,
                      children: [
                        Text(title!, style: const TextStyle(fontSize: 14.5, fontWeight: FontWeight.w600)),
                        if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
                      ],
                    ),
                  ),
                  ...actions.map((a) => Padding(padding: const EdgeInsets.only(left: 8), child: a)),
                ],
              ),
            ),
            const Divider(),
          ],
          Padding(padding: padding, child: child),
        ],
      ),
    );
  }
}

/// Oznaka statusa u boji.
class StatusBadge extends StatelessWidget {
  const StatusBadge(this.label, this.colors, {super.key});

  /// Crvena oznaka za isteklo i zakašnjelo.
  const StatusBadge.late(this.label, {super.key}) : colors = StatusColors.rejected;

  final String label;
  final StatusColors colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
      decoration: BoxDecoration(color: colors.background, borderRadius: BorderRadius.circular(20)),
      child: Text(label, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: colors.foreground)),
    );
  }
}

/// Oznaka tipa zadatka (novo gradivo / ponavljanje).
class TaskTypeChip extends StatelessWidget {
  const TaskTypeChip(this.type, {super.key});
  final TaskType type;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: AppColors.border),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(type.icon, size: 13, color: AppColors.muted),
          const SizedBox(width: 5),
          Text(type.label, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ),
    );
  }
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

/// Slika i ime korisnika, sa opcionalnim drugim redom.
class UserCell extends StatelessWidget {
  const UserCell({super.key, required this.userId, required this.name, this.imagePath, this.subtitle, this.size = 34});

  final int userId;
  final String name;
  final String? imagePath, subtitle;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        UserAvatar(userId: userId, name: name, imagePath: imagePath, size: size),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(name, style: const TextStyle(fontWeight: FontWeight.w600)),
              if (subtitle != null) Text(subtitle!, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
            ],
          ),
        ),
      ],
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

/// Kartica sa jednim brojem na početnom ekranu.
class StatCard extends StatelessWidget {
  const StatCard({super.key, required this.icon, required this.value, required this.label, this.color = AppColors.primary, this.background = AppColors.primary50, this.onTap});

  final IconData icon;
  final int value;
  final String label;
  final Color color, background;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return AppCard(
      padding: EdgeInsets.zero,
      child: Material(
        type: MaterialType.transparency,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 16),
            child: Row(
              children: [
                Container(
                  width: 44,
                  height: 44,
                  decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(10)),
                  child: Icon(icon, color: color, size: 22),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text('$value', style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w700, height: 1.1)),
                      Text(label, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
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

/// Učitavanje podataka: kružić dok traje, poruka i „Pokušaj ponovo“ kod greške, inače sadržaj.
class FutureView<T> extends StatelessWidget {
  const FutureView({super.key, required this.future, required this.builder, required this.onRetry});

  final Future<T> future;
  final Widget Function(T data) builder;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    return FutureBuilder<T>(
      future: future,
      builder: (context, snapshot) {
        if (snapshot.hasError) {
          return EmptyState(
            errorText(snapshot.error!),
            icon: Icons.cloud_off_outlined,
            action: OutlinedButton(onPressed: onRetry, child: const Text('Pokušaj ponovo')),
          );
        }
        // Kod osvježavanja ostaje stari sadržaj dok ne stignu novi podaci.
        if (snapshot.hasData) return builder(snapshot.data as T);
        return const Center(child: Padding(padding: EdgeInsets.all(40), child: CircularProgressIndicator()));
      },
    );
  }
}

/// Dugme koje je onemogućeno uz objašnjenje (tooltip) zašto.
class ActionButton extends StatelessWidget {
  const ActionButton({super.key, required this.label, this.icon, required this.onPressed, this.disabledReason, this.style = ActionStyle.outlined, this.small = false});

  final String label;
  final IconData? icon;
  final VoidCallback? onPressed;
  final String? disabledReason;
  final ActionStyle style;
  final bool small;

  @override
  Widget build(BuildContext context) {
    final action = disabledReason == null ? onPressed : null;
    final compact = small
        ? const ButtonStyle(
            padding: WidgetStatePropertyAll(EdgeInsets.symmetric(horizontal: 12, vertical: 9)),
            minimumSize: WidgetStatePropertyAll(Size(0, 32)),
            textStyle: WidgetStatePropertyAll(TextStyle(fontFamily: AppTheme.fontFamily, fontSize: 12, fontWeight: FontWeight.w600)),
          )
        : const ButtonStyle();
    final child = icon == null
        ? Text(label)
        : Row(mainAxisSize: MainAxisSize.min, children: [Icon(icon, size: small ? 15 : 17), const SizedBox(width: 7), Text(label)]);

    final button = switch (style) {
      ActionStyle.primary => FilledButton(onPressed: action, style: compact, child: child),
      ActionStyle.outlined => OutlinedButton(onPressed: action, style: compact, child: child),
      ActionStyle.danger => OutlinedButton(
          onPressed: action,
          style: compact.merge(OutlinedButton.styleFrom(foregroundColor: AppColors.danger, side: const BorderSide(color: Color(0xFFF3B4B4)))),
          child: child,
        ),
      ActionStyle.warning => OutlinedButton(
          onPressed: action,
          style: compact.merge(OutlinedButton.styleFrom(foregroundColor: AppColors.warning, side: const BorderSide(color: Color(0xFFF2B48C)))),
          child: child,
        ),
    };
    return disabledReason == null ? button : Tooltip(message: disabledReason, child: button);
  }
}

enum ActionStyle { primary, outlined, danger, warning }

/// Naziv podatka iznad vrijednosti (detalji zapisa).
class InfoField extends StatelessWidget {
  const InfoField(this.label, this.value, {super.key});
  final String label, value;

  @override
  Widget build(BuildContext context) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: const TextStyle(fontSize: 12, color: AppColors.faint)),
          const SizedBox(height: 2),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
        ],
      );
}

/// Ocjena kao zvjezdice; ako je onChanged zadan, klik bira ocjenu.
class GradeStars extends StatelessWidget {
  const GradeStars(this.grade, {super.key, this.onChanged, this.size = 24});
  final int grade;
  final ValueChanged<int>? onChanged;
  final double size;

  @override
  Widget build(BuildContext context) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          for (var i = 1; i <= 5; i++)
            IconButton(
              tooltip: onChanged == null ? null : 'Ocjena $i',
              onPressed: onChanged == null ? null : () => onChanged!(i),
              iconSize: size,
              padding: const EdgeInsets.all(2),
              constraints: const BoxConstraints(),
              icon: Icon(i <= grade ? Icons.star : Icons.star_border, color: i <= grade ? AppColors.accent : AppColors.borderStrong),
            ),
        ],
      );
}
