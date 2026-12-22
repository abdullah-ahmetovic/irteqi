import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/api_client.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';

/// Pušta snimak: ili onaj koji je učenik upravo snimio (fajl na telefonu), ili predani snimak sa API-ja
/// (zaštićen endpoint), koji se prvo sačuva privremeno.
class AudioController with ChangeNotifier {
  AudioController.download(Future<Uint8List> Function() download, this.durationSeconds)
      : _download = download,
        _path = null;

  AudioController.file(String path, this.durationSeconds)
      : _download = null,
        _path = path;

  final Future<Uint8List> Function()? _download;
  String? _path;
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  Directory? _tempFolder;
  bool _disposed = false;

  int durationSeconds;
  Duration position = Duration.zero;
  bool isPlaying = false;
  bool isReady = false;
  String? error;

  int get second => position.inSeconds.clamp(0, durationSeconds);

  Future<void> load() async {
    error = null;
    _notify();
    try {
      if (_download != null) {
        final bytes = await _download();
        final folder = _tempFolder = await Directory.systemTemp.createTemp('irteqi_');
        _path = '${folder.path}/snimak.m4a';
        await File(_path!).writeAsBytes(bytes);
        if (_disposed) return await _deleteTemp();
      }
      _subscriptions
        ..add(_player.onPositionChanged.listen((p) {
          position = p;
          _notify();
        }))
        ..add(_player.onDurationChanged.listen((d) {
          if (d.inSeconds > 0) durationSeconds = d.inSeconds;
          _notify();
        }))
        ..add(_player.onPlayerStateChanged.listen((s) {
          isPlaying = s == PlayerState.playing;
          if (s == PlayerState.completed) position = Duration.zero;
          _notify();
        }));
      await _player.setReleaseMode(ReleaseMode.stop);
      await _player.setSource(DeviceFileSource(_path!));
      isReady = true;
    } catch (e) {
      debugPrint('Snimak: $e');
      error = 'Snimak se ne može učitati. ${e is ApiException ? e.message : 'Fajl nije ispravan ili ga uređaj ne podržava.'}';
    }
    _notify();
  }

  Future<void> toggle() => isPlaying ? _player.pause() : _player.resume();

  Future<void> seek(int seconds) async {
    position = Duration(seconds: seconds.clamp(0, durationSeconds));
    _notify();
    await _player.seek(position);
  }

  /// „▶ od 01:23“ — pusti snimak od zadane sekunde.
  Future<void> playFrom(int seconds) async {
    await seek(seconds);
    await _player.resume();
  }

  void _notify() {
    if (!_disposed) notifyListeners();
  }

  Future<void> _deleteTemp() async => _tempFolder?.delete(recursive: true);

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      s.cancel();
    }
    _player.dispose().then((_) => _deleteTemp());
    super.dispose();
  }
}

/// Dugme za puštanje, traka i vrijeme u jednom redu.
class AudioPlayerBar extends StatelessWidget {
  const AudioPlayerBar(this.controller, {super.key});

  /// null dok nema snimka (dugme je onemogućeno).
  final AudioController? controller;

  @override
  Widget build(BuildContext context) {
    final c = controller;
    if (c == null) return _bar(context, null);
    return ListenableBuilder(
      listenable: c,
      builder: (context, _) => c.error == null
          ? _bar(context, c)
          : Row(
              children: [
                Expanded(child: Text(c.error!, style: const TextStyle(fontSize: 12.5, color: AppColors.danger))),
                TextButton(onPressed: c.load, child: const Text('Ponovo')),
              ],
            ),
    );
  }

  Widget _bar(BuildContext context, AudioController? c) {
    final ready = c != null && c.isReady;
    final duration = c?.durationSeconds ?? 0;
    return Row(
      children: [
        IconButton.filled(
          tooltip: c?.isPlaying ?? false ? 'Pauza' : 'Pusti',
          onPressed: ready ? c.toggle : null,
          icon: Icon(c?.isPlaying ?? false ? Icons.pause : Icons.play_arrow),
        ),
        Expanded(
          child: Slider(
            max: duration.clamp(1, 600).toDouble(),
            value: (c?.second ?? 0).toDouble(),
            onChanged: ready ? (v) => c.seek(v.round()) : null,
          ),
        ),
        Text('${Fmt.duration(c?.second ?? 0)} / ${Fmt.duration(duration)}', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
      ],
    );
  }
}
