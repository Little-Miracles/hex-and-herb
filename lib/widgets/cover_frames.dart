import '../game/pause_controller.dart';
import 'dart:async';

import 'package:flutter/material.dart';

/// Square backdrop frames filling the whole screen (BoxFit.cover), swapped at
/// [fps]. Frames must already be preloaded: no placeholder is ever shown, the
/// widget just paints black until the first frame decodes.
class CoverFrames extends StatefulWidget {
  const CoverFrames({
    super.key,
    required this.frames,
    required this.fps,
    this.loop = false,
    this.onComplete,
    this.alignment = Alignment.center,
  });

  /// Which part of the picture shows when it is wider than the screen.
  final Alignment alignment;

  final List<String> frames;
  final double fps;
  final bool loop;
  final VoidCallback? onComplete;

  @override
  State<CoverFrames> createState() => _CoverFramesState();
}

class _CoverFramesState extends State<CoverFrames> {
  Timer? _timer;
  int _index = 0;

  @override
  void initState() {
    super.initState();
    _timer = PausableTimer.periodic(
      Duration(microseconds: (1e6 / widget.fps).round()),
      (_) {
        if (!mounted) return;
        final last = widget.frames.length - 1;
        if (_index >= last) {
          if (!widget.loop) {
            _timer?.cancel();
            widget.onComplete?.call();
            return;
          }
          setState(() => _index = 0);
        } else {
          setState(() => _index++);
        }
      },
    );
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      CoverImage(path: widget.frames[_index], alignment: widget.alignment);
}

/// One square image painted with BoxFit.cover over the whole screen.
class CoverImage extends StatelessWidget {
  const CoverImage(
      {super.key, required this.path, this.alignment = Alignment.center});

  final String path;
  final Alignment alignment;

  @override
  Widget build(BuildContext context) => Image.asset(
        path,
        fit: BoxFit.cover,
        alignment: alignment,
        width: double.infinity,
        height: double.infinity,
        gaplessPlayback: true,
        errorBuilder: (_, __, ___) => const ColoredBox(color: Colors.black),
      );
}

/// Maps fractions of a square backdrop to screen coordinates with the same
/// cover transform the backdrop is painted with.
class CoverMapper {
  const CoverMapper(this.size, {this.pan = 0.5});

  final Size size;

  /// Where the view stands when the picture is wider than the screen:
  /// 0 = left edge, 1 = right edge (the same number as the image alignment
  /// `2 * pan - 1`). The middle, 0.5, is the plain centred cover.
  final double pan;

  /// Side of the displayed square (it is scaled until it covers the screen).
  double get side => size.width > size.height ? size.width : size.height;

  Offset toScreen(double x, double y) => Offset(
        (size.width - side) * pan + x * side,
        (size.height - side) / 2 + y * side,
      );
}
