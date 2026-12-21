import 'package:material_ui/material_ui.dart';

import '../models/student.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';

/// Prijedlozi sistema za ponavljanje: prioritet, objašnjenje zašto i „Dodaj u plan“.
/// Učitelj odlučuje; sistem samo predlaže.
class RecommendationList extends StatelessWidget {
  const RecommendationList(this.data, {super.key, required this.onAdd, this.disabledReason});

  final Recommendations data;
  final ValueChanged<Recommendation> onAdd;
  final String? disabledReason;

  @override
  Widget build(BuildContext context) {
    if (data.items.isEmpty) {
      return EmptyState(data.message ?? 'Trenutno nema prijedloga za ponavljanje.', icon: Icons.lightbulb_outline);
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (data.message != null)
          Padding(padding: const EdgeInsets.only(bottom: 10), child: Text(data.message!, style: const TextStyle(color: AppColors.muted))),
        for (final r in data.items)
          Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(10)),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Text('${r.surahId} · ${r.surahName} ${Fmt.ayahRange(r.ayahFrom, r.ayahTo)}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                    ),
                    _PriorityBadge(r.priority),
                  ],
                ),
                const SizedBox(height: 8),
                Wrap(spacing: 6, runSpacing: 6, children: [for (final e in r.explanations) ReasonChip(e)]),
                const SizedBox(height: 10),
                ActionButton(label: 'Dodaj u plan', icon: Icons.add, small: true, disabledReason: disabledReason, onPressed: () => onAdd(r)),
              ],
            ),
          ),
      ],
    );
  }
}

class _PriorityBadge extends StatelessWidget {
  const _PriorityBadge(this.priority);
  final double priority;

  @override
  Widget build(BuildContext context) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
        decoration: BoxDecoration(color: const Color(0xFFFEF3C7), borderRadius: BorderRadius.circular(20)),
        child: Text('prioritet ${Fmt.decimal(priority, digits: 2)}',
            style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: Color(0xFF92400E))),
      );
}
