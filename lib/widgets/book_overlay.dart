import 'dart:math' as math;

import 'dart:async';

import 'package:flutter/material.dart' hide Text;

import '../game/pause_controller.dart';
import '../data/academy_prefs.dart';
import '../data/finale_config.dart';
import '../data/academy_texts.dart';
import '../data/recipe_data.dart';
import '../data/story_data.dart';
import '../data/yaga_kitchen_config.dart';
import '../game/artifacts_state.dart';
import '../game/recipe_store.dart';
import '../game/storeroom_state.dart';
import '../game/journal_state.dart';
import '../theme.dart';
import 'book_open_sparkles.dart';
import 'book_painter.dart';
import 'artifacts_page.dart';
import 'finale/print_page.dart';
import 'finale/print_service.dart';
import 'finale/recipes_tab.dart';
import 'journal_page.dart';
import 'panel_scale.dart';
import 'play/herbarium_page.dart';
import 'top_bar.dart';
import 'tr_text.dart';

/// Width of the open book on a 390 px phone (96 % of the screen).
const double _kBookReference = 374;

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

  /// "Print / Save as PDF" in the finished book. Off since 1 Dec (the
  /// author): the text-only page is not needed — the recipe card and the
  /// cards are saved and printed on the treasures plate at the end. Closing
  /// the browser's print dialog from here also left a grey game screen.
  /// The code is kept; tests switch it on.
  static bool printInBook = false;

  /// Opens the overlay as a modal layer above the current screen with a short
  /// fade (7.1). No-op when one is already open (9.6). Closing the overlay
  /// (via ✕) always persists the completed flag (best-effort). The Continue
  /// button lives on the Academy page, not here (Bugfix Fix 3/4).
  ///
  /// [initialTab] picks the tab shown first (Tonight by default). With
  /// [finale] the finished book is shown: the Print / Save as PDF button
  /// appears (once the guest's task is done). [onClosed] runs after the book
  /// has closed. With [findThem] the Herbarium page shows its "Find them"
  /// button, which closes the book (the hut uses it to start the herb hunt).
  static Future<void> open(
    BuildContext context, {
    BookTab initialTab = BookTab.tonight,
    bool finale = false,
    bool findThem = false,
    bool tour = false,
    VoidCallback? onClosed,
  }) async {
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
    // The print button's words come from data; without them there is no button.
    BrewConfig? brew;
    if (finale) {
      try {
        brew = await BrewConfig.load('vodyanoy');
      } catch (_) {/* no print button */}
    }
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
        return _BookOverlayPage(
          initialTab: initialTab,
          findThem: findThem,
          tour: tour,
          printLabel: printInBook ? brew?.text('print_button') : null,
          printUnavailable: brew?.text('print_unavailable'),
        );
      },
    ).whenComplete(() {
      isOpen = false;
      isOpenNotifier.value = false;
      // Persist the completed flag once the Academy's things are gathered
      // (best-effort, idempotent). Closing the book earlier does not finish
      // the Academy.
      if (StoreroomState.instance.canContinue) AcademyPrefs.markCompleted();
      onClosed?.call();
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
  const _BookOverlayPage({
    this.initialTab = BookTab.tonight,
    this.findThem = false,
    this.tour = false,
    this.printLabel,
    this.printUnavailable,
  });

  /// The finale (25 Nov): the book leafs through by itself — three pages,
  /// each scrolled down and back up — and closes.
  final bool tour;

  final BookTab initialTab;

  /// The Herbarium page shows its "Find them" button.
  final bool findThem;

  /// The Print / Save as PDF label and the "not available" message; null when
  /// this is not the finished book.
  final String? printLabel;
  final String? printUnavailable;

  @override
  State<_BookOverlayPage> createState() => _BookOverlayPageState();
}

enum BookTab { tonight, artifacts, recipes, herbarium }

/// Keys of the print button and its message (for tests).
const Key kBookPrintButtonKey = Key('book_print_button');
const Key kBookPrintMessageKey = Key('book_print_message');

class _BookOverlayPageState extends State<_BookOverlayPage> {
  // Tonight is the active tab unless the caller asks for another (7.4).
  late BookTab _active = widget.initialTab;
  bool _printMessage = false;
  Timer? _messageTimer;
  // The Herbarium ribbon's words come from the hut's data file; the ribbon
  // appears once they are read (null = not yet).
  String? _herbariumLabel =
      YagaKitchenConfig.lastGood?.text('herbarium_tab_label');

  @override
  void initState() {
    super.initState();
    if (widget.tour) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _runTour());
    }
    if (_herbariumLabel == null) {
      YagaKitchenConfig.load().then((c) {
        if (mounted) {
          setState(() => _herbariumLabel = c.text('herbarium_tab_label'));
        }
      }, onError: (Object _) {
        if (mounted) setState(() => _herbariumLabel = kMissingText);
      });
    }
  }

  @override
  void dispose() {
    _messageTimer?.cancel();
    _touring = false;
    super.dispose();
  }

  // ── The finale tour ───────────────────────────────────────────────────────

  bool _touring = false;
  static const List<BookTab> _tourTabs = [
    BookTab.tonight,
    BookTab.recipes,
    BookTab.herbarium,
  ];

  /// The first scrollable under this page (the open tab's page).
  ScrollableState? _scrollable() {
    ScrollableState? found;
    void visit(Element e) {
      if (found != null) return;
      if (e is StatefulElement && e.state is ScrollableState) {
        found = e.state as ScrollableState;
        return;
      }
      e.visitChildElements(visit);
    }

    if (mounted) (context as Element).visitChildElements(visit);
    return found;
  }

  Future<void> _sleep(int ms) =>
      Future<void>.delayed(Duration(milliseconds: ms));

  Future<void> _runTour() async {
    _touring = true;
    await _sleep(900);
    for (final tab in _tourTabs) {
      if (!_touring || !mounted) return;
      setState(() => _active = tab);
      await _sleep(600);
      if (!_touring || !mounted) return;
      final pos = _scrollable()?.position;
      if (pos != null && pos.hasContentDimensions && pos.maxScrollExtent > 0) {
        await pos.animateTo(pos.maxScrollExtent,
            duration: const Duration(milliseconds: 1400),
            curve: Curves.easeInOut);
        if (!_touring || !mounted) return;
        await _sleep(300);
        await pos.animateTo(0,
            duration: const Duration(milliseconds: 900),
            curve: Curves.easeInOut);
      } else {
        await _sleep(1500);
      }
      if (!_touring || !mounted) return;
      await _sleep(300);
    }
    if (_touring && mounted) Navigator.of(context).maybePop();
  }

  /// The print button shows once the guest's task is done.
  bool get _printVisible =>
      widget.printLabel != null &&
      (JournalState.instance.entry('guest_vodyanoy')?.done ?? false) &&
      _active != BookTab.artifacts &&
      _active != BookTab.herbarium;

  Future<void> _print() async {
    var ok = false;
    try {
      final recipe = RecipeData.instance.recipe('vodyanoy_elixir');
      final journal = JournalState.instance;
      if (recipe != null) {
        ok = await PrintService.print(buildPrintHtml(
          cardParagraphs: splitCardParagraphs(recipe.card),
          entries: [
            for (final e in journal.entries)
              PrintEntry(
                text: e.text,
                points: e.points,
                done: e.done,
                penalty: e.penalty,
              ),
          ],
          scoreLabel: journal.scoreLabel,
          score: journal.score,
        ));
      }
    } catch (_) {
      ok = false;
    }
    if (ok || !mounted) return;
    // The book stays open on the same tab; only a message appears.
    setState(() => _printMessage = true);
    _messageTimer?.cancel();
    _messageTimer = PausableTimer(const Duration(seconds: 5), () {
      if (mounted) setState(() => _printMessage = false);
    });
  }

  // The one-shot magic burst shown from the book centre on open (Bugfix 2.4).
  bool _showSparkles = true;

  @override
  Widget build(BuildContext context) {
    final mq = MediaQuery.of(context);
    final size = mq.size;
    // Slightly smaller than the window, with sensible upper caps (req 1).
    final maxWidth = (size.width * 0.96).clamp(0.0, 900.0);
    final s = PanelScale(maxWidth, reference: _kBookReference);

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
                  herbariumLabel: _herbariumLabel,
                  findThem: widget.findThem,
                  printLabel: _printVisible ? widget.printLabel : null,
                  onPrint: _print,
                ),
                if (_printMessage && widget.printUnavailable != null)
                  Positioned(
                    left: s.px(12),
                    right: s.px(12),
                    bottom: s.px(12),
                    child: Container(
                      key: kBookPrintMessageKey,
                      padding: EdgeInsets.all(s.px(12)),
                      decoration: BoxDecoration(
                        color: HexColors.nearBlack.withOpacity(0.92),
                        borderRadius: BorderRadius.circular(s.px(10)),
                        border: Border.all(color: HexColors.silver),
                      ),
                      child: Text(
                        widget.printUnavailable!,
                        textAlign: TextAlign.center,
                        style: HexColors.inkText(
                          fontSize: s.px(16),
                          color: HexColors.silver,
                        ),
                      ),
                    ),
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
    this.herbariumLabel,
    this.findThem = false,
    this.printLabel,
    this.onPrint,
  });

  final BookTab activeTab;
  final ValueChanged<BookTab> onSelectTab;
  final VoidCallback onClose;

  /// The Herbarium ribbon's label; null hides the ribbon (still loading).
  final String? herbariumLabel;

  /// The Herbarium page shows its "Find them" button.
  final bool findThem;

  /// The print button's label, or null when the button is hidden.
  final String? printLabel;
  final VoidCallback? onPrint;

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
        final s = PanelScale(w, reference: _kBookReference);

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
        final double ribbonH = s.px(54);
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
                onNext: () => onSelectTab(BookTab.artifacts),
                findThem: findThem,
                onFind: onClose,
              ),
            ),

            // ── Herbarium: the heading and the button on the left page ────
            if (activeTab == BookTab.herbarium &&
                (findThem || bookRecipeKnown()))
              Positioned.fromRect(
                rect: Rect.fromLTRB(
                  math.max(g.leftPageX, 0) + w * 0.05,
                  rightPage.top,
                  g.spineX - w * 0.05,
                  rightPage.bottom,
                ),
                child: HerbariumPage(
                  part: HerbariumPart.caption,
                  onFind: findThem ? onClose : null,
                ),
              ),

            // ── Ribbon tabs hanging from the top of the right page ────────
            // Laid out in a Row so each tab grows to fit its label; a very long
            // label shrinks its font inside the tab (Bugfix 2.11).
            Positioned(
              top: ribbonTop,
              left: firstRibbonLeft,
              height: ribbonH,
              // Four ribbons must not run past the page on a narrow screen:
              // they shrink together instead (unchanged when they fit).
              // They also stop before the close button in the corner (it
              // covered the last ribbon; 19 Nov).
              width: (math.min(g.outerRight, w - 6 - 44 - 8) - firstRibbonLeft)
                  .clamp(44.0, w),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    _RibbonTab(
                      s: s,
                      label: 'Tonight',
                      color: HexColors.deepPurple,
                      selected: activeTab == BookTab.tonight,
                      maxWidth: ribbonMaxWidth,
                      onTap: () => onSelectTab(BookTab.tonight),
                    ),
                    SizedBox(width: s.px(12)),
                    _RibbonTab(
                      s: s,
                      label: 'Artifacts',
                      color: const Color(0xFF5A3C20),
                      selected: activeTab == BookTab.artifacts,
                      maxWidth: ribbonMaxWidth,
                      onTap: () => onSelectTab(BookTab.artifacts),
                    ),
                    SizedBox(width: s.px(12)),
                    _RibbonTab(
                      s: s,
                      label: 'Recipes',
                      color: HexColors.nearBlack,
                      selected: activeTab == BookTab.recipes,
                      maxWidth: ribbonMaxWidth,
                      onTap: () => onSelectTab(BookTab.recipes),
                    ),
                    if (herbariumLabel != null) ...[
                      SizedBox(width: s.px(12)),
                      _RibbonTab(
                        s: s,
                        label: herbariumLabel!,
                        color: const Color(0xFF2F4A2A),
                        selected: activeTab == BookTab.herbarium,
                        maxWidth: ribbonMaxWidth,
                        onTap: () => onSelectTab(BookTab.herbarium),
                      ),
                    ],
                  ],
                ),
              ),
            ),

            // ── Close control: ≥44×44, top-right corner (7.9, 7.10) ───────
            Positioned(
              top: 6,
              right: 6,
              child: _CloseButton(onTap: onClose),
            ),
            // ── Print / Save as PDF, left of the close control ────────────
            if (printLabel != null)
              Positioned(
                top: 6,
                right: 6 + 44 + 8,
                child: _PrintButton(s: s, label: printLabel!, onTap: onPrint),
              ),
          ],
        );
      },
    );
  }
}

/// True once the player has met the Water Spirit and taken his task: from
/// then on the book shows the recipe and the herbs it needs.
bool bookRecipeKnown() => JournalState.instance.has('guest_vodyanoy');

/// The scrollable page content over the right page. Kept a real widget so
/// text, recipes or pictures can be placed here later (req 7).
class _RightPage extends StatelessWidget {
  const _RightPage({
    required this.activeTab,
    required this.onNext,
    required this.findThem,
    required this.onFind,
  });

  final BookTab activeTab;

  /// Shows the Herbarium page's "Find them" button; [onFind] closes the book.
  final bool findThem;
  final VoidCallback onFind;

  /// Turns to the Artifacts page (the arrow on the first page while the Academy
  /// asks the player to gather things).
  final VoidCallback onNext;

  @override
  Widget build(BuildContext context) {
    // Before the Water Spirit's task the recipe and its herbs are unknown:
    // the pages only promise what will grow there. Baba Yaga showing the
    // herbs ("Find them") opens the Herbarium anyway.
    if ((activeTab == BookTab.recipes || activeTab == BookTab.herbarium) &&
        !findThem &&
        !bookRecipeKnown()) {
      // Only the promise: not the journal (its entries and the total belong
      // to the Tonight page).
      return PanelScaleBuilder(
        reference: kBookPageReference,
        builder: (context, s) => SingleChildScrollView(
          child: Text(
            AcademyTexts.instance.lockedPage(
                activeTab == BookTab.recipes ? 'recipes' : 'herbarium'),
            key: const ValueKey('book_locked_page'),
            style: HexColors.inkText(
                fontSize: s.px(18), fontWeight: FontWeight.w600, height: 1.4),
          ),
        ),
      );
    }
    if (activeTab == BookTab.recipes) {
      final recipe = RecipeData.instance.recipe('vodyanoy_elixir');
      // No recipe data: an empty tab, no error (7.7).
      if (recipe == null) return const SizedBox.expand();
      return RecipesTab(recipe: recipe, store: RecipeStore.instance);
    }
    if (activeTab == BookTab.artifacts) {
      return const ArtifactsPage();
    }
    if (activeTab == BookTab.herbarium) {
      return const HerbariumPage(part: HerbariumPart.herbs);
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
    required this.s,
    required this.label,
    required this.color,
    required this.selected,
    required this.maxWidth,
    required this.onTap,
  });

  final PanelScale s;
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
        constraints:
            BoxConstraints(minWidth: 44, minHeight: 44, maxWidth: maxWidth),
        child: DecoratedBox(
          // Ghostly glow sits behind the clipped ribbon when active (req 10).
          decoration: BoxDecoration(
            boxShadow: selected
                ? <BoxShadow>[
                    BoxShadow(
                      color: HexColors.ghostGlow.withOpacity(0.8),
                      blurRadius: s.px(12),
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
                padding:
                    EdgeInsets.fromLTRB(s.px(12), s.px(8), s.px(12), s.px(16)),
                // Single line, grows to fit; a very long label scales its font
                // down instead of being cut with an ellipsis (Bugfix 2.11).
                child: FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    label,
                    textAlign: TextAlign.center,
                    maxLines: 1,
                    style: HexColors.inkText(
                      fontSize: s.px(15),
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

/// The Print / Save as PDF button: a dark pill, at least 44×44.
class _PrintButton extends StatelessWidget {
  const _PrintButton(
      {required this.s, required this.label, required this.onTap});

  final PanelScale s;
  final String label;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    return Material(
      key: kBookPrintButtonKey,
      color: HexColors.nearBlack,
      shape: const StadiumBorder(
        side: BorderSide(color: HexColors.silver, width: 1.5),
      ),
      child: InkWell(
        customBorder: const StadiumBorder(),
        onTap: onTap,
        child: ConstrainedBox(
          constraints: const BoxConstraints(minWidth: 44, minHeight: 44),
          child: Padding(
            padding: EdgeInsets.symmetric(horizontal: s.px(14)),
            child: Center(
              widthFactor: 1,
              child: Text(
                label,
                maxLines: 1,
                style: HexColors.inkText(
                  fontSize: s.px(15),
                  fontWeight: FontWeight.w700,
                  color: HexColors.silver,
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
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
