
import 'package:flutter/material.dart' hide Text;

import '../data/academy_prefs.dart';
import '../data/academy_texts.dart';
import '../data/recipe_data.dart';
import '../data/story_data.dart';
import '../game/artifacts_state.dart';
import '../game/recipe_store.dart';
import '../game/storeroom_state.dart';
import '../game/journal_state.dart';
import '../theme.dart';
import 'book_open_sparkles.dart';
import 'book_painter.dart';
import 'artifacts_page.dart';
import 'finale/recipes_tab.dart';
import 'journal_page.dart';
import 'top_bar.dart';
import 'tr_text.dart';

/// A modal overlay showing the player's book as a code-drawn open-book spread
/// with three ribbon tabs (Tonight / Artifacts / Recipes), a close control, and a Continue
/// button below the book (Requirements 4, 5, 7–12).
///
/// All player-facing body text comes from [AcademyTexts]; nothing is
/// hard-coded here. The open book is drawn entirely in code (no art asset),
/// while the page text lives on a real widget over the right page so recipes
/// or pictures can be placed there later.
class BookOverlay {
  BookOverlay._();

  /// True while an overlay is on screen. The [BookButton] reads this to avoid
  /// opening a second overlay (9.6).
  static bool isOpen = false;

  /// Mirrors [isOpen] so other screens (ambient life) can listen.
  static final ValueNotifier<bool> isOpenNotifier = ValueNotifier<bool>(false);

  /// Opens the overlay as a modal layer above the current screen with a short
  /// fade (7.1). No-op when one is already open (9.6). Closing the overlay
  /// (via ✕) always persists the completed flag (best-effort). The Continue
  /// button lives on the Academy page, not here (Bugfix Fix 3/4).
  static Future<void> open(BuildContext context) async {
    if (isOpen) return; // 9.6 guard
    isOpen = true;
    isOpenNotifier.value = true;

    // The satchel items and the spell text come from data files.
    await Future.wait([
      RecipeStore.instance.load(),
      RecipeData.instance.load(),
      ArtifactsState.instance.load(),
      StoreroomState.instance.load(),
      StoryData.instance.load(),
      JournalState.instance.load(),
    ]);
    if (!context.mounted) {
      isOpen = false;
      isOpenNotifier.value = false;
      return;
    }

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
      pageBuilder: (dialogContext, animation, secondary) {
        return const _BookOverlayPage();
      },
    ).whenComplete(() {
      isOpen = false;
      isOpenNotifier.value = false;
      // Persist the completed flag once the Academy's things are gathered
      // (best-effort, idempotent). Closing the book earlier does not finish
      // the Academy.
      if (StoreroomState.instance.canContinue) AcademyPrefs.markCompleted();
    });
  }

  /// Closes the book if it is open, popping its dialog route. Used by the
  /// Academy page's Continue button (Bugfix 2.8) so the book never owns
  /// navigation itself (Fix 4).
  static void close(BuildContext context) {
    if (!isOpen) return;
    Navigator.of(context, rootNavigator: true).maybePop();
  }

  /// Resets the open guard. Intended for tests only.
  static void resetForTesting() {
    isOpen = false;
    isOpenNotifier.value = false;
  }
}

/// The modal page: the open book (drawn in code) with ribbon tabs and page
/// text, plus a Continue button below it, and the shared corner controls
/// layered on top so the globe + sound toggle stay visible and tappable while
/// the book is open.
class _BookOverlayPage extends StatefulWidget {
  const _BookOverlayPage();

  @override
  State<_BookOverlayPage> createState() => _BookOverlayPageState();
}

enum _BookTab { tonight, artifacts, recipes }

class _BookOverlayPageState extends State<_BookOverlayPage> {
  // Tonight is the active tab when the overlay opens (7.4).
  _BookTab _active = _BookTab.tonight;

  // The one-shot magic burst shown from the book centre on open (Bugfix 2.4).
  bool _showSparkles = true;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    // Slightly smaller than the window, with sensible upper caps (req 1).
    final maxWidth = (size.width * 0.96).clamp(0.0, 900.0);

    // The open book starts just below the shared top bar (its safe-area inset
    // plus the bar height) and uses the rest of the height down to a small
    // bottom margin (layout addendum req 4). The top bar itself stays visible
    // and tappable above the dim barrier — on the Academy screen it lives in
    // the root overlay, so it is not drawn here.
    final double topReserve = mq.padding.top + TopBar.barHeight;
    const double bottomMargin = 16.0;

    // A Material ancestor so Text has no default-decoration underline (9).
    return Material(
      type: MaterialType.transparency,
      child: Padding(
        padding: EdgeInsets.only(top: topReserve, bottom: bottomMargin),
        child: Center(
          child: ConstrainedBox(
            constraints: BoxConstraints(maxWidth: maxWidth),
            child: Stack(
              fit: StackFit.expand,
              children: [
                _OpenBook(
                  activeTab: _active,
                  onSelectTab: (tab) => setState(() => _active = tab),
                  onClose: () => Navigator.of(context).maybePop(),
                ),
                // One-shot magic burst from the book centre (Fix 2).
                if (_showSparkles)
                  Positioned.fill(
                    child: BookOpenSparkles(
                      onCompleted: () {
                        if (mounted) {
                          setState(() => _showSparkles = false);
                        }
                      },
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// The open book: a [CustomPaint] of the two-page spread as the base, with the
/// page text on a real widget over the right page, ribbon tabs hanging from
/// the top of the right page, and a close control in the corner.
///
/// The book is pushed off the LEFT edge of the screen: the spine sits near a
/// third of the width and the left page runs past x=0, so the screen edge
/// itself cuts the left page. There is no frame or box around the book — it
/// lies directly on the dimmed barrier.
class _OpenBook extends StatelessWidget {
  const _OpenBook({
    required this.activeTab,
    required this.onSelectTab,
    required this.onClose,
  });

  final _BookTab activeTab;
  final ValueChanged<_BookTab> onSelectTab;
  final VoidCallback onClose;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final w = constraints.maxWidth;
        final h = constraints.maxHeight;

        // Geometry of the open spread (see OpenBookPainter for the matching
        // drawing). The spine sits ~37% from the left; the right page runs to
        // a small right margin where the cover edge also sits.
        final BookGeometry g = BookGeometry.of(w, h);

        // The right-page text sits inside a margin so it never touches the
        // gutter or the outer edge.
        final Rect rightPage = Rect.fromLTRB(
          g.spineX + w * 0.04,
          g.pageTop + h * 0.10,
          g.outerRight - w * 0.04,
          g.pageBottom - h * 0.06,
        );

        // Ribbon tabs hang from the top edge of the right page. They size
        // themselves to their (possibly translated) labels rather than a fixed
        // width, so a long label is never clipped (Bugfix 2.11).
        const double ribbonH = 54;
        final double ribbonTop = (g.pageTop - ribbonH * 0.35).clamp(0.0, h);
        final double firstRibbonLeft = g.spineX + w * 0.05;
        // Cap the ribbons to the page width so a very long label shrinks its
        // font (via FittedBox) instead of overrunning the page.
        final double ribbonMaxWidth =
            ((g.outerRight - firstRibbonLeft) * 0.9).clamp(44.0, w);

        return Stack(
          children: [
            // ── Book art (base layer) ─────────────────────────────────────
            Positioned.fill(
              child: CustomPaint(
                painter: OpenBookPainter(geometry: g),
              ),
            ),

            // ── Right-page text (a real widget, translating Text) ─────────
            Positioned.fromRect(
              rect: rightPage,
              child: _RightPage(
                activeTab: activeTab,
                onNext: () => onSelectTab(_BookTab.artifacts),
              ),
            ),

            // ── Ribbon tabs hanging from the top of the right page ────────
            // Laid out in a Row so each tab grows to fit its label; a very long
            // label shrinks its font inside the tab (Bugfix 2.11).
            Positioned(
              top: ribbonTop,
              left: firstRibbonLeft,
              height: ribbonH,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _RibbonTab(
                    label: 'Tonight',
                    color: HexColors.deepPurple,
                    selected: activeTab == _BookTab.tonight,
                    maxWidth: ribbonMaxWidth,
                    onTap: () => onSelectTab(_BookTab.tonight),
                  ),
                  const SizedBox(width: 12),
                  _RibbonTab(
                    label: 'Artifacts',
                    color: const Color(0xFF5A3C20),
                    selected: activeTab == _BookTab.artifacts,
                    maxWidth: ribbonMaxWidth,
                    onTap: () => onSelectTab(_BookTab.artifacts),
                  ),
                  const SizedBox(width: 12),
                  _RibbonTab(
                    label: 'Recipes',
                    color: HexColors.nearBlack,
                    selected: activeTab == _BookTab.recipes,
                    maxWidth: ribbonMaxWidth,
                    onTap: () => onSelectTab(_BookTab.recipes),
                  ),
                ],
              ),
            ),

            // ── Close control: ≥44×44, top-right corner (7.9, 7.10) ───────
            Positioned(
              top: 6,
              right: 6,
              child: _CloseButton(onTap: onClose),
            ),
          ],
        );
      },
    );
  }
}

/// The scrollable page content over the right page. Kept a real widget so
/// text, recipes or pictures can be placed here later (req 7).
class _RightPage extends StatelessWidget {
  const _RightPage({required this.activeTab, required this.onNext});

  final _BookTab activeTab;

  /// Turns to the Artifacts page (the arrow on the first page while the Academy
  /// asks the player to gather things).
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    if (activeTab == _BookTab.recipes) {
      final recipe = RecipeData.instance.recipe('vodyanoy_elixir');
      // No recipe data: an empty tab, no error (7.7).
      if (recipe == null) return const SizedBox.expand();
      return RecipesTab(recipe: recipe, store: RecipeStore.instance);
    }
    if (activeTab == _BookTab.artifacts) {
      return const ArtifactsPage();
    }

    final texts = AcademyTexts.instance;
    // On load failure stay open and show the data-driven message (7.6, 7.8).
    final body =
        texts.bookFirstPageLoaded ? texts.bookFirstPage : texts.pageUnavailable;
    final satchel = ArtifactsState.instance;
    final showNext = satchel.gatherMode && !StoreroomState.instance.canContinue;

    return Stack(
      children: [
        JournalPage(greeting: body),
        if (showNext)
          Positioned(
            right: 0,
            bottom: 0,
            child: SizedBox(
              width: 48,
              height: 48,
              child: IconButton(
                icon: const Icon(Icons.play_arrow_rounded,
                    color: HexColors.ink, size: 32),
                onPressed: onNext,
              ),
            ),
          ),
      ],
    );
  }
}

/// A ribbon bookmark tab hanging from the top of the page: a rectangle with a
/// notched (triangular) bottom. The active ribbon has a ghostly blue glow.
class _RibbonTab extends StatelessWidget {
  const _RibbonTab({
    required this.label,
    required this.color,
    required this.selected,
    required this.maxWidth,
    required this.onTap,
  });

  final String label;
  final Color color;
  final bool selected;

  /// Upper bound on the tab width; the tab grows with its label up to here,
  /// then the label's font shrinks (via [FittedBox]) rather than clipping
  /// (Bugfix 2.11).
  final double maxWidth;

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      behavior: HitTestBehavior.opaque,
      child: ConstrainedBox(
        // Grows to fit the label (no fixed width) but never past [maxWidth].
        constraints: BoxConstraints(minWidth: 44, minHeight: 44, maxWidth: maxWidth),
        child: DecoratedBox(
          // Ghostly glow sits behind the clipped ribbon when active (req 10).
          decoration: BoxDecoration(
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: HexColors.ghostGlow.withOpacity(0.8),
                      blurRadius: 12,
                      spreadRadius: 1,
                    ),
                  ]
                : const <BoxShadow>[],
          ),
          child: ClipPath(
            clipper: _RibbonClipper(),
            child: ColoredBox(
              color: color,
              child: Padding(
                padding: const EdgeInsets.fromLTRB(12, 8, 12, 16),
                // Single line, grows to fit; a very long label scales its font
                // down instead of being cut with an ellipsis (Bugfix 2.11).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: HexColors.inkText(
                      fontSize: 15,
                      fontWeight: FontWeight.w700,
                      color: HexColors.silver,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// Clips a ribbon shape: a rectangle with a triangular notch cut into the
/// bottom edge.
class _RibbonClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final double notch = size.height * 0.22;
    return Path()
      ..moveTo(0, 0)
      ..lineTo(size.width, 0)
      ..lineTo(size.width, size.height)
      ..lineTo(size.width / 2, size.height - notch)
      ..lineTo(0, size.height)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

/// A round close control with at least a 44×44 tap target: a dark circle with
/// a thin silver border and a silver ✕ (7.9, req 11).
class _CloseButton extends StatelessWidget {
  const _CloseButton({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: HexColors.nearBlack,
      shape: const CircleBorder(
        side: BorderSide(color: HexColors.silver, width: 1.5),
      ),
      child: InkWell(
        customBorder: const CircleBorder(),
        onTap: onTap,
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.close, color: HexColors.silver, size: 22),
        ),
      ),
    );
  }
}
