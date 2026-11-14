import 'package:flutter/material.dart';

import '../game/storeroom_state.dart';
import 'book_overlay.dart';
import 'storeroom_window.dart' show kSatchelImage;

/// The packed satchel in the top bar, between the score and the book (14 Nov).
/// It shows up (with a little bounce) once the satchel is packed and stays on
/// every screen after; tapping it opens the book on the Artifacts page, where
/// the satchel's things are listed.
class SatchelButton extends StatefulWidget {
  const SatchelButton({super.key, this.size = 40});

  final double size;

  static const Key buttonKey = Key('top_bar_satchel');

  /// While set, a scene needs something from the satchel (the crossroads
  /// wants the candle): the satchel glows, and a tap calls this instead of
  /// opening the book.
  static final ValueNotifier<VoidCallback?> takeOver =
      ValueNotifier<VoidCallback?>(null);

  @override
  State<SatchelButton> createState() => _SatchelButtonState();
}

class _SatchelButtonState extends State<SatchelButton>
    with TickerProviderStateMixin {
  final StoreroomState _state = StoreroomState.instance;
  late final AnimationController _pop;
  late final AnimationController _glow;
  bool _shown = false;

  @override
  void initState() {
    super.initState();
    _pop = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 650));
    _glow = AnimationController(
        vsync: this, duration: const Duration(milliseconds: 900));
    _state.addListener(_changed);
    SatchelButton.takeOver.addListener(_takeOverChanged);
    _takeOverChanged();
    // Already packed (a later screen, a returning visit): no bounce.
    _shown = _state.canContinue;
    if (_shown) _pop.value = 1;
    _state.load().then((_) => _changed());
  }

  @override
  void dispose() {
    _state.removeListener(_changed);
    SatchelButton.takeOver.removeListener(_takeOverChanged);
    _pop.dispose();
    _glow.dispose();
    super.dispose();
  }

  void _takeOverChanged() {
    if (!mounted) return;
    if (SatchelButton.takeOver.value != null) {
      _glow.repeat(reverse: true);
    } else {
      _glow
        ..stop()
        ..value = 0;
    }
    setState(() {});
  }

  void _changed() {
    if (!mounted) return;
    final packed = _state.canContinue;
    if (packed && !_shown) {
      setState(() => _shown = true);
      _pop.forward(from: 0);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (!_shown) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(left: 4),
      child: ScaleTransition(
        scale: CurvedAnimation(parent: _pop, curve: Curves.elasticOut),
        child: Semantics(
          button: true,
          label: 'Satchel',
          child: InkWell(
            key: SatchelButton.buttonKey,
            borderRadius: BorderRadius.circular(8),
            onTap: () {
              final scene = SatchelButton.takeOver.value;
              if (scene != null) {
                scene();
                return;
              }
              if (BookOverlay.isOpen) return;
              BookOverlay.open(context, initialTab: BookTab.artifacts);
            },
            child: AnimatedBuilder(
              animation: _glow,
              builder: (context, child) {
                final g = Curves.easeInOut.transform(_glow.value);
                return Transform.scale(
                  scale: 1 + 0.12 * g,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      boxShadow: [
                        if (_glow.isAnimating)
                          BoxShadow(
                            color: const Color(0xFFF2C14E)
                                .withOpacity(0.25 + 0.55 * g),
                            blurRadius: 10 + 14 * g,
                            spreadRadius: 2 * g,
                          ),
                      ],
                    ),
                    child: child,
                  ),
                );
              },
              child: SizedBox(
                width: widget.size,
                height: widget.size,
                child: Image.asset(
                  kSatchelImage,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const SizedBox.shrink(),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
