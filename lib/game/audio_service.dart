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

  /// Stops any current playback and disposes the underlying [AudioPlayer].
  Future<void> stop() async {
    await _player?.stop();
    await _player?.dispose();
    _player = null;
  }
}
