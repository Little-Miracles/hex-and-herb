import 'package:audioplayers/audioplayers.dart';
import 'package:flutter/foundation.dart';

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
  Future<void> playOnce(String assetPath, AudioState audioState) async {
    if (!_playbackAllowed || !audioState.isSoundOn) return;

    final stripped = assetPath.startsWith('assets/')
        ? assetPath.substring('assets/'.length)
        : assetPath;

    try {
      await _player?.dispose();
      _player = AudioPlayer();
      await _player!.setReleaseMode(ReleaseMode.release);
      await _player!.setVolume(1.0);
      await _player!.setSourceAsset(stripped);
      await _player!.resume();
    } on Exception catch (e) {
      debugPrint('[AudioService] failed to playOnce "$assetPath": $e');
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

  /// Stops any current playback and disposes the underlying [AudioPlayer].
  Future<void> stop() async {
    await _player?.stop();
    await _player?.dispose();
    _player = null;
  }
}
