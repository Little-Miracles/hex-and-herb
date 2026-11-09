import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

/// Frames that can be decoded, in order. A frame that fails is skipped.
/// [probe] is injectable so a test can mark any subset of frames as missing.
Future<List<String>> decodableFrames(
  BuildContext context,
  List<String> frames, {
  Future<bool> Function(String path)? probe,
}) async {
  final check = probe ?? (String p) => _decodes(context, p);
  final ok = <String>[];
  for (final f in frames) {
    if (!context.mounted) break;
    if (await check(f)) ok.add(f);
  }
  return ok;
}

Future<bool> _decodes(BuildContext context, String path) async {
  var failed = false;
  try {
    await precacheImage(AssetImage(path), context,
        onError: (_, __) => failed = true);
  } catch (_) {
    failed = true;
  }
  return !failed;
}

/// Plays a clip of already decodable frames: fades in, swaps frames at [fps],
/// holds the last one while it fades out, then calls [onFinished] once.
/// Frames fill the screen with BoxFit.cover like the backdrop.
class PathClipPlayer extends StatefulWidget {
  const PathClipPlayer({
    super.key,
    required this.frames,
    required this.fps,
    required this.onFinished,
    this.fade = const Duration(milliseconds: 300),
  });

  final List<String> frames;
  final double fps;
  final VoidCallback onFinished;
  final Duration fade;

  @override
  State<PathClipPlayer> createState() => _PathClipPlayerState();
}

class _PathClipPlayerState extends State<PathClipPlayer>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;
  int _index = 0;
  double _opacity = 0;
  bool _finished = false;

  double get _fadeSec => widget.fade.inMilliseconds / 1000;
  double get _playSec => widget.frames.length / widget.fps;

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    if (widget.frames.isEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _finish());
    } else {
      _ticker.start();
    }
  }

  void _onTick(Duration elapsed) {
    final t = elapsed.inMicroseconds / 1e6;
    final total = _playSec + _fadeSec;
    final index = (t * widget.fps).floor().clamp(0, widget.frames.length - 1);
    final fadeIn = _fadeSec <= 0 ? 1.0 : t / _fadeSec;
    final fadeOut = _fadeSec <= 0 ? 1.0 : (total - t) / _fadeSec;
    final opacity = (fadeIn < fadeOut ? fadeIn : fadeOut).clamp(0.0, 1.0);
    if (index != _index || opacity != _opacity) {
      setState(() {
        _index = index;
        _opacity = opacity;
      });
    }
    if (t >= total) _finish();
  }

  void _finish() {
    if (_finished) return;
    _finished = true;
    _ticker.stop();
    widget.onFinished();
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.frames.isEmpty) return const SizedBox.shrink();
    return IgnorePointer(
      child: Opacity(
        opacity: _opacity,
        child: Image.asset(
          widget.frames[_index],
          fit: BoxFit.cover,
          width: double.infinity,
          height: double.infinity,
          gaplessPlayback: true,
          errorBuilder: (_, __, ___) => const SizedBox.shrink(),
        ),
      ),
    );
  }
}
