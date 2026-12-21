import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/reference.dart';
import '../models/submission.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/audio_player.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';
import '../widgets/quran_text.dart';
import 'recording_screen.dart';

typedef _ResultData = ({Submission submission, List<Ayah> ayahs});

/// Rezultat predaje: ocjena i komentar učitelja, greške na tekstu i vlastiti snimak od mjesta greške.
class SubmissionResultScreen extends StatefulWidget {
  const SubmissionResultScreen({super.key, required this.submissionId});
  final int submissionId;

  @override
  State<SubmissionResultScreen> createState() => _SubmissionResultScreenState();
}

class _SubmissionResultScreenState extends State<SubmissionResultScreen> {
  AudioController? _audio;

  @override
  void dispose() {
    _audio?.dispose();
    super.dispose();
  }

  Future<_ResultData> _load() async {
    final ayahProvider = context.read<AyahProvider>();
    final submissions = context.read<SubmissionProvider>();
    final s = await submissions.getById(widget.submissionId);
    final ayahs = await ayahProvider.getRange(s.surahId, s.ayahFrom, s.ayahTo);
    if (mounted && _audio == null) _audio = AudioController.download(() => submissions.getAudio(s.id), s.durationSeconds)..load();
    return (submission: s, ayahs: ayahs);
  }

  Future<void> _repeat(int taskId) async {
    try {
      final task = await context.read<PlanTaskProvider>().getById(taskId);
      if (!mounted) return;
      await Navigator.of(context).pushReplacement(MaterialPageRoute<void>(builder: (_) => RecordingScreen(task: task)));
    } catch (e) {
      if (mounted) showError(context, e);
    }
  }

  @override
  Widget build(BuildContext context) {
    return MasterScreen(
      section: AppSection.plan,
      title: 'Rezultat predaje',
      isDetails: true,
      child: LivePage<_ResultData>(
        load: _load,
        refreshOn: [context.read<NotificationProvider>()],
        builder: (data) {
          final s = data.submission;
          final mistakes = s.review?.mistakes ?? const <Mistake>[];
          return [
            _summary(s),
            AppCard(
              title: mistakes.isEmpty ? 'Tekst' : 'Označene greške na tekstu',
              child: QuranTextBox(ayahs: data.ayahs, maxLines: 5, mistakes: mistakes),
            ),
            if (mistakes.isNotEmpty)
              AppCard(
                title: 'Greške (${mistakes.length})',
                child: Column(children: [for (final m in mistakes) _mistake(m, data.ayahs)]),
              ),
            AppCard(title: 'Moj snimak', child: AudioPlayerBar(_audio)),
            // Zadatak je vraćen i ovo je zadnji pokušaj: može se odmah snimiti ponovo.
            if (s.taskStatus == PlanTaskStatus.returned)
              WideButton(label: 'Ponovi predaju', icon: Icons.mic_none, onPressed: () => _repeat(s.planTaskId)),
          ];
        },
      ),
    );
  }

  Widget _summary(Submission s) {
    final review = s.review;
    return AppCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Expanded(
                child: Text('${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)} · ${s.attemptNo}. pokušaj',
                    style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
              ),
              if (review == null)
                StatusBadge(PlanTaskStatus.submitted.label, PlanTaskStatus.submitted.colors)
              else
                StatusBadge(review.outcome.label, review.outcome.colors),
            ],
          ),
          const SizedBox(height: 6),
          if (review == null)
            Text('Predano ${Fmt.dateTime(s.submittedAt)}. Dobit ćete notifikaciju kad učitelj pregleda snimak.',
                style: const TextStyle(fontSize: 13, color: AppColors.muted))
          else
            Row(
              children: [
                GradeStars(review.grade, size: 22),
                const SizedBox(width: 10),
                Text('pregledano ${Fmt.date(review.reviewedAt)}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          if (review?.comment != null) ...[
            const SizedBox(height: 12),
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                UserAvatar(userId: review!.teacherId, name: review.teacherName, imagePath: review.teacherImagePath, size: 30),
                const SizedBox(width: 10),
                Expanded(
                  child: Container(
                    padding: const EdgeInsets.all(11),
                    decoration: BoxDecoration(color: AppColors.background, borderRadius: BorderRadius.circular(10)),
                    child: Text('„${review.comment}“', style: const TextStyle(fontSize: 13)),
                  ),
                ),
              ],
            ),
          ],
          if (s.studentNote != null) ...[
            const SizedBox(height: 10),
            Text('Moja napomena: ${s.studentNote}', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
          ],
        ],
      ),
    );
  }

  Widget _mistake(Mistake m, List<Ayah> ayahs) {
    final ayah = ayahs.where((a) => a.id == m.ayahId).firstOrNull;
    final place = ayah != null && m.wordIndex < ayah.basmalaLength ? 'Bismilla' : 'ajet ${m.ayahNumber}';
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 2),
            decoration: BoxDecoration(color: m.color.withValues(alpha: 0.14), borderRadius: BorderRadius.circular(20)),
            child: Text(m.typeName, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w600, color: m.color)),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: Wrap(
              crossAxisAlignment: WrapCrossAlignment.center,
              spacing: 6,
              children: [
                Text(place, style: const TextStyle(fontSize: 12.5)),
                if (ayah != null)
                  Text(ayah.words[m.wordIndex], textDirection: TextDirection.rtl, style: quranStyle(20)),
                if (m.comment != null) Text(m.comment!, style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ],
            ),
          ),
          if (m.audioSecond != null)
            ListenableBuilder(
              listenable: _audio!,
              builder: (_, _) => TextButton.icon(
                onPressed: _audio!.isReady ? () => _audio!.playFrom(m.audioSecond!) : null,
                icon: const Icon(Icons.play_arrow, size: 18),
                label: Text(Fmt.duration(m.audioSecond!), style: const TextStyle(fontSize: 13)),
              ),
            ),
        ],
      ),
    );
  }
}
