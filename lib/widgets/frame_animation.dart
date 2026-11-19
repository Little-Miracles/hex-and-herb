import 'package:flutter/material.dart';
import 'package:flutter/scheduler.dart';

import 'placeholder_asset.dart';

/// Cycles through a list of image asset paths at a given frame rate.
///
/// All frames are precached via [precacheImage] before playback begins, so
/// there is no decode-stutter between frames. [gaplessPlayback] is enabled on
/// [Image.asset] for the same reason.
///
/// Uses a [Ticker] (via [SingleTickerProviderStateMixin]) to advance
/// [_frameIndex] at [1 / fps] second intervals.
///
/// When [loop] is `false` and the last frame has been shown, [onComplete] is
/// called once and the ticker is stopped.
class FrameAnimationWidget extends StatefulWidget {
  const FrameAnimationWidget({
    super.key,
    required this.frames,
    required this.fps,
    this.loop = true,
    this.onComplete,
    this.fit = BoxFit.contain,
    this.placeholderColor = Colors.teal,
    this.placeholderLabel = 'Animation',
    this.width,
    this.height,
    this.loading,
  }) : assert(frames.length > 0, 'frames must not be empty'),
       assert(fps > 0, 'fps must be positive');

  final List<String> frames;
  final double fps;
  final bool loop;
  final VoidCallback? onComplete;
  final BoxFit fit;
  final Color placeholderColor;
  final String placeholderLabel;
  final double? width;
  final double? height;

  /// Shown while the frames load instead of the coloured placeholder (a
  /// character must not flash as a box; 19 Nov).
  final Widget? loading;

  @override
  State<FrameAnimationWidget> createState() => _FrameAnimationWidgetState();
}

class _FrameAnimationWidgetState extends State<FrameAnimationWidget>
    with SingleTickerProviderStateMixin {
  late final Ticker _ticker;

  int  _frameIndex = 0;
  bool _completed  = false;
  bool _precached  = false;  // ticker only starts once all frames are ready

  @override
  void initState() {
    super.initState();
    _ticker = createTicker(_onTick);
    // Precaching requires context — done in didChangeDependencies.
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (!_precached) {
      _precacheAndStart();
    }
  }

  Future<void> _precacheAndStart() async {
    // Fire all precache futures concurrently, then start the ticker.
    await Future.wait(
      widget.frames.map(
        (path) => precacheImage(AssetImage(path), context).catchError((_) {
          // Missing asset: placeholder will show at paint time; don't stall.
        }),
      ),
    );
    if (!mounted) return;
    setState(() => _precached = true);
    _ticker.start();
  }

  void _onTick(Duration elapsed) {
    if (_completed) return;

    final frameDuration =
        Duration(microseconds: (1e6 / widget.fps).round());
    final totalFrames = elapsed.inMicroseconds ~/ frameDuration.inMicroseconds;

    if (!widget.loop) {
      final cappedIndex = totalFrames.clamp(0, widget.frames.length - 1);
      if (cappedIndex != _frameIndex) {
        setState(() => _frameIndex = cappedIndex);
        if (cappedIndex == widget.frames.length - 1) {
          _completed = true;
          _ticker.stop();
          widget.onComplete?.call();
        }
      }
    } else {
      final targetIndex = totalFrames % widget.frames.length;
      if (targetIndex != _frameIndex) {
        setState(() => _frameIndex = targetIndex);
      }
    }
  }

  @override
  void dispose() {
    _ticker.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    // Show placeholder while frames are being precached.
    if (!_precached) {
      if (widget.loading != null) return widget.loading!;
      return PlaceholderWidget(
        color: widget.placeholderColor,
        label: widget.placeholderLabel,
        width: widget.width,
        height: widget.height,
      );
    }

    return Image.asset(
      widget.frames[_frameIndex],
      width: widget.width,
      height: widget.height,
      fit: widget.fit,
      gaplessPlayback: true,
      errorBuilder: (_, __, ___) => PlaceholderWidget(
        color: widget.placeholderColor,
        label: widget.placeholderLabel,
        width: widget.width,
        height: widget.height,
      ),
    );
  }
}
