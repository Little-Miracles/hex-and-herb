import 'package:flutter/material.dart' hide Text;

import '../data/academy_prefs.dart';
import '../data/academy_texts.dart';
import '../theme.dart';
import 'tr_text.dart';

/// A modal overlay showing the player's book as a code-drawn Halloween
/// parchment page with two ribbon tabs (Tonight / Recipes) and a close
/// control (Requirements 7.1–7.10, 8.1, 9.6).
///
/// All player-facing body text comes from [AcademyTexts]; nothing is
/// hard-coded here. The decorative page is drawn entirely in code (simple
/// pumpkin and candle shapes) so it needs no art asset (7.2).
class BookOverlay {
  BookOverlay._();

  /// True while an overlay is on screen. The [BookButton] reads this to avoid
  /// opening a second overlay (9.6).
  static bool isOpen = false;

  /// Tracks whether the overlay has ever been closed in this session, so the
  /// first-close side effects (persist the completed flag, reveal Continue)
  /// fire exactly once (8.1).
  static bool _firstCloseHandled = false;

  /// Screen-level hook fired on the first overlay close in this session,
  /// regardless of which opener was used (the shared [BookButton] does not
  /// pass a per-call callback). The Academy screen sets this so it can reveal
  /// the Continue button when the book is closed for the first time (8.1).
  static VoidCallback? onFirstCloseGlobal;

  /// Opens the overlay as a modal layer above the current screen with a short
  /// fade (7.1). No-op when one is already open (9.6).
  ///
  /// [onFirstClose] is invoked exactly once, on the first time the overlay is
  /// closed within this session, after the completed flag has been persisted.
  static Future<void> open(
    BuildContext context, {
    VoidCallback? onFirstClose,
  }) async {
    if (isOpen) return; // 9.6 guard
    isOpen = true;

    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: false, // only the ✕ closes (7.9, 7.10)
      barrierLabel: 'Book',
      barrierColor: Colors.black54, // blocks the screen beneath (7.1)
      transitionDuration: const Duration(milliseconds: 300),
      transitionBuilder: (context, animation, secondary, child) {
        return FadeTransition(
          opacity: CurvedAnimation(parent: animation, curve: Curves.easeOut),
          child: child,
        );
      },
      pageBuilder: (context, animation, secondary) {
        return const _BookOverlayPage();
      },
    ).whenComplete(() {
      isOpen = false;
      if (!_firstCloseHandled) {
        _firstCloseHandled = true;
        // Persist the completed flag (best-effort) then notify the screen so
        // it can reveal the Continue button (8.1).
        AcademyPrefs.markCompleted();
        onFirstClose?.call();
        onFirstCloseGlobal?.call();
      }
    });
  }

  /// Resets the one-shot first-close guard. Intended for tests only.
  static void resetForTesting() {
    isOpen = false;
    _firstCloseHandled = false;
    onFirstCloseGlobal = null;
  }
}

/// The modal page content: a centered parchment card with ribbon tabs, the
/// active tab body, and a close control.
class _BookOverlayPage extends StatefulWidget {
  const _BookOverlayPage();

  @override
  State<_BookOverlayPage> createState() => _BookOverlayPageState();
}

enum _BookTab { tonight, recipes }

class _BookOverlayPageState extends State<_BookOverlayPage> {
  // Tonight is the active tab when the overlay opens (7.4).
  _BookTab _active = _BookTab.tonight;

  @override
  Widget build(BuildContext context) {
    final size = MediaQuery.of(context).size;
    // Keep the card comfortably inside the viewport on laptop and phone.
    final maxWidth = size.width.clamp(0.0, 520.0);
    final maxHeight = size.height * 0.9;

    return SafeArea(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: ConstrainedBox(
            constraints: BoxConstraints(
              maxWidth: maxWidth,
              maxHeight: maxHeight,
            ),
            child: _ParchmentCard(
              activeTab: _active,
              onSelectTab: (tab) => setState(() => _active = tab),
              onClose: () => Navigator.of(context).maybePop(),
            ),
          ),
        ),
      ),
    );
  }
}

/// The parchment card: a code-drawn Halloween background, ribbon tabs, the
/// active tab body, and a corner close control.
class _ParchmentCard extends StatelessWidget {
  const _ParchmentCard({
    required this.activeTab,
    required this.onSelectTab,
    required this.onClose,
  });

  final _BookTab activeTab;
  final ValueChanged<_BookTab> onSelectTab;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(16),
      child: ColoredBox(
        color: HexColors.parchment,
        child: Stack(
          children: [
            // Original Halloween decoration drawn entirely in code (7.2).
            Positioned.fill(
              child: CustomPaint(painter: _HalloweenPagePainter()),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _TabRibbons(active: activeTab, onSelect: onSelectTab),
                  const SizedBox(height: 16),
                  Expanded(
                    child: SingleChildScrollView(
                      child: _TabBody(active: activeTab),
                    ),
                  ),
                ],
              ),
            ),
            // Close control: ≥44×44 tap target, top-right (7.9, 7.10).
            Positioned(
              top: 4,
              right: 4,
              child: _CloseButton(onTap: onClose),
            ),
          ],
        ),
      ),
    );
  }
}

/// Two ribbon tabs. Labels "Tonight" and "Recipes" are UI labels (7.3); they
/// are rendered with the translating [Text] so they follow the language too.
class _TabRibbons extends StatelessWidget {
  const _TabRibbons({required this.active, required this.onSelect});

  final _BookTab active;
  final ValueChanged<_BookTab> onSelect;

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        _Ribbon(
          label: 'Tonight',
          selected: active == _BookTab.tonight,
          onTap: () => onSelect(_BookTab.tonight),
        ),
        const SizedBox(width: 10),
        _Ribbon(
          label: 'Recipes',
          selected: active == _BookTab.recipes,
          onTap: () => onSelect(_BookTab.recipes),
        ),
      ],
    );
  }
}

class _Ribbon extends StatelessWidget {
  const _Ribbon({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? HexColors.orange : HexColors.parchmentDark,
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: onTap,
        child: Container(
          constraints: const BoxConstraints(minHeight: 44, minWidth: 88),
          alignment: Alignment.center,
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
          child: Text(
            label,
            style: TextStyle(
              color: selected ? HexColors.parchmentDark : HexColors.parchment,
              fontWeight: FontWeight.w700,
              fontSize: 16,
            ),
          ),
        ),
      ),
    );
  }
}

/// The body of the active tab.
///
/// Tonight shows the first-page text, or the data-driven "page unavailable"
/// message when it failed to load (7.4–7.6, 7.8). Recipes is intentionally
/// empty and raises no error (7.7).
class _TabBody extends StatelessWidget {
  const _TabBody({required this.active});

  final _BookTab active;

  @override
  Widget build(BuildContext context) {
    if (active == _BookTab.recipes) {
      // Empty tab, no error (7.7).
      return const SizedBox(width: double.infinity);
    }

    final texts = AcademyTexts.instance;
    // On load failure stay open and show the data-driven message (7.6, 7.8).
    final body =
        texts.bookFirstPageLoaded ? texts.bookFirstPage : texts.pageUnavailable;

    return SizedBox(
      width: double.infinity,
      child: Text(
        body,
        style: const TextStyle(
          color: HexColors.parchmentDark,
          fontSize: 18,
          height: 1.4,
        ),
      ),
    );
  }
}

/// A round close control with at least a 44×44 tap target (7.9).
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HexColors.parchmentDark,
      shape: const CircleBorder(),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.close, color: HexColors.parchment, size: 22),
        ),
      ),
    );
  }
}

/// Draws original, lightweight Halloween shapes behind the page: a couple of
/// pumpkin ovals and candles with flame triangles. Simple fills only — no
/// shaders or particles — so it stays cheap on an old laptop (7.2).
class _HalloweenPagePainter extends CustomPainter {
  @override
  void paint(Canvas canvas, Size size) {
    // Faint border frame on the parchment.
    final frame = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..color = HexColors.parchmentDark.withOpacity(0.25);
    final frameRect = RRect.fromRectAndRadius(
      Rect.fromLTWH(10, 10, size.width - 20, size.height - 20),
      const Radius.circular(10),
    );
    canvas.drawRRect(frameRect, frame);

    // A pumpkin in the bottom-left corner.
    _drawPumpkin(
      canvas,
      center: Offset(size.width * 0.16, size.height * 0.86),
      radius: size.shortestSide * 0.07,
    );

    // A candle in the bottom-right corner.
    _drawCandle(
      canvas,
      base: Offset(size.width * 0.84, size.height * 0.9),
      width: size.shortestSide * 0.07,
      height: size.shortestSide * 0.16,
    );
  }

  void _drawPumpkin(Canvas canvas, {required Offset center, required double radius}) {
    final body = Paint()..color = HexColors.orange.withOpacity(0.35);
    // Three overlapping ovals make a simple ribbed pumpkin.
    for (final dx in <double>[-radius * 0.5, 0, radius * 0.5]) {
      final rect = Rect.fromCenter(
        center: center.translate(dx, 0),
        width: radius * (dx == 0 ? 1.4 : 1.1),
        height: radius * 1.8,
      );
      canvas.drawOval(rect, body);
    }
    // A short stem.
    final stem = Paint()..color = HexColors.green.withOpacity(0.4);
    canvas.drawRect(
      Rect.fromCenter(
        center: center.translate(0, -radius * 1.0),
        width: radius * 0.3,
        height: radius * 0.5,
      ),
      stem,
    );
  }

  void _drawCandle(
    Canvas canvas, {
    required Offset base,
    required double width,
    required double height,
  }) {
    // Candle body.
    final wax = Paint()..color = HexColors.parchmentDark.withOpacity(0.25);
    final body = Rect.fromLTWH(base.dx - width / 2, base.dy - height, width, height);
    canvas.drawRect(body, wax);

    // Flame: a small triangle above the wick.
    final flame = Paint()..color = HexColors.goldenGlow.withOpacity(0.6);
    final flameTop = Offset(base.dx, base.dy - height - height * 0.5);
    final flamePath = Path()
      ..moveTo(flameTop.dx, flameTop.dy)
      ..lineTo(base.dx - width * 0.25, base.dy - height)
      ..lineTo(base.dx + width * 0.25, base.dy - height)
      ..close();
    canvas.drawPath(flamePath, flame);
  }

  @override
  bool shouldRepaint(covariant _HalloweenPagePainter oldDelegate) => false;
}
