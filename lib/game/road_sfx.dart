import 'dart:async';

import 'audio_service.dart';
import 'audio_state.dart';
import 'voice_service.dart';

/// Plays one sound: a full asset path and the sound toggle.
typedef SfxPlay = Future<void> Function(String path, AudioState audio);

/// Named sounds of the Yaga road. Gates on the sound toggle, waits the
/// configured length of a sound (there is no completion callback) and stops
/// everything the moment the sound goes off.
class RoadSfx {
  RoadSfx({
    required AudioState audio,
    required Map<String, double> seconds,
    SfxPlay? play,
    Future<void> Function()? stop,
    void Function()? stopVoice,
  })  : _audio = audio,
        _seconds = Map<String, double>.of(seconds),
        _play = play ?? _defaultPlay,
        _stop = stop ?? AudioService.instance.stop,
        _stopVoice = stopVoice ?? _defaultStopVoice {
    _wasOn = audio.isSoundOn;
    _audio.addListener(_onAudioChanged);
  }

  final AudioState _audio;
  final Map<String, double> _seconds;
  final SfxPlay _play;
  final Future<void> Function() _stop;
  final void Function() _stopVoice;
  late bool _wasOn;
  bool _disposed = false;

  static Future<void> _defaultPlay(String path, AudioState audio) =>
      AudioService.instance.playOnce(path, audio);

  // VoiceService.stop only acts on the speaker that is playing now and the
  // current one is private, so ask every known speaker and file name.
  static void _defaultStopVoice() {
    final voices = VoiceService.instance;
    final names = <String>{
      ...voices.voices.keys,
      for (final v in voices.voices.values) v.start,
      ...voices.lineSounds.values,
    };
    for (final name in names) {
      voices.stop(name);
    }
  }

  void _onAudioChanged() {
    final on = _audio.isSoundOn;
    final turnedOff = _wasOn && !on;
    _wasOn = on;
    if (turnedOff && !_disposed) {
      unawaited(stopAll());
    }
  }

  /// Plays `assets/audio/<name>.mp3`. Does nothing when the sound is off.
  Future<void> play(String name) async {
    if (_disposed || !_audio.isSoundOn) return;
    await _play('assets/audio/$name.mp3', _audio);
  }

  /// Plays [name], then waits its configured length. With the sound off it
  /// returns at once; the caller keeps the pacing with its own timers.
  Future<void> playAndWait(String name) async {
    if (_disposed || !_audio.isSoundOn) return;
    await play(name);
    final secs = _seconds[name] ?? 0.0;
    if (secs > 0) {
      await Future<void>.delayed(Duration(milliseconds: (secs * 1000).round()));
    }
  }

  /// Stops the current sound and any speaker voice.
  Future<void> stopAll() async {
    try {
      _stopVoice();
    } catch (_) {/* best effort */}
    try {
      await _stop();
    } catch (_) {/* best effort */}
  }

  /// Removes the [AudioState] listener.
  void dispose() {
    if (_disposed) return;
    _disposed = true;
    _audio.removeListener(_onAudioChanged);
  }
}
