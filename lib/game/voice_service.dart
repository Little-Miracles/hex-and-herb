import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'audio_service.dart';
import 'audio_state.dart';

/// Plays one voice file at a time. The real one uses the single player of
/// [AudioService]; tests use a fake.
abstract class VoiceBackend {
  /// Starts [assetPath] once. Must replace whatever this backend plays.
  Future<void> play(String assetPath, double volume, AudioState audio);

  /// Plays [startPath] once and, on the SAME player, [loopPath] on repeat at
  /// [loopVolume] as soon as the start clip ends. Replaces whatever plays.
  Future<void> playThenLoop(String startPath, String loopPath,
      double startVolume, double loopVolume, AudioState audio);

  /// Stops the sound at once (no-op when nothing plays).
  Future<void> stop();
}

class AudioServiceVoiceBackend implements VoiceBackend {
  const AudioServiceVoiceBackend();

  @override
  Future<void> play(String assetPath, double volume, AudioState audio) =>
      AudioService.instance.playOnce(assetPath, audio, volume: volume);

  @override
  Future<void> playThenLoop(String startPath, String loopPath,
          double startVolume, double loopVolume, AudioState audio) =>
      AudioService.instance
          .playThenLoop(startPath, loopPath, audio, startVolume, loopVolume);

  @override
  Future<void> stop() => AudioService.instance.stop();
}

/// The sounds of one speaker (`voices` in dialogue.json): a start sound that
/// plays once, and an optional quiet loop while the bubble is on screen.
class VoiceDef {
  const VoiceDef(this.start, [this.loop]);
  final String start;
  final String? loop;

  factory VoiceDef.fromJson(Object? raw) {
    if (raw is Map) {
      final loop = raw['loop']?.toString();
      return VoiceDef(raw['start'].toString(),
          (loop == null || loop.isEmpty) ? null : loop);
    }
    return VoiceDef(raw.toString());
  }
}

/// The talk sounds of dialogue.md: each speaker has a short sound that plays
/// once when their bubble starts typing. Which sound belongs to whom is data
/// (`voices` in `assets/data/dialogue.json`).
///
/// One speaker at a time: a new voice stops the previous one first, and a
/// call that was overtaken by a newer one never starts. With sound off
/// nothing plays.
class VoiceService {
  VoiceService({VoiceBackend? backend, DateTime Function()? clock})
      : backend = backend ?? const AudioServiceVoiceBackend(),
        _clock = clock ?? DateTime.now;

  static final VoiceService instance = VoiceService();

  VoiceBackend backend;
  final DateTime Function() _clock;

  /// The voice files are 0.6 to 0.9 s long.
  static const Duration clipLength = Duration(milliseconds: 1000);

  /// The loop plays at this volume under the speaker's start sound.
  static const double loopVolume = 0.5;

  Map<String, VoiceDef> _voices = const {};
  Map<String, String> _lineSounds = const {};
  bool _loaded = false;
  int _token = 0;
  String? _current;
  bool _currentLoops = false;
  DateTime? _startedAt;

  /// Speaker id -> its sounds (file names without extension).
  Map<String, VoiceDef> get voices => _voices;

  /// Line key -> one human sound (the apprentice).
  Map<String, String> get lineSounds => _lineSounds;

  @visibleForTesting
  void setVoicesForTesting(Map<String, VoiceDef> voices,
      {Map<String, String> lineSounds = const {}}) {
    _voices = Map.of(voices);
    _lineSounds = Map.of(lineSounds);
    _loaded = true;
  }

  /// Drops a voice chain left behind by a widget test that failed midway
  /// (its fake clock never runs again, so the next test would wait forever).
  @visibleForTesting
  void resetQueueForTesting() {
    _queue = Future<void>.value();
    _token++;
    _current = null;
    _currentLoops = false;
    _startedAt = null;
  }

  /// True when [speaker]'s voice loops while the bubble is on screen.
  bool hasLoop(String speaker) => _voices[speaker]?.loop != null;

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json =
          jsonDecode(await rootBundle.loadString('assets/data/dialogue.json'))
              as Map<String, dynamic>;
      final raw = json['voices'];
      if (raw is Map<String, dynamic>) {
        _voices = {
          for (final e in raw.entries) e.key: VoiceDef.fromJson(e.value),
        };
      }
      final lines = json['lineSounds'];
      if (lines is Map<String, dynamic>) {
        _lineSounds = {
          for (final e in lines.entries) e.key: e.value.toString()
        };
      }
      _loaded = true;
    } catch (e) {
      debugPrint('[VoiceService] could not load voices: $e');
    }
  }

  // Every start and stop runs after the one before it, so a stop that is
  // still in flight can never let two voices run together.
  Future<void> _queue = Future<void>.value();

  Future<void> _start(
      String speaker, String file, AudioState audio, double volume,
      {String? loop}) {
    final mine = ++_token;
    _current = speaker;
    _currentLoops = loop != null;
    _startedAt = _clock();
    final run = _queue.then((_) async {
      if (mine != _token || !audio.isSoundOn) return; // overtaken or muted
      await backend.stop();
      if (mine != _token || !audio.isSoundOn) return;
      if (loop == null) {
        await backend.play('assets/audio/$file.mp3', volume, audio);
      } else {
        await backend.playThenLoop('assets/audio/$file.mp3',
            'assets/audio/$loop.mp3', volume, loopVolume, audio);
      }
    });
    _queue = run.catchError((Object e) {
      debugPrint('[VoiceService] $e');
    });
    return run;
  }

  /// A bubble of [speaker] starts. A sound for the line ([lineKey] in
  /// `lineSounds`) wins and plays once; otherwise the speaker's start sound
  /// plays once and, if the speaker has one, the loop follows on the same
  /// player until [stop]. Quieter when [volume] < 1. A speaker without a
  /// voice and a line without a sound play nothing.
  Future<void> speak(String speaker, AudioState audio,
      {double volume = 1.0, String? lineKey}) {
    if (!audio.isSoundOn) return Future<void>.value();
    final lineSound = lineKey == null ? null : _lineSounds[lineKey];
    if (lineSound != null) return _start(speaker, lineSound, audio, volume);
    final voice = _voices[speaker];
    if (voice == null) return _silence(speaker);
    return _start(speaker, voice.start, audio, volume, loop: voice.loop);
  }

  /// A speaker without a sound takes the turn: whatever the speaker before
  /// played (a loop!) stops, because that bubble is no longer the one talking.
  Future<void> _silence(String speaker) {
    final hadVoice = _current != null;
    final mine = ++_token;
    _current = speaker;
    _currentLoops = false;
    _startedAt = _clock();
    if (!hadVoice) return Future<void>.value();
    final run = _queue.then((_) async {
      if (mine != _token) return; // a newer voice owns the player now
      await backend.stop();
    });
    _queue = run.catchError((Object e) {
      debugPrint('[VoiceService] $e');
    });
    return run;
  }

  /// Plays [file] (a name from the data, not a speaker) once, e.g. the
  /// distant Water Spirit. Follows the same one-at-a-time rule.
  Future<void> speakFile(String file, AudioState audio, {double volume = 1.0}) {
    if (!audio.isSoundOn) return Future<void>.value();
    return _start(file, file, audio, volume);
  }

  /// The player tapped to show the whole text. The bubble is still on
  /// screen, so a looping voice goes on; a short voice is cut as before.
  void skipTyping(String speaker) {
    if (_current == speaker && _currentLoops) return;
    stop(speaker);
  }

  /// Stops [speaker]'s voice if it is the one still playing (a bubble that
  /// closed or was skipped). A loop always stops; a short clip that has
  /// already ended is left alone. Other sounds are left alone.
  void stop(String speaker) {
    if (_current != speaker) return;
    final started = _startedAt;
    final loops = _currentLoops;
    _current = null;
    _currentLoops = false;
    _token++;
    if (!loops &&
        (started == null || _clock().difference(started) >= clipLength)) {
      return;
    }
    _queue = _queue.then((_) => backend.stop()).catchError((Object e) {
      debugPrint('[VoiceService] $e');
    });
  }
}
