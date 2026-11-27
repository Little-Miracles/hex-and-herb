import 'dart:async';

import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart' show rootBundle;

import 'audio_state.dart';

/// Singleton audio service that wraps [audioplayers] and enforces two rules:
///
/// 1. Playback is blocked until [allowPlayback] is called (satisfying the
///    browser autoplay policy — only triggered by an explicit user gesture).
/// 2. Playback is blocked when [AudioState.isSoundOn] is `false`.
///
/// Call sites pass full Flutter asset paths (e.g. `'assets/audio/footsteps.mp3'`).
/// [audioplayers]' [AssetSource] automatically prepends `'assets/'`, so we
/// strip that prefix before handing the path over.
class AudioService {
  AudioService._();
  static final AudioService instance = AudioService._();

  bool _playbackAllowed = false;
  AudioPlayer? _player;

  /// Called once when the player taps Play on the Title Screen.
  /// After this call, [play] will forward requests to the audio backend.
  void allowPlayback() {
    _playbackAllowed = true;
  }

  /// Plays [assetPath] (e.g. `'assets/audio/footsteps.mp3'`).
  ///
  /// Does nothing if [_playbackAllowed] is `false` or
  /// [AudioState.isSoundOn] is `false`. Catches [Exception] and logs the
  /// path with [debugPrint] rather than rethrowing.
  Future<void> play(String assetPath, AudioState audioState) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return;

    // audioplayers' AssetSource prepends 'assets/' internally, so strip it
    // to avoid a doubled prefix ('assets/assets/audio/...').
    final stripped = assetPath.startsWith('assets/')
        ? assetPath.substring('assets/'.length)
        : assetPath;

    try {
      await _player?.dispose();
      _player = AudioPlayer();
      await _player!.setSourceAsset(stripped);
      await _player!.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to play "$assetPath": $e');
      await _player?.dispose();
      _player = null;
    }
  }

  /// Plays [assetPath] on repeat (e.g. `'assets/audio/academy_chimes.mp3'`).
  ///
  /// Mirrors [play] exactly (same guards, asset-prefix strip, and failure
  /// handling) but sets [ReleaseMode.loop] so the sound repeats until another
  /// call to [play]/[loop] or [stop] disposes the single [_player] — keeping
  /// the no-overlap, single-player design intact.
  Future<void> loop(String assetPath, AudioState audioState) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return;

    // audioplayers' AssetSource prepends 'assets/' internally, so strip it
    // to avoid a doubled prefix ('assets/assets/audio/...').
    final stripped = assetPath.startsWith('assets/')
        ? assetPath.substring('assets/'.length)
        : assetPath;

    try {
      await _player?.dispose();
      _player = AudioPlayer();
      await _player!.setReleaseMode(ReleaseMode.loop);
      await _player!.setSourceAsset(stripped);
      await _player!.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to loop "$assetPath": $e');
      await _player?.dispose();
      _player = null;
    }
  }

  /// Plays [assetPath] exactly once, to its natural end ([ReleaseMode.release]).
  ///
  /// Mirrors [play]'s guards, asset-prefix strip and failure handling, but does
  /// not loop. The volume is reset to full in case a previous [fadeOut] left the
  /// shared player quiet. Still a single player, so no two sounds overlap.
  Future<void> playOnce(String assetPath, AudioState audioState,
      {double volume = 1.0}) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return;

    final stripped = assetPath.startsWith('assets/')
        ? assetPath.substring('assets/'.length)
        : assetPath;

    try {
      await _player?.dispose();
      _player = AudioPlayer();
      await _player!.setReleaseMode(ReleaseMode.release);
      await _player!.setVolume(volume.clamp(0.0, 1.0));
      await _player!.setSourceAsset(stripped);
      await _player!.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to playOnce "$assetPath": $e');
      await _player?.dispose();
      _player = null;
    }
  }

  /// Effects the author adds later: while a file is missing it stays silent.
  static const String purrSound = 'assets/audio/purr.mp3';
  static const String grindSound = 'assets/audio/grind.mp3';

  /// The right-bundle chime reuses an existing sound.
  static const String chimeSound = 'assets/audio/academy_chimes.mp3';

  final Map<String, bool> _present = {};

  // ── The effect layer ─────────────────────────────────────────────────────
  // Short effects (a thump, a rustle, a pop) and the quill's scratching on
  // their own players, so they never cut a character's voice and a voice
  // never cuts them. The single [_player] keeps the voices and music.

  final List<AudioPlayer> _layer = [];
  AudioPlayer? _layerLoop;

  /// Plays [assetPath] once on the effect layer, over whatever is playing.
  /// A missing file or a muted game plays nothing and throws nothing.
  Future<bool> playLayer(String assetPath, AudioState audioState,
      {double volume = 1.0}) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return false;
    if (!await _exists(assetPath)) return false;
    final player = AudioPlayer();
    _layer.add(player);
    try {
      await player.setReleaseMode(ReleaseMode.release);
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.setSourceAsset(_strip(assetPath));
      player.onPlayerComplete.first.then((_) {
        _layer.remove(player);
        player.dispose();
      }).ignore();
      await player.resume();
      return true;
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to playLayer "$assetPath": $e');
      _layer.remove(player);
      await player.dispose();
      return false;
    }
  }

  /// Loops [assetPath] on the effect layer (one loop at a time) until
  /// [stopLayer].
  Future<void> loopLayer(String assetPath, AudioState audioState,
      {double volume = 1.0}) async {
    await stopLayerLoop();
    if (!_playbackAllowed || !audioState.isSoundOn) return;
    if (!await _exists(assetPath)) return;
    final player = AudioPlayer();
    _layerLoop = player;
    try {
      await player.setReleaseMode(ReleaseMode.loop);
      await player.setVolume(volume.clamp(0.0, 1.0));
      await player.setSourceAsset(_strip(assetPath));
      if (_layerLoop == player) await player.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to loopLayer "$assetPath": $e');
      if (_layerLoop == player) _layerLoop = null;
      await player.dispose();
    }
  }

  /// Stops the layer's loop (the effects that are playing end by themselves).
  Future<void> stopLayerLoop() async {
    final p = _layerLoop;
    _layerLoop = null;
    await p?.dispose();
  }

  /// Stops everything on the effect layer (leaving a screen, muting).
  Future<void> stopLayer() async {
    await stopLayerLoop();
    final all = List<AudioPlayer>.of(_layer);
    _layer.clear();
    for (final p in all) {
      await p.dispose();
    }
  }

  static String _strip(String assetPath) => assetPath.startsWith('assets/')
      ? assetPath.substring('assets/'.length)
      : assetPath;

  Future<bool> _exists(String assetPath) async {
    var present = _present[assetPath];
    if (present == null) {
      try {
        await rootBundle.load(assetPath);
        present = true;
      } catch (_) {
        present = false;
      }
      _present[assetPath] = present;
    }
    return present;
  }

  /// Plays an effect once, only when the sound is on AND the file exists.
  /// A missing file plays nothing, throws nothing and leaves the sound that
  /// is playing alone. Returns true when a sound was started.
  Future<bool> playEffect(String assetPath, AudioState audioState,
      {double volume = 1.0}) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return false;
    var present = _present[assetPath];
    if (present == null) {
      try {
        await rootBundle.load(assetPath);
        present = true;
      } catch (_) {
        present = false;
      }
      _present[assetPath] = present;
    }
    if (!present) return false;
    await playOnce(assetPath, audioState, volume: volume);
    return true;
  }

  StreamSubscription<void>? _chain;

  /// Plays [startPath] once, then on the SAME player [loopPath] on repeat at
  /// [loopVolume] (a character's start sound and its quiet bed). Stopping or
  /// replacing the player cancels the pending switch, so a loop can never
  /// outlive the sound that owns the player.
  Future<void> playThenLoop(String startPath, String loopPath,
      AudioState audioState, double startVolume, double loopVolume) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return;
    String strip(String p) =>
        p.startsWith('assets/') ? p.substring('assets/'.length) : p;
    try {
      await _chain?.cancel();
      _chain = null;
      await _player?.dispose();
      final player = AudioPlayer();
      _player = player;
      await player.setReleaseMode(ReleaseMode.stop);
      await player.setVolume(startVolume.clamp(0.0, 1.0));
      await player.setSourceAsset(strip(startPath));
      _chain = player.onPlayerComplete.listen((_) async {
        await _chain?.cancel();
        _chain = null;
        if (!identical(_player, player)) return;
        try {
          await player.setReleaseMode(ReleaseMode.loop);
          await player.setVolume(loopVolume.clamp(0.0, 1.0));
          await player.setSourceAsset(strip(loopPath));
          if (identical(_player, player)) await player.resume();
        } on Exception catch (e) {
          debugPrint('[AudioService] failed to loop "$loopPath": $e');
        }
      });
      await player.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to playThenLoop "$startPath": $e');
      await _player?.dispose();
      _player = null;
    }
  }

  /// Fades the current sound out smoothly over [duration], then stops and
  /// disposes it. Safe to call when nothing is playing (no-op). If a new sound
  /// replaces the player mid-fade, the ramp aborts so it never fights the new
  /// sound — the single-player, no-overlap guarantee is preserved.
  Future<void> fadeOut(Duration duration) async {
    final AudioPlayer? player = _player;
    if (player == null) return;

    const int steps = 15;
    final int stepMs =
        (duration.inMilliseconds / steps).round().clamp(1, 1000);

    for (int i = steps - 1; i >= 0; i--) {
      if (!identical(_player, player)) return; // replaced by a new sound
      try {
        await player.setVolume(i / steps);
      } on Exception {
        break;
      }
      await Future<void>.delayed(Duration(milliseconds: stepMs));
    }

    if (!identical(_player, player)) return;
    try {
      await player.stop();
      await player.dispose();
    } on Exception {/* best effort */}
    if (identical(_player, player)) _player = null;
  }

  bool _resumeAfterPause = false;

  /// The game was paused: holds the sound where it is. Only a sound that was
  /// playing continues on [resumeAll].
  void pauseAll() {
    final p = _player;
    if (p == null) return;
    _resumeAfterPause = p.state == PlayerState.playing;
    p.pause().catchError((Object _) {});
  }

  void resumeAll() {
    final p = _player;
    if (p == null || !_resumeAfterPause) return;
    _resumeAfterPause = false;
    p.resume().catchError((Object _) {});
  }

  /// Stops any current playback and disposes the underlying [AudioPlayer].
  Future<void> stop() async {
    await _chain?.cancel();
    _chain = null;
    await _player?.stop();
    await _player?.dispose();
    _player = null;
  }
}
