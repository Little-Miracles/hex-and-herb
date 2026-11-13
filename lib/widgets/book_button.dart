
import 'package:flutter/material.dart';

import 'book_overlay.dart';
import 'finale/completion_banner.dart';
import 'placeholder_asset.dart';
import 'points_float.dart';
import '../theme.dart';

/// The persistent book control shown at the right end of the shared [TopBar]
/// on every screen after the book first appears (Requirements 6.4–6.7,
/// 9.1–9.6; layout addendum req 2).
///
/// Drop this into [TopBar.bookButton]; it renders inline at a fixed bar height
/// so it never scales with the scene. The whole closed-book image is shown (no
/// circle crop) with a soft ghostly blue glow behind it. Until the player taps
/// it for the first time the button plays a gentle pulse (uniform scale
/// 1.0 ↔ 1.15, ~1.2 s per cycle). The first tap stops the pulse, holds at
/// scale 1.0, and opens [BookOverlay]; a tap while an overlay is already open
/// is a no-op.
class BookButton extends StatefulWidget {
  const BookButton({super.key, this.onFirstTap, this.onOpen});

  /// Invoked on the very first tap, so the screen can hide its speech bubble
  /// and reveal the Academy page's persistent Continue button.
  final VoidCallback? onFirstTap;

  /// Invoked each time a tap is about to open the overlay, so the owning screen
  /// can keep its top bar above the just-opened dialog barrier.
  final VoidCallback? onOpen;

  @override
  State<BookButton> createState() => _BookButtonState();
}

class _BookButtonState extends State<BookButton>
    with SingleTickerProviderStateMixin {
  /// Side of the (square) button, sized to fit the thin top bar while staying
  /// close to the 44×44 tap target and fixed so it does not scale (9.3).
  static const double _size = 44.0;

  /// Pulse bounds and period (6.5): scale 1.0 ↔ 1.15 over ~1.2 s per cycle,
  /// within the required 800–1500 ms range.
  static const double _pulseMax = 1.15;
  static const Duration _pulsePeriod = Duration(milliseconds: 1200);

  late final AnimationController _pulseController;
  late final Animation<double> _pulse;

  bool _tapped = false; // first tap stops the pulse forever (6.6)

  @override
  void initState() {
    super.initState();
    _pulseController = AnimationController(
      vsync: this,
      duration: _pulsePeriod,
    );
    _pulse = Tween<double>(begin: 1.0, end: _pulseMax).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );
    _pulseController.repeat(reverse: true); // pulse until first tap
  }

  @override
  void dispose() {
    _pulseController.dispose();
    super.dispose();
  }

  Future<void> _onTap() async {
    // Stop pulsing and hold at scale 1.0 on the very first tap (6.6).
    if (!_tapped) {
      setState(() => _tapped = true);
      _pulseController.stop();
      _pulseController.value = 0.0; // scale 1.0
      widget.onFirstTap?.call();
    }
    // No-op if an overlay is already open (9.6).
    if (BookOverlay.isOpen) return;
    widget.onOpen?.call();
    await BookOverlay.open(context);
  }

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: _size,
      height: _size,
      child: Stack(
        clipBehavior: Clip.none,
        children: [
          Positioned.fill(
            child: ScaleTransition(
              scale: _pulse,
              child: _BookFace(size: _size, onTap: _onTap),
            ),
          ),
          // Floating "+10" when points are earned, near the book.
          const Positioned.fill(child: PointsFloat()),
          const Positioned.fill(child: CompletionBanner()),
        ],
      ),
    );
  }
}

/// The button face: the whole closed-book image rendered [BoxFit.contain]
/// (no circle crop) with a soft ghostly blue glow behind it. Falls back to a
/// brown "Book" placeholder when the asset cannot load (6.7).
class _BookFace extends StatelessWidget {
  const _BookFace({required this.size, required this.onTap});

  final double size;
  final VoidCallback onTap;

  static const Color _brown = Color(0xFF6B4A2B);

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(8),
        child: SizedBox(
          width: size,
          height: size,
          child: DecoratedBox(
            decoration: BoxDecoration(
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: HexColors.ghostGlow.withOpacity(0.7),
                  blurRadius: size * 0.3,
                  spreadRadius: size * 0.05,
                ),
              ],
            ),
            child: Image.asset(
              'assets/images/academy/book_closed.webp',
              fit: BoxFit.contain,
              errorBuilder: (_, __, ___) => ClipRRect(
                borderRadius: BorderRadius.circular(8),
                child: PlaceholderWidget(
                  label: 'Book',
                  color: _brown,
                  width: size,
                  height: size,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
