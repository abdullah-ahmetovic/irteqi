import 'dart:async';
import 'dart:io';
import 'dart:math';

import 'package:material_ui/material_ui.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:record/record.dart';
import 'package:wakelock_plus/wakelock_plus.dart';

import '../models/plan.dart';
import '../providers/api_client.dart';
import '../providers/process_providers.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import '../utils/navigation.dart';
import '../utils/validators.dart';
import '../widgets/audio_player.dart';
import '../widgets/common.dart';
import '../widgets/dialogs.dart';
import '../widgets/form_fields.dart';
import '../widgets/live_page.dart';
import '../widgets/master_screen.dart';

enum _Stage { empty, recording, paused, recorded }

/// Snimanje zadatka: snimi (pauza, zaustavi, ponovo) → preslušaj → predaj učitelju.
class RecordingScreen extends StatefulWidget {
  const RecordingScreen({super.key, required this.task});
  final PlanTask task;

  @override
  State<RecordingScreen> createState() => _RecordingScreenState();
}

class _RecordingScreenState extends State<RecordingScreen> with FormSubmit {
  static const _maxLength = Duration(minutes: 10);
  static const _maxBytes = 20 * 1024 * 1024;
  static const _barCount = 32;

  final _recorder = AudioRecorder();
  final _note = TextEditingController();
  final _stopwatch = Stopwatch();

  /// Jačina zvuka (0–1) za zadnjih nekoliko trenutaka; crta se kao talas.
  final _levels = List<double>.filled(_barCount, 0, growable: true);
  late final AppLifecycleListener _lifecycle;
  StreamSubscription<RecordState>? _states;
  StreamSubscription<Amplitude>? _amplitudes;
  Directory? _folder;
  AudioController? _player;
  _Stage _stage = _Stage.empty;
  bool _starting = false;
  bool _permissionDenied = false;
  double? _sent;

  int get _seconds => min(_stopwatch.elapsed.inSeconds, _maxLength.inSeconds);

  @override
  void initState() {
    super.initState();
    // Android ne dozvoljava snimanje u pozadini, pa se tada snimanje pauzira.
    _lifecycle = AppLifecycleListener(onPause: () {
      if (_stage == _Stage.recording) _recorder.pause();
    });
  }

  @override
  void dispose() {
    _lifecycle.dispose();
    WakelockPlus.disable();
    _states?.cancel();
    _amplitudes?.cancel();
    _player?.dispose();
    _note.dispose();
    _recorder.dispose().then((_) async => _folder?.delete(recursive: true));
    super.dispose();
  }

  Future<void> _start() async {
    if (_starting) return;
    _starting = true;
    try {
      final permission = await Permission.microphone.request();
      if (!mounted) return;
      setState(() => _permissionDenied = !permission.isGranted);
      if (!permission.isGranted) return;

      _states ??= _recorder.onStateChanged().listen(_onState);
      _amplitudes ??= _recorder.onAmplitudeChanged(const Duration(milliseconds: 120)).listen(_onAmplitude);
      _folder ??= await Directory.systemTemp.createTemp('irteqi_');
      _player?.dispose();
      _player = null;
      _stopwatch.reset();
      _levels.fillRange(0, _barCount, 0);
      await _recorder.start(
        const RecordConfig(encoder: AudioEncoder.aacLc, bitRate: 96000, sampleRate: 44100, numChannels: 1),
        path: '${_folder!.path}/snimak.m4a',
      );
    } catch (e) {
      debugPrint('Snimanje: $e');
      if (mounted) showError(context, 'Snimanje nije pokrenuto. Provjerite da li mikrofon koristi druga aplikacija.');
    } finally {
      _starting = false;
    }
  }

  /// Stanje dolazi od samog snimača, pa je tačno i kad ga prekine telefon (npr. poziv).
  void _onState(RecordState state) {
    state == RecordState.record ? _stopwatch.start() : _stopwatch.stop();
    // Učenik uči napamet i ne dira telefon, pa se ekran ne smije ugasiti i prekinuti snimanje.
    if (mounted) WakelockPlus.toggle(enable: state == RecordState.record);
    // Odbačeno snimanje (Snimi ponovo) nema fajl koji bi se mogao preslušati.
    if (!mounted || (state == RecordState.stop && _stage == _Stage.empty)) return;
    setState(() {
      _stage = switch (state) {
        RecordState.record => _Stage.recording,
        RecordState.pause => _Stage.paused,
        RecordState.stop => _Stage.recorded,
      };
    });
    if (state == RecordState.stop) _preparePlayer();
  }

  void _onAmplitude(Amplitude amplitude) {
    if (_stage != _Stage.recording || !mounted) return;
    // Jačina je u decibelima: -50 je tišina, 0 najglasnije.
    setState(() => _levels
      ..removeAt(0)
      ..add(((amplitude.current + 50) / 50).clamp(0, 1).toDouble()));
    if (_stopwatch.elapsed >= _maxLength) _recorder.stop();
  }

  void _preparePlayer() {
    final player = AudioController.file('${_folder!.path}/snimak.m4a', _seconds);
    setState(() => _player = player);
    player.load();
  }

  Future<void> _restart() async {
    final restart = await confirmAction(
      context,
      title: 'Snimi ponovo',
      message: 'Trenutni snimak će se obrisati. Da li želite snimiti ponovo?',
      confirmLabel: 'Snimi ponovo',
      danger: true,
      onConfirm: () async {
        _stage = _Stage.empty;
        await _recorder.cancel();
      },
    );
    if (restart && mounted) await _start();
  }

  Future<void> _send() async {
    if (!formKey.currentState!.validate()) return;
    final confirmed = await confirmAction(
      context,
      title: 'Predaja snimka',
      message: 'Da li želite predati snimak učitelju (${Fmt.duration(_seconds)})? Dok ga učitelj ne pregleda, ne možete predati novi.',
      confirmLabel: 'Predaj',
      onConfirm: () async {},
    );
    if (!confirmed || !mounted) return;
    final submissions = context.read<SubmissionProvider>();
    final sent = await submit(() async {
      final audio = await File('${_folder!.path}/snimak.m4a').readAsBytes();
      if (audio.length > _maxBytes) throw ApiException('Snimak je veći od 20 MB. Snimite kraći snimak.');
      await submissions.submit(
        planTaskId: widget.task.id,
        durationSeconds: max(1, _seconds),
        note: _note.text.trim(),
        audio: audio,
        onProgress: (sent) {
          if (mounted) setState(() => _sent = sent);
        },
      );
    });
    if (!mounted) return;
    setState(() => _sent = null);
    if (!sent) return;
    showSuccess(context, 'Snimak je predan učitelju na pregled.');
    Navigator.pop(context);
  }

  /// Snimak koji nije predan se gubi izlaskom, pa se prvo pita.
  Future<bool> _confirmLeave() async {
    if (busy) {
      showInfo(context, 'Snimak se šalje. Sačekajte da se slanje završi.');
      return false;
    }
    return confirmAction(
      context,
      title: 'Snimak nije predan',
      message: 'Ako izađete, snimak će se obrisati. Da li želite izaći?',
      confirmLabel: 'Izađi',
      danger: true,
      onConfirm: () async {},
    );
  }

  @override
  Widget build(BuildContext context) {
    final task = widget.task;
    final recorded = _stage == _Stage.recorded;
    return MasterScreen(
      section: AppSection.plan,
      title: 'Snimanje',
      isDetails: true,
      confirmLeave: _stage == _Stage.empty ? null : _confirmLeave,
      child: FormPage(
        formKey: formKey,
        error: error,
        children: [
          AppCard(
            child: Column(
              children: [
                Text('${task.surahName}, ajeti ${Fmt.ayahRange(task.ayahFrom, task.ayahTo)} · ${task.submissionCount + 1}. pokušaj',
                    textAlign: TextAlign.center, style: const TextStyle(fontSize: 13, color: AppColors.muted)),
                const SizedBox(height: 12),
                Text(Fmt.duration(_seconds), style: const TextStyle(fontSize: 44, fontWeight: FontWeight.w700, height: 1.2)),
                Text('najviše 10:00 · ${_stageText()}', style: const TextStyle(fontSize: 12.5, color: AppColors.faint)),
                const SizedBox(height: 16),
                _Wave(_levels),
                const SizedBox(height: 16),
                if (_permissionDenied) _permissionInfo() else _buttons(),
              ],
            ),
          ),
          AppCard(title: 'Preslušaj prije slanja', child: AudioPlayerBar(_player)),
          LabeledField(
            label: 'Napomena učitelju',
            child: TextFormField(
              controller: _note,
              maxLength: 300,
              enabled: !busy,
              validator: (v) => Validators.length(v, 'Napomena', max: 300, required: false),
              decoration: const InputDecoration(helperText: 'Opcionalno, do 300 znakova.'),
            ),
          ),
          const SizedBox(height: 12),
          if (_sent != null) ...[
            ProgressLine(_sent!),
            const SizedBox(height: 6),
            Text('Šaljem snimak… ${(_sent! * 100).round()}%', textAlign: TextAlign.center, style: const TextStyle(color: AppColors.muted)),
            const SizedBox(height: 12),
          ],
          WideButton(
            label: 'Predaj snimak',
            icon: Icons.upload_outlined,
            busy: busy,
            onPressed: _send,
            disabledReason: recorded
                ? null
                : _stage == _Stage.empty
                    ? 'Prvo snimite učenje.'
                    : 'Zaustavite snimanje da biste mogli predati snimak.',
          ),
        ],
      ),
    );
  }

  String _stageText() => switch (_stage) {
        _Stage.empty => 'spremno za snimanje',
        _Stage.recording => 'snimanje u toku',
        _Stage.paused => 'pauzirano',
        _Stage.recorded => 'snimak je spreman',
      };

  Widget _permissionInfo() => Column(
        children: [
          const Text('Za snimanje je potrebna dozvola za mikrofon. Uključite je u postavkama aplikacije.', textAlign: TextAlign.center),
          const SizedBox(height: 10),
          Wrap(
            spacing: 10,
            children: [
              const OutlinedButton(onPressed: openAppSettings, child: Text('Otvori postavke')),
              FilledButton(onPressed: _start, child: const Text('Pokušaj ponovo')),
            ],
          ),
        ],
      );

  Widget _buttons() {
    final active = _stage == _Stage.recording || _stage == _Stage.paused;
    return Column(
      children: [
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            IconButton.outlined(
              tooltip: _stage == _Stage.paused ? 'Nastavi' : 'Pauza',
              iconSize: 26,
              padding: const EdgeInsets.all(14),
              onPressed: active ? (_stage == _Stage.paused ? _recorder.resume : _recorder.pause) : null,
              icon: Icon(_stage == _Stage.paused ? Icons.play_arrow : Icons.pause),
            ),
            const SizedBox(width: 16),
            IconButton.filled(
              tooltip: active ? 'Zaustavi' : 'Snimi',
              iconSize: 34,
              padding: const EdgeInsets.all(22),
              style: IconButton.styleFrom(backgroundColor: const Color(0xFFDC2626)),
              onPressed: busy || _stage == _Stage.recorded ? null : (active ? _recorder.stop : _start),
              icon: Icon(active ? Icons.stop : Icons.mic),
            ),
            const SizedBox(width: 16),
            IconButton.outlined(
              tooltip: 'Snimi ponovo',
              iconSize: 26,
              padding: const EdgeInsets.all(14),
              onPressed: busy || _stage == _Stage.empty ? null : _restart,
              icon: const Icon(Icons.replay),
            ),
          ],
        ),
        const SizedBox(height: 10),
        Text(active ? 'Pauza · Zaustavi · Snimi ponovo' : (_stage == _Stage.empty ? 'Dodirnite mikrofon za početak' : 'Preslušajte snimak ili snimite ponovo'),
            style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
      ],
    );
  }
}

/// Jačina glasa dok traje snimanje.
class _Wave extends StatelessWidget {
  const _Wave(this.levels);
  final List<double> levels;

  @override
  Widget build(BuildContext context) => SizedBox(
        height: 60,
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            for (final level in levels)
              Container(
                width: 4,
                height: 6 + level * 54,
                margin: const EdgeInsets.symmetric(horizontal: 1.5),
                decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(3)),
              ),
          ],
        ),
      );
}
