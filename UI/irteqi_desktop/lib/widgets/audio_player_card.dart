import 'dart:async';
import 'dart:io';
import 'dart:typed_data';

import 'package:audioplayers/audioplayers.dart';
import 'package:material_ui/material_ui.dart';

import '../providers/api_client.dart';
import '../utils/app_theme.dart';
import '../utils/formatters.dart';
import 'common.dart';

/// Upravlja snimkom: preuzme ga sa API-ja (zaštićen endpoint), sačuva privremeno i pušta.
class AudioController with ChangeNotifier {
  AudioController(this._download, this.durationSeconds);

  final Future<Uint8List> Function() _download;
  final AudioPlayer _player = AudioPlayer();
  final List<StreamSubscription<dynamic>> _subscriptions = [];
  File? _file;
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
      final bytes = await _download();
      final folder = await Directory.systemTemp.createTemp('irteqi_');
      _file = await File('${folder.path}/snimak.m4a').writeAsBytes(bytes);
      if (_disposed) return await _deleteFile();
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
      await _player.setSource(DeviceFileSource(_file!.path));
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

  Future<void> _deleteFile() async {
    try {
      await _file?.parent.delete(recursive: true);
    } on FileSystemException {
      // Windows ponekad još drži fajl; privremeni folder svakako čisti sistem.
    }
  }

  @override
  void dispose() {
    _disposed = true;
    for (final s in _subscriptions) {
      s.cancel();
    }
    _player.dispose().then((_) => _deleteFile());
    super.dispose();
  }
}

class AudioPlayerCard extends StatelessWidget {
  const AudioPlayerCard(this.controller, {super.key});
  final AudioController controller;

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: controller,
      builder: (context, _) {
        final c = controller;
        return AppCard(
          title: 'Snimak',
          subtitle: Fmt.duration(c.durationSeconds),
          child: c.error != null
              ? EmptyState(
                  c.error!,
                  icon: Icons.volume_off_outlined,
                  action: OutlinedButton(onPressed: c.load, child: const Text('Pokušaj ponovo')),
                )
              : Column(
                  children: [
                    SliderTheme(
                      data: SliderTheme.of(context).copyWith(
                        trackHeight: 6,
                        overlayShape: const RoundSliderOverlayShape(overlayRadius: 14),
                        inactiveTrackColor: AppColors.primary100,
                      ),
                      child: Slider(
                        max: c.durationSeconds.toDouble().clamp(1, double.infinity),
                        value: c.second.toDouble(),
                        onChanged: c.isReady ? (v) => c.seek(v.round()) : null,
                      ),
                    ),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(Fmt.duration(c.second), style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                          Text(Fmt.duration(c.durationSeconds), style: const TextStyle(fontSize: 12.5, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        IconButton(
                          tooltip: '5 sekundi nazad',
                          onPressed: c.isReady ? () => c.seek(c.second - 5) : null,
                          icon: const Icon(Icons.replay_5),
                        ),
                        const SizedBox(width: 14),
                        SizedBox.square(
                          dimension: 52,
                          child: c.isReady
                              ? IconButton.filled(
                                  tooltip: c.isPlaying ? 'Pauza' : 'Pusti',
                                  onPressed: c.toggle,
                                  icon: Icon(c.isPlaying ? Icons.pause : Icons.play_arrow, size: 26),
                                )
                              : const Padding(padding: EdgeInsets.all(12), child: CircularProgressIndicator(strokeWidth: 3)),
                        ),
                        const SizedBox(width: 14),
                        IconButton(
                          tooltip: '5 sekundi naprijed',
                          onPressed: c.isReady ? () => c.seek(c.second + 5) : null,
                          icon: const Icon(Icons.forward_5),
                        ),
                      ],
                    ),
                  ],
                ),
        );
      },
    );
  }
}
