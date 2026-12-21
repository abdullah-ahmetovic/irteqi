import 'dart:math';

import 'package:fl_chart/fl_chart.dart';
import 'package:material_ui/material_ui.dart';

import '../utils/app_theme.dart';

class BarItem {
  const BarItem({required this.label, required this.value, required this.tooltip, this.note, this.highlighted = false});

  final String label, tooltip;
  final int value;

  /// Dodatni podatak ispod oznake (npr. prosječna ocjena tog dana).
  final String? note;
  final bool highlighted;
}

/// Stubičasti graf sa brojem iznad svakog stubića.
class BarChartView extends StatelessWidget {
  const BarChartView(this.items, {super.key, this.height = 190});
  final List<BarItem> items;
  final double height;

  @override
  Widget build(BuildContext context) {
    final highest = items.fold(0, (m, i) => max(m, i.value));
    final hasNotes = items.any((i) => i.note != null);
    return SizedBox(
      height: height,
      child: BarChart(
        BarChartData(
          maxY: max(highest, 4) * 1.25,
          alignment: BarChartAlignment.spaceAround,
          gridData: const FlGridData(show: false),
          borderData: FlBorderData(show: false),
          titlesData: FlTitlesData(
            leftTitles: const AxisTitles(),
            rightTitles: const AxisTitles(),
            topTitles: const AxisTitles(),
            bottomTitles: AxisTitles(
              sideTitles: SideTitles(
                showTitles: true,
                reservedSize: hasNotes ? 42 : 26,
                getTitlesWidget: (value, meta) {
                  final item = items[value.toInt()];
                  return Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Column(
                      children: [
                        Text(item.label, style: const TextStyle(fontSize: 11, color: AppColors.faint)),
                        if (item.note != null)
                          Text(item.note!, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: Color(0xFF8A6A12))),
                      ],
                    ),
                  );
                },
              ),
            ),
          ),
          barTouchData: BarTouchData(
            touchTooltipData: BarTouchTooltipData(
              getTooltipColor: (_) => AppColors.text,
              fitInsideHorizontally: true,
              fitInsideVertically: true,
              getTooltipItem: (group, _, _, _) =>
                  BarTooltipItem(items[group.x].tooltip, const TextStyle(color: Colors.white, fontSize: 12)),
            ),
          ),
          barGroups: [
            for (var i = 0; i < items.length; i++)
              BarChartGroupData(
                x: i,
                barRods: [
                  BarChartRodData(
                    toY: items[i].value.toDouble(),
                    width: 26,
                    color: items[i].highlighted ? AppColors.primary : AppColors.primary100,
                    borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                    label: BarChartRodLabel(
                      show: items[i].value > 0,
                      text: '${items[i].value}',
                      style: const TextStyle(fontSize: 11, color: AppColors.muted),
                    ),
                  ),
                ],
              ),
          ],
        ),
      ),
    );
  }
}
