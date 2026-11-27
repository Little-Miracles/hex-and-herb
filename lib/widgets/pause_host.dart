import 'package:flutter/material.dart';

import '../game/pause_controller.dart';
import '../theme.dart';
import 'exit_door.dart';

/// Wraps the whole app (see `MaterialApp.builder`). While the game is paused
/// the animations are muted, a light dark veil covers the screen (the scene
/// stays visible for a screenshot) and one big resume button sits in the
/// middle. The veil takes every tap, so the scene below does nothing.
/// The app going to the background pauses the game the same way.
class PauseHost extends StatefulWidget {
  const PauseHost(
      {super.key, required this.child, this.controller, this.onLeave});

  final Widget child;

  /// The exit door's answer: leave the game, keeping the progress or not.
  /// The app goes to the title screen (a browser tab cannot be closed).
  final Future<void> Function({required bool keepProgress})? onLeave;

  /// Tests pass their own; the app uses [PauseController.instance].
  final PauseController? controller;

  @override
  State<PauseHost> createState() => _PauseHostState();
}

class _PauseHostState extends State<PauseHost> with WidgetsBindingObserver {
  PauseController get _c => widget.controller ?? PauseController.instance;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    // inactive, hidden and paused all stop the game; coming back does not
    // resume it, the player taps the resume button.
    if (state != AppLifecycleState.resumed) _c.pause();
  }

  bool _leaving = false;

  Future<void> _leave(bool keep) async {
    if (_leaving) return;
    _leaving = true;
    _c.resume();
    try {
      await widget.onLeave?.call(keepProgress: keep);
    } finally {
      _leaving = false;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _c,
      builder: (context, _) {
        final paused = _c.paused;
        return Stack(
          fit: StackFit.expand,
          children: [
            TickerMode(enabled: !paused, child: widget.child),
            if (paused && !_c.exitAsked) PauseVeil(onResume: _c.resume),
            if (paused && _c.exitAsked)
              ExitVeil(
                onStay: _c.resume,
                onSave: () => _leave(true),
                onDiscard: () => _leave(false),
              ),
          ],
        );
      },
    );
  }
}

/// The veil and the big resume button.
class PauseVeil extends StatelessWidget {
  const PauseVeil({super.key, required this.onResume});

  static const Key resumeKey = ValueKey('pause_resume');

  final VoidCallback onResume;

  @override
  Widget build(BuildContext context) {
    return Material(
      type: MaterialType.transparency,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () {},
        child: ColoredBox(
          color: const Color(0x66000000),
          child: Center(
            child: GestureDetector(
              key: resumeKey,
              onTap: onResume,
              child: Container(
                width: 112,
                height: 112,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: const Color(0x99000000),
                  border: Border.all(color: HexColors.silver, width: 3),
                ),
                child: const Icon(Icons.play_arrow_rounded,
                    size: 80, color: HexColors.silver),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// The pause button of the top bar.
class PauseButton extends StatelessWidget {
  const PauseButton({super.key, this.iconColor = HexColors.silver});

  static const Key buttonKey = ValueKey('pause_button');

  final Color iconColor;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 44,
      height: 44,
      child: IconButton(
        key: buttonKey,
        icon: Icon(Icons.pause, color: iconColor),
        padding: EdgeInsets.zero,
        constraints: const BoxConstraints(),
        onPressed: PauseController.instance.pause,
      ),
    );
  }
}
