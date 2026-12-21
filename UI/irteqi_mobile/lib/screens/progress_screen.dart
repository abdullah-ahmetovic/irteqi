import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/progress.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/common.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

/// Napredak: koliko je naučeno (džuzevi i sure), prosječna ocjena po sedmicama i greške po tipu.
class ProgressScreen extends StatefulWidget {
  const ProgressScreen({super.key});

  @override
  State<ProgressScreen> createState() => _ProgressScreenState();
}

class _ProgressScreenState extends State<ProgressScreen> {
  static const _learned = AppColors.primary, _half = Color(0xFF7DB5A3), _started = AppColors.primary100, _none = Color(0xFFE7ECEA);
  bool _allSurahs = false;

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.progress,
      title: 'Napredak',
      child: LivePage<StudentProgress>(
        load: context.read<ProgressProvider>().getMine,
        refreshOn: [context.read<NotificationProvider>()],
        builder: (p) => [
          _total(p),
          AppCard(title: 'Džuzevi', child: _juzGrid(p.juzs)),
          AppCard(title: 'Prosječna ocjena po sedmicama', child: _grades(p.weeklyGrades)),
          AppCard(title: 'Najčešće greške (30 dana)', child: _mistakes(p.mistakesByType)),
          _surahs(p.surahs),
        ],
      ),
    );
  }

  Widget _total(StudentProgress p) {
    final finished = p.surahsCompletedThisMonth;
    return AppCard(
      child: Row(
        children: [
          SizedBox.square(
            dimension: 68,
            child: Stack(
              fit: StackFit.expand,
              children: [
                CircularProgressIndicator(value: p.memorizedPercent / 100, strokeWidth: 7, color: AppColors.primary, backgroundColor: _none),
                Center(child: Text(Fmt.percent(p.memorizedPercent), style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w700))),
              ],
            ),
          ),
          const SizedBox(width: 16),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('${Fmt.number(p.memorizedAyahs)} ${Fmt.plural(p.memorizedAyahs, 'ajet', 'ajeta', 'ajeta')}',
                    style: const TextStyle(fontSize: 21, fontWeight: FontWeight.w700)),
                Text('naučeno od 6.236 · $finished ${Fmt.plural(finished, 'sura završena', 'sure završene', 'sura završeno')} ovog mjeseca',
                    style: const TextStyle(fontSize: 13, color: AppColors.muted)),
              ],
            ),
          ),
        ],
      ),
    );
  }

  static Color _juzColor(JuzProgress j) => switch (j.memorizedAyahs / j.totalAyahs) {
        0 => _none,
        1 => _learned,
        > 0.5 => _half,
        _ => _started,
      };

  Widget _juzGrid(List<JuzProgress> juzs) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GridView.count(
            crossAxisCount: 6,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1.6,
            children: [
              for (final j in juzs)
                Tooltip(
                  triggerMode: TooltipTriggerMode.tap,
                  message: '${j.juz}. džuz: ${j.memorizedAyahs} od ${j.totalAyahs} ajeta',
                  child: Container(
                    alignment: Alignment.center,
                    decoration: BoxDecoration(color: _juzColor(j), borderRadius: BorderRadius.circular(7)),
                    child: Text('${j.juz}',
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _juzColor(j) == _learned ? Colors.white : AppColors.text,
                        )),
                  ),
                ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(spacing: 14, children: [_legend(_learned, 'naučen'), _legend(_half, 'više od pola'), _legend(_started, 'započet')]),
        ],
      );

  Widget _legend(Color color, String text) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 11, height: 11, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 6),
          Text(text, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      );

  /// Stubić po sedmici (ocjena 1–5); sedmica bez ocjena nema stubić.
  Widget _grades(List<WeeklyGrade> weeks) => SizedBox(
        height: 118,
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            for (final w in weeks)
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    Text(w.averageGrade == null ? '–' : Fmt.decimal(w.averageGrade),
                        style: const TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600)),
                    const SizedBox(height: 4),
                    Container(
                      width: 26,
                      height: (w.averageGrade ?? 0) / 5 * 72,
                      decoration: BoxDecoration(
                        color: w == weeks.last ? AppColors.primary : AppColors.primary100,
                        borderRadius: const BorderRadius.vertical(top: Radius.circular(4)),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(Fmt.shortDate(w.weekStart), style: const TextStyle(fontSize: 10, color: AppColors.faint)),
                  ],
                ),
              ),
          ],
        ),
      );

  Widget _mistakes(List<MistakeTypeCount> mistakes) {
    if (mistakes.isEmpty) return const Text('Nema zabilježenih grešaka u zadnjih 30 dana.', style: TextStyle(color: AppColors.muted));
    final highest = mistakes.map((m) => m.count).reduce(max);
    return Column(
      children: [
        for (final m in mistakes)
          Padding(
            padding: const EdgeInsets.symmetric(vertical: 5),
            child: Row(
              children: [
                SizedBox(width: 110, child: Text(m.name, style: const TextStyle(fontSize: 13))),
                Expanded(child: ProgressLine(m.count / highest, color: m.color)),
                SizedBox(width: 36, child: Text('${m.count}', textAlign: TextAlign.right, style: const TextStyle(fontWeight: FontWeight.w600))),
              ],
            ),
          ),
      ],
    );
  }

  Widget _surahs(List<SurahProgress> surahs) {
    final shown = _allSurahs ? surahs : surahs.where((s) => s.memorizedAyahs > 0).toList();
    return AppCard(
      title: 'Sure',
      action: LinkText(_allSurahs ? 'Samo naučene' : 'Sve sure', onTap: () => setState(() => _allSurahs = !_allSurahs)),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (shown.isEmpty) const Text('Još nemate naučenog gradiva.', style: TextStyle(color: AppColors.muted)),
          for (final s in shown)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 7),
              child: Row(
                children: [
                  Expanded(child: Text('${s.surahId} · ${s.name}', style: const TextStyle(fontSize: 13.5))),
                  Text('${s.memorizedAyahs}/${s.ayahCount}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                  SizedBox(
                    width: 98,
                    child: Text(s.status,
                        textAlign: TextAlign.right,
                        style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: s.isMemorized ? AppColors.primary : (s.memorizedAyahs > 0 ? const Color(0xFF8A6A12) : AppColors.faint),
                        )),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
