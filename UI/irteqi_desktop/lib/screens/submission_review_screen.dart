import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';

import '../models/enums.dart';
import '../models/reference.dart';
import '../models/submission.dart';
import '../providers/api_client.dart';
import '../providers/auth_provider.dart';
import '../providers/notification_provider.dart';
import '../providers/process_providers.dart';
import '../providers/reference_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../widgets/audio_player_card.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/master_screen.dart';
import '../widgets/quran_text.dart';

/// Glavni ekran učitelja: preslušavanje snimka, označavanje grešaka po riječima i ocjena.
/// Ocijenjena predaja se prikazuje samo za čitanje.
class SubmissionReviewScreen extends StatefulWidget {
  const SubmissionReviewScreen({super.key, required this.submissionId});
  final int submissionId;

  @override
  State<SubmissionReviewScreen> createState() => _SubmissionReviewScreenState();
}

class _SubmissionReviewScreenState extends State<SubmissionReviewScreen> {
  late final _submissions = context.read<SubmissionProvider>();
  final _comment = TextEditingController();
  final _formKey = GlobalKey<FormState>();

  Submission? _submission;
  List<Submission> _attempts = [];
  List<Ayah> _ayahs = [];
  List<MistakeType> _types = [];
  List<Mistake> _mistakes = [];
  AudioController? _audio;
  int _grade = 0;
  bool _gradeMissing = false;
  bool _commentRequired = false;
  bool _sent = false;
  Object? _error;

  /// Ocjenjuje samo učitelj, i samo predaju koja čeka pregled.
  bool get _canReview =>
      _submission!.review == null &&
      _submission!.taskStatus == PlanTaskStatus.submitted &&
      context.read<AuthProvider>().isTeacher;

  /// Učitelj je nešto unio, a pregled nije poslan.
  bool _isUnsaved() =>
      _submission != null && !_sent && _canReview && (_grade != 0 || _comment.text.trim().isNotEmpty || _mistakes.isNotEmpty);

  @override
  void initState() {
    super.initState();
    unsavedChecks.add(_isUnsaved);
    _load();
  }

  @override
  void dispose() {
    unsavedChecks.remove(_isUnsaved);
    _audio?.dispose();
    _comment.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final ayahProvider = context.read<AyahProvider>();
    final typeProvider = context.read<MistakeTypeProvider>();
    setState(() => _error = null);
    try {
      final submission = await _submissions.getById(widget.submissionId);
      final loadingAttempts = _submissions.getAll(filter: {'planTaskId': submission.planTaskId});
      final loadingAyahs = ayahProvider.getRange(submission.surahId, submission.ayahFrom, submission.ayahTo);
      final loadingTypes = typeProvider.getAll();
      await Future.wait([loadingAttempts, loadingAyahs, loadingTypes]);
      final attempts = await loadingAttempts, ayahs = await loadingAyahs, types = await loadingTypes;
      if (!mounted) return;
      setState(() {
        _submission = submission;
        _attempts = attempts.where((a) => a.attemptNo < submission.attemptNo).toList();
        _ayahs = ayahs;
        _types = types;
        _mistakes = [...?submission.review?.mistakes];
        _audio ??= AudioController(() => _submissions.getAudio(submission.id), submission.durationSeconds)..load();
      });
    } catch (e) {
      if (mounted) setState(() => _error = e);
    }
  }

  Future<void> _markWord(Ayah ayah, int wordIndex) async {
    if (_types.isEmpty) return showError(context, 'Nema nijedne vrste greške. Administrator ih dodaje u referentnim podacima.');
    final existing = _mistakes.where((m) => m.ayahId == ayah.id && m.wordIndex == wordIndex).firstOrNull;
    final result = await showDialog<_MistakeResult>(
      context: context,
      barrierColor: Colors.black26,
      builder: (_) => _MistakeDialog(
        ayah: ayah,
        wordIndex: wordIndex,
        types: _types,
        existing: existing,
        audioSecond: _audio!.second,
        durationSeconds: _submission!.durationSeconds,
      ),
    );
    if (result == null) return;
    setState(() {
      _mistakes.remove(existing);
      if (result.mistake != null) _mistakes.add(result.mistake!);
      _mistakes.sort((a, b) => (a.ayahNumber * 1000 + a.wordIndex).compareTo(b.ayahNumber * 1000 + b.wordIndex));
    });
  }

  Future<void> _submitReview(ReviewOutcome outcome) async {
    final approved = outcome == ReviewOutcome.approved;
    setState(() {
      _gradeMissing = _grade == 0;
      _commentRequired = !approved;
    });
    if (!_formKey.currentState!.validate() || _gradeMissing) return;

    final counters = context.read<NotificationProvider>();
    final s = _submission!;
    final count = _mistakes.length;
    final done = await confirmAction(
      context,
      title: approved ? 'Odobravanje zadatka' : 'Vraćanje na ponavljanje',
      message: '${s.studentName}: ${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}\n'
          'Ocjena $_grade/5, $count ${Fmt.plural(count, 'greška', 'greške', 'grešaka')}.\n\n'
          '${approved ? (s.taskType == TaskType.revision ? 'Zadatak će biti završen, a po ocjeni se određuje kada dio treba ponovo ponoviti.' : 'Zadatak će biti završen i dio će se upisati u naučeno gradivo.') : 'Učenik će dobiti ocjenu i komentar i moći će ponovo predati snimak.'} '
          'Ocjena se poslije ne može mijenjati.',
      confirmLabel: approved ? 'Odobri zadatak' : 'Vrati na ponavljanje',
      onConfirm: () async {
        final comment = _comment.text.trim();
        await _submissions.review(s.id,
            grade: _grade, outcome: outcome, comment: comment.isEmpty ? null : comment, mistakes: _mistakes);
      },
    );
    if (!done || !mounted) return;
    _sent = true;
    showSuccess(context, approved ? 'Zadatak je odobren.' : 'Zadatak je vraćen na ponavljanje.');
    await counters.refreshCounters();
    if (mounted) await Navigator.maybePop(context);
  }

  @override
  Widget build(BuildContext context) {
    final s = _submission;
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) => didPop ? null : _goBack(),
      child: MasterScreen(
        section: AppSection.submissions,
        title: 'Pregled predaje',
        subtitle: s == null ? null : '${s.studentName} · ${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}',
        child: s == null
            ? (_error == null
                ? const Center(child: Padding(padding: EdgeInsets.all(60), child: CircularProgressIndicator()))
                : EmptyState(errorText(_error!),
                    icon: Icons.error_outline, action: OutlinedButton(onPressed: _load, child: const Text('Pokušaj ponovo'))))
            : _content(s),
      ),
    );
  }

  /// „Nazad“: ako pregled nije poslan, prvo pita.
  Future<void> _goBack() async {
    if (_isUnsaved() && !await confirmDiscardReview(context)) return;
    if (mounted) Navigator.pop(context);
  }

  Widget _content(Submission s) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BackRow(children: [
            UserAvatar(userId: s.studentId, name: s.studentName, imagePath: s.studentImagePath, size: 28),
            Text(s.studentName, style: const TextStyle(fontWeight: FontWeight.w700)),
            TaskTypeChip(s.taskType),
            Text('${s.surahName} ${Fmt.ayahRange(s.ayahFrom, s.ayahTo)}', style: const TextStyle(fontWeight: FontWeight.w700)),
            Text('${s.attemptNo}. pokušaj · predano ${Fmt.dateTime(s.submittedAt)} · rok ${Fmt.date(s.dueDate)}',
                style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
            if (s.isLate) const StatusBadge.late('kasni'),
          ]),
          if (s.review != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Text('Predaja je već ocijenjena ${Fmt.date(s.review!.reviewedAt)} Prikaz je samo za čitanje.',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.primary)),
            ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              SizedBox(
                width: 330,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AudioPlayerCard(_audio!),
                    const SizedBox(height: 18),
                    _attemptsCard(),
                    if (s.studentNote != null) ...[
                      const SizedBox(height: 18),
                      AppCard(title: 'Napomena učenika', child: Text('„${s.studentNote}“', style: const TextStyle(color: AppColors.muted))),
                    ],
                  ],
                ),
              ),
              const SizedBox(width: 18),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    AppCard(
                      title: 'Tekst zadatka',
                      subtitle: _canReview ? 'kliknite na riječ da označite grešku' : null,
                      actions: [for (final t in _usedTypes) _legend(t)],
                      child: QuranTextBox(ayahs: _ayahs, maxLines: 6, mistakes: _mistakes, onWordTap: _canReview ? _markWord : null),
                    ),
                    const SizedBox(height: 18),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(child: _mistakesCard()),
                        const SizedBox(width: 18),
                        Expanded(child: _canReview ? _gradeForm() : _gradeView(s)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      );

  /// Legenda: samo tipovi grešaka koji su označeni u tekstu.
  List<(String, Color)> get _usedTypes => {for (final m in _mistakes) (m.typeName, m.color)}.toList();

  Widget _legend((String, Color) type) => Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(width: 11, height: 11, decoration: BoxDecoration(color: type.$2, borderRadius: BorderRadius.circular(3))),
          const SizedBox(width: 5),
          Text(type.$1, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      );

  Widget _attemptsCard() => AppCard(
        title: 'Prethodni pokušaji',
        child: _attempts.isEmpty
            ? const Text('Ovo je prvi pokušaj za ovaj zadatak.', style: TextStyle(color: AppColors.muted))
            : Column(
                children: [
                  for (final a in _attempts)
                    InkWell(
                      onTap: () => openDetails(context, SubmissionReviewScreen(submissionId: a.id)),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                Expanded(child: Text('${a.attemptNo}. pokušaj · ${Fmt.shortDate(a.submittedAt)}')),
                                if (a.review != null) _outcomeBadge(a.review!),
                              ],
                            ),
                            if (a.review?.comment != null)
                              Text('„${a.review!.comment}“', style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
      );

  Widget _outcomeBadge(Review r) => r.outcome == ReviewOutcome.approved
      ? StatusBadge('Odobren · ${r.grade}/5', StatusColors.done)
      : StatusBadge('Vraćen · ${r.grade}/5', StatusColors.returned);

  Widget _mistakesCard() => AppCard(
        title: 'Označene greške (${_mistakes.length})',
        padding: EdgeInsets.zero,
        child: _mistakes.isEmpty
            ? const EmptyState('Nema označenih grešaka.', icon: Icons.spellcheck)
            : Column(
                children: [
                  for (final m in _mistakes)
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
                      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.rowLine))),
                      child: Row(
                        children: [
                          SizedBox(width: 56, child: Text('Ajet ${m.ayahNumber}', style: const TextStyle(fontSize: 12.5))),
                          SizedBox(
                            width: 90,
                            child: Text(_word(m), textDirection: TextDirection.rtl, style: quranStyle.copyWith(fontSize: 22, height: 1.4)),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.typeName, style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: m.color)),
                                if (m.comment != null)
                                  Text(m.comment!, style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                              ],
                            ),
                          ),
                          if (m.audioSecond != null)
                            ListenableBuilder(
                              listenable: _audio!,
                              builder: (_, _) => TextButton.icon(
                                onPressed: _audio!.isReady ? () => _audio!.playFrom(m.audioSecond!) : null,
                                icon: const Icon(Icons.play_arrow, size: 17),
                                label: Text('od ${Fmt.duration(m.audioSecond!)}'),
                              ),
                            ),
                          if (_canReview)
                            IconButton(
                              tooltip: 'Ukloni grešku',
                              onPressed: () => setState(() => _mistakes.remove(m)),
                              icon: const Icon(Icons.close, size: 16),
                            ),
                        ],
                      ),
                    ),
                ],
              ),
      );

  String _word(Mistake m) {
    final words = _ayahs.where((a) => a.id == m.ayahId).firstOrNull?.words ?? const [];
    return m.wordIndex < words.length ? words[m.wordIndex] : '';
  }

  /// Ista granica kao na serveru: za odobravanje je potrebna ocjena 3 ili više.
  bool get _gradeTooLow => _grade == 1 || _grade == 2;
  static const _tooLowMessage = 'Zadatak se odobrava uz ocjenu 3 ili više. Uz ocjenu 1 ili 2 vratite ga na ponavljanje.';

  Widget _gradeForm() => AppCard(
        title: 'Ocjena',
        child: Form(
          key: _formKey,
          autovalidateMode: AutovalidateMode.onUserInteractionIfError,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              LabeledField(
                label: 'Ocjena (1–5)',
                required: true,
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: GradeStars(_grade, onChanged: (g) => setState(() {
                        _grade = g;
                        _gradeMissing = false;
                      })),
                ),
              ),
              if (_gradeMissing)
                const Text('Odaberite ocjenu od 1 do 5.', style: TextStyle(fontSize: 12, color: AppColors.danger)),
              if (_gradeTooLow)
                const Text(_tooLowMessage, style: TextStyle(fontSize: 12, color: AppColors.warning)),
              const SizedBox(height: 14),
              LabeledField(
                label: 'Komentar učeniku',
                child: TextFormField(
                  controller: _comment,
                  maxLines: 3,
                  maxLength: 1000,
                  decoration: const InputDecoration(helperText: 'Obavezan ako se zadatak vraća na ponavljanje.'),
                  validator: (v) =>
                      _commentRequired && (v == null || v.trim().isEmpty) ? 'Napišite učeniku šta treba popraviti.' : null,
                ),
              ),
              const SizedBox(height: 14),
              Row(
                children: [
                  Expanded(
                    child: ActionButton(
                        label: 'Vrati na ponavljanje', style: ActionStyle.warning, onPressed: () => _submitReview(ReviewOutcome.returned)),
                  ),
                  const SizedBox(width: 10),
                  Expanded(
                    child: ActionButton(
                        label: 'Odobri zadatak',
                        style: ActionStyle.primary,
                        disabledReason: _gradeTooLow ? _tooLowMessage : null,
                        onPressed: () => _submitReview(ReviewOutcome.approved)),
                  ),
                ],
              ),
            ],
          ),
        ),
      );

  Widget _gradeView(Submission s) {
    final review = s.review;
    if (review == null) return const AppCard(title: 'Ocjena', child: Text('Predaja još nije ocijenjena.'));
    return AppCard(
      title: 'Ocjena',
      actions: [_outcomeBadge(review)],
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          GradeStars(review.grade),
          const SizedBox(height: 10),
          Text(review.comment ?? 'Bez komentara.'),
          const SizedBox(height: 8),
          Text('${review.teacherName}, ${Fmt.dateTime(review.reviewedAt)}', style: const TextStyle(fontSize: 12, color: AppColors.faint)),
        ],
      ),
    );
  }
}

/// Rezultat dijaloga: nova/izmijenjena greška ili uklanjanje postojeće (mistake == null).
class _MistakeResult {
  const _MistakeResult(this.mistake);
  final Mistake? mistake;
}

class _MistakeDialog extends StatefulWidget {
  const _MistakeDialog({
    required this.ayah,
    required this.wordIndex,
    required this.types,
    required this.existing,
    required this.audioSecond,
    required this.durationSeconds,
  });

  final Ayah ayah;
  final int wordIndex, audioSecond, durationSeconds;
  final List<MistakeType> types;
  final Mistake? existing;

  @override
  State<_MistakeDialog> createState() => _MistakeDialogState();
}

class _MistakeDialogState extends State<_MistakeDialog> {
  final _formKey = GlobalKey<FormState>();
  late int? _typeId = widget.existing?.typeId;
  late final _time = TextEditingController(text: Fmt.duration(widget.existing?.audioSecond ?? widget.audioSecond));
  late final _comment = TextEditingController(text: widget.existing?.comment);

  @override
  void dispose() {
    _time.dispose();
    _comment.dispose();
    super.dispose();
  }

  /// „01:23“ → 83; null ako nije ispravno.
  static int? _parseTime(String? value) {
    final match = RegExp(r'^(\d{1,2}):([0-5]\d)$').firstMatch(value?.trim() ?? '');
    return match == null ? null : int.parse(match[1]!) * 60 + int.parse(match[2]!);
  }

  void _save() {
    if (!_formKey.currentState!.validate()) return;
    final type = widget.types.firstWhere((t) => t.id == _typeId);
    final comment = _comment.text.trim();
    Navigator.pop(
      context,
      _MistakeResult(Mistake(
        ayahId: widget.ayah.id,
        ayahNumber: widget.ayah.number,
        wordIndex: widget.wordIndex,
        typeId: type.id,
        typeName: type.name,
        color: type.color,
        audioSecond: _parseTime(_time.text),
        comment: comment.isEmpty ? null : comment,
      )),
    );
  }

  @override
  Widget build(BuildContext context) {
    return AppDialog(
      title: 'Označi grešku',
      width: 440,
      actions: [
        if (widget.existing != null)
          ActionButton(label: 'Ukloni oznaku', style: ActionStyle.danger, onPressed: () => Navigator.pop(context, const _MistakeResult(null))),
        OutlinedButton(onPressed: () => Navigator.pop(context), child: const Text('Odustani')),
        FilledButton(onPressed: _save, child: const Text('Spremi grešku')),
      ],
      child: Form(
        key: _formKey,
        autovalidateMode: AutovalidateMode.onUserInteractionIfError,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Text(widget.ayah.words[widget.wordIndex], textDirection: TextDirection.rtl, style: quranStyle),
                const SizedBox(width: 14),
                Text(widget.ayah.wordLabel(widget.wordIndex), style: const TextStyle(color: AppColors.muted)),
              ],
            ),
            const SizedBox(height: 10),
            FieldRow(
              LabeledField(
                label: 'Tip greške',
                required: true,
                child: DropdownButtonFormField<int>(
                  initialValue: _typeId,
                  isExpanded: true,
                  hint: const Text('Odaberite'),
                  items: [
                    for (final t in widget.types)
                      DropdownMenuItem(
                        value: t.id,
                        child: Row(children: [
                          Icon(Icons.square_rounded, size: 13, color: t.color),
                          const SizedBox(width: 8),
                          Expanded(child: Text(t.name, overflow: TextOverflow.ellipsis)),
                        ]),
                      ),
                  ],
                  onChanged: (v) => _typeId = v,
                  validator: (v) => v == null ? 'Odaberite tip greške.' : null,
                ),
              ),
              LabeledField(
                label: 'Vrijeme u snimku',
                child: TextFormField(
                  controller: _time,
                  decoration: const InputDecoration(prefixIcon: Icon(Icons.schedule, size: 17), hintText: 'mm:ss'),
                  validator: (v) {
                    if (v == null || v.trim().isEmpty) return null;
                    final second = _parseTime(v);
                    if (second == null) return 'Unesite vrijeme kao mm:ss, npr. 01:23.';
                    return second > widget.durationSeconds ? 'Snimak traje ${Fmt.duration(widget.durationSeconds)}.' : null;
                  },
                ),
              ),
            ),
            const SizedBox(height: 14),
            LabeledField(label: 'Komentar', child: TextFormField(controller: _comment, maxLength: 300)),
          ],
        ),
      ),
    );
  }
}
