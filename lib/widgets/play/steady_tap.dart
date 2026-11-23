import 'package:flutter/widgets.dart';

/// A tap that survives a click moving a pixel or two. Inside the panorama
/// the room's horizontal drag wins the gesture arena on the smallest move
/// (a trackpad click in the browser), so a plain tap is lost (23 Nov). This
/// listens to the raw pointer instead: up within [slop] of down is a tap.
class SteadyTap extends StatefulWidget {
  const SteadyTap({super.key, required this.onTap, this.child, this.slop = 18});

  final VoidCallback onTap;
  final Widget? child;
  final double slop;

  @override
  State<SteadyTap> createState() => _SteadyTapState();
}

class _SteadyTapState extends State<SteadyTap> {
  Offset? _down;

  @override
  Widget build(BuildContext context) => Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (e) => _down = e.position,
        onPointerCancel: (_) => _down = null,
        onPointerUp: (e) {
          final d = _down;
          _down = null;
          if (d != null && (e.position - d).distance <= widget.slop) {
            widget.onTap();
          }
        },
        child: widget.child ?? const SizedBox.expand(),
      );
}
