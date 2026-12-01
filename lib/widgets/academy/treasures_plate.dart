import 'package:flutter/material.dart' hide Text;

import '../../data/academy_return_config.dart';
import '../../game/academy_cards.dart';
import '../../theme.dart';
import '../tr_text.dart';
import 'card_table.dart' show kCardAspect;
import 'print_save_row.dart';
import 'recipe_card_view.dart' show GoldFrame;

/// The end of the Academy visit: a parchment plate (the gold double frame of
/// the recipe card) that holds what the player earned and asks whether to
/// walk the road again or to finish.
///
/// The plate is laid out at a fixed design width (one column, or two columns
/// on a wide, low screen) and scaled as a whole to the box it is given, so
/// every size is a fraction of that box and nothing is ever cut.
class TreasuresPlate extends StatelessWidget {
  const TreasuresPlate({
    super.key,
    required this.config,
    required this.recipeImage,
    required this.cards,
    this.spent = 0,
    this.left = 0,
    this.showStars = true,
    this.onBackToTitle,
    required this.onSaveAll,
    required this.onPrintAll,
    required this.onPlayAgain,
    required this.onFinish,
    required this.onClose,
  });

  final AcademyReturnConfig config;

  /// The elixir picture of the recipe, or null when the card is missing.
  final String? recipeImage;

  /// The cards the player took.
  final List<AcademyCardDef> cards;

  /// Stars spent on the cards, and the stars left (kept for next time).
  final int spent, left;

  /// False in a replay: its stars are not carried anywhere, so the plate
  /// does not talk about them.
  final bool showStars;

  /// "My treasures" (1 Dec): when set, the plate shows only this button
  /// ("Back to title") instead of the question and "Finish".
  final VoidCallback? onBackToTitle;

  static const Key starsLeftKey = ValueKey('treasures_stars_left');

  final VoidCallback onSaveAll;
  final VoidCallback onPrintAll;
  final VoidCallback onPlayAgain;
  final VoidCallback onFinish;
  final VoidCallback onClose;

  static const Key plateKey = ValueKey('academy_treasures');
  static const Key dimKey = ValueKey('academy_treasures_dim');
  static const Key saveAllKey = ValueKey('academy_treasures_save_all');
  static const Key printAllKey = ValueKey('academy_treasures_print_all');
  static const Key playAgainKey = ValueKey('academy_treasures_play_again');
  static const Key finishKey = ValueKey('academy_treasures_finish');
  static const Key backKey = ValueKey('academy_treasures_back');
  static const Key closeKey = ValueKey('academy_treasures_close');
  static const Key recipeThumbKey = ValueKey('academy_treasures_recipe');
  static Key cardThumbKey(String id) => ValueKey('academy_treasures_card_$id');

  /// Design widths: one column for a phone in portrait, two for a wide, low
  /// screen.
  static const double _narrowDesign = 380;
  static const double _wideDesign = 820;

  /// True when the box is wide and low enough for two columns.
  static bool isWide(Size box) => box.width / box.height >= 1.45;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final box = Size(c.maxWidth, c.maxHeight);
      final wide = isWide(box);
      final design = wide ? _wideDesign : _narrowDesign;
      return Center(
        child: FittedBox(
          fit: BoxFit.contain,
          child: SizedBox(
            key: plateKey,
            width: design,
            child: _plate(wide),
          ),
        ),
      );
    });
  }

  Widget _plate(bool wide) {
    final left = <Widget>[
      _title(),
      const SizedBox(height: 8),
      _body(),
      // In the two-column layout the stars line goes to the shorter right
      // column, so the whole plate is not scaled down below 44 px buttons.
      if (!wide && showStars) ...[const SizedBox(height: 8), _starsLine()],
      const SizedBox(height: 14),
      _thumbs(),
    ];
    final right = <Widget>[
      _pair(
        GoldButton(
            key: saveAllKey,
            label: config.text('save_all'),
            icon: Icons.download_rounded,
            fontSize: 18,
            onPressed: onSaveAll),
        GoldButton(
            key: printAllKey,
            label: config.text('print_all'),
            icon: Icons.print_rounded,
            fontSize: 18,
            onPressed: onPrintAll),
      ),
      const SizedBox(height: 18),
      if (onBackToTitle != null)
        _centred(GoldButton(
            key: backKey,
            label: config.text('back_to_title'),
            fontSize: 18,
            onPressed: onBackToTitle!))
      else ...[
        Text(config.text(config.playAgain ? 'again_question' : 'end_question'),
            textAlign: TextAlign.center,
            style: HexColors.inkText(
                fontSize: 19, fontWeight: FontWeight.w800, height: 1.2)),
        const SizedBox(height: 10),
        if (config.playAgain)
          _pair(
            GoldButton(
                key: playAgainKey,
                label: config.text('play_again'),
                fontSize: 18,
                onPressed: onPlayAgain),
            _finish(),
          )
        else
          // The demo is one run (1 Dec): only "Finish", in the middle.
          Row(children: [
            const Spacer(),
            Expanded(flex: 2, child: SizedBox(height: 54, child: _finish())),
            const Spacer(),
          ]),
      ],
      if (wide && showStars) ...[
        const SizedBox(height: 12),
        _starsLine()
      ],
    ];
    return Stack(children: [
      const Positioned.fill(child: GoldFrame(radius: 22, line: 4.5)),
      Padding(
        padding: const EdgeInsets.fromLTRB(28, 26, 28, 26),
        child: wide
            ? Row(crossAxisAlignment: CrossAxisAlignment.center, children: [
                Expanded(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: left)),
                const SizedBox(width: 24),
                Expanded(
                    child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: right)),
              ])
            : Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [...left, const SizedBox(height: 16), ...right]),
      ),
      Positioned(
        top: 4,
        right: 4,
        width: 54,
        height: 54,
        child: IconButton(
          key: closeKey,
          onPressed: onClose,
          icon: const Icon(Icons.close_rounded,
              color: Color(0xFF8C6A22), size: 28),
        ),
      ),
    ]);
  }

  Widget _title() => Padding(
        padding: const EdgeInsets.only(right: 40),
        child: Text(config.text('treasures_title'),
            style: HexColors.inkText(
                fontSize: 32, fontWeight: FontWeight.w900, height: 1.1)),
      );

  Widget _body() => Text(config.text('treasures_text'),
      style: HexColors.inkText(
          fontSize: 17, fontWeight: FontWeight.w700, height: 1.25));

  Widget _starsLine() => Text(
      config
          .text('stars_left')
          .replaceAll('{spent}', '$spent')
          .replaceAll('{left}', '$left'),
      key: starsLeftKey,
      style: HexColors.inkText(
          fontSize: 16,
          fontWeight: FontWeight.w800,
          height: 1.25,
          color: const Color(0xFF2F5D2A)));

  Widget _thumbs() {
    const h = 74.0;
    Widget tile(Key key, Widget child, double w) => Container(
          key: key,
          width: w,
          height: h,
          padding: const EdgeInsets.all(3),
          decoration: BoxDecoration(
            color: const Color(0xFFFFF8E8),
            borderRadius: BorderRadius.circular(8),
            border: Border.all(color: const Color(0xFFC9A04A), width: 1.5),
          ),
          child: child,
        );
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        if (recipeImage != null)
          tile(
              recipeThumbKey,
              Image.asset(recipeImage!,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Icon(Icons.local_drink,
                      size: 40, color: Color(0xFF5E8F3E))),
              h),
        for (final c in cards)
          tile(
              cardThumbKey(c.id),
              Image.asset(c.image,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) =>
                      const ColoredBox(color: Color(0xFF3A2A16))),
              (h - 6) * kCardAspect + 6),
      ],
    );
  }

  Widget _centred(Widget button) => Row(children: [
        const Spacer(),
        Expanded(flex: 2, child: SizedBox(height: 54, child: button)),
        const Spacer(),
      ]);

  Widget _finish() => GoldButton(
      key: finishKey,
      label: config.text('finish'),
      fontSize: 18,
      onPressed: onFinish);

  /// Two buttons side by side. They are taller than 44 in design pixels
  /// because the whole plate may be scaled down a little on a small screen.
  Widget _pair(Widget a, Widget b) => Row(children: [
        Expanded(child: SizedBox(height: 54, child: a)),
        const SizedBox(width: 10),
        Expanded(child: SizedBox(height: 54, child: b)),
      ]);
}
