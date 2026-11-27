import 'dart:convert';
import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;
import 'package:flutter/services.dart';

import '../../theme.dart';
import '../bevel_button.dart';
import '../ingredient_image.dart';
import '../panel_scale.dart';
import '../tr_text.dart';

/// One ingredient tile of the recipe card.
class RecipeCardIngredient {
  const RecipeCardIngredient(
      {required this.id,
      required this.name,
      required this.amount,
      this.note = '',
      this.icon});

  final String id, name, amount, note;

  /// A drawn icon instead of an ingredient picture (water has no picture).
  final String? icon;
}

/// A line with a small icon (a step, or a "why it's nice" line).
class RecipeCardLine {
  const RecipeCardLine(this.icon, this.text);
  final String icon, text;
}

/// `assets/data/recipe_card.json`: the illustrated, human recipe card that
/// the Academy gives as the gift of the quest. All texts are English; they
/// are translated on the fly like every text of the game.
class RecipeCardData {
  RecipeCardData._(this._json);

  static const String assetPath = 'assets/data/recipe_card.json';
  static RecipeCardData? _loaded;

  final Map<String, dynamic> _json;

  static Future<RecipeCardData> load({bool reload = false}) async {
    if (_loaded != null && !reload) return _loaded!;
    final raw = await rootBundle.loadString(assetPath);
    return _loaded = RecipeCardData.parse(raw);
  }

  factory RecipeCardData.parse(String source) =>
      RecipeCardData._(jsonDecode(source) as Map<String, dynamic>);

  Map<String, dynamic> _r(String id) =>
      (_json[id] as Map?)?.cast<String, dynamic>() ?? const {};

  String text(String id, String key) => _r(id)[key]?.toString() ?? '';

  List<String> list(String id, String key) =>
      [for (final s in (_r(id)[key] as List? ?? const [])) s.toString()];

  List<RecipeCardIngredient> ingredients(String id) => [
        for (final m in (_r(id)['ingredients'] as List? ?? const [])
            .cast<Map<String, dynamic>>())
          RecipeCardIngredient(
            id: m['id'].toString(),
            name: m['name']?.toString() ?? '',
            amount: m['amount']?.toString() ?? '',
            note: m['note']?.toString() ?? '',
            icon: m['icon']?.toString(),
          ),
      ];

  List<RecipeCardLine> lines(String id, String key) => [
        for (final m in (_r(id)[key] as List? ?? const [])
            .cast<Map<String, dynamic>>())
          RecipeCardLine(m['icon']?.toString() ?? '', m['text'].toString()),
      ];

  bool has(String id) => _json.containsKey(id);
}

// Colours of the card: parchment, forest-green headings, a gold frame.
const Color _kGreen = Color(0xFF2F5D2A);
const Color _kGreenLight = Color(0xFF5E8F3E);
const Color _kGold = Color(0xFFC9A04A);
const Color _kGoldDeep = Color(0xFF8C6A22);
const Color _kTile = Color(0xFFFFF8E8);
const Color _kCare = Color(0xFFFFF0C2);

IconData _iconOf(String name) => switch (name) {
      'cut' => Icons.content_cut_rounded,
      'rinse' => Icons.water_drop_outlined,
      'blend' => Icons.blender_outlined,
      'timer' => Icons.timer_outlined,
      'strain' => Icons.filter_alt_outlined,
      'spoon' => Icons.soup_kitchen_outlined,
      'sun' => Icons.wb_sunny_outlined,
      'leaf' => Icons.eco_outlined,
      'water' => Icons.local_drink_outlined,
      'lemon' => Icons.spa_outlined,
      'heart' => Icons.favorite_border_rounded,
      _ => Icons.circle_outlined,
    };

Color _lineColor(String name) => switch (name) {
      'sun' => const Color(0xFFE0A21B),
      'leaf' => _kGreenLight,
      'water' => const Color(0xFF3C8DCB),
      'lemon' => const Color(0xFFD1B000),
      'heart' => const Color(0xFFC0504D),
      _ => _kGreen,
    };

/// The small recipe card on the desk (mirror of "My cards"): a parchment
/// with a gold frame and the elixir; a tap opens the large card.
class RecipeMiniCard extends StatelessWidget {
  const RecipeMiniCard({
    super.key,
    required this.image,
    required this.label,
    required this.onOpen,
  });

  final String image;
  final String label;
  final VoidCallback onOpen;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth, h = c.maxHeight;
      return GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onOpen,
        child: Stack(clipBehavior: Clip.none, children: [
          Positioned.fill(child: GoldFrame(radius: w * 0.08, line: w * 0.025)),
          Positioned.fill(
            child: Padding(
              padding: EdgeInsets.all(w * 0.1),
              child: Column(children: [
                Expanded(
                  child: Image.asset(image,
                      fit: BoxFit.contain,
                      errorBuilder: (_, __, ___) => Icon(Icons.local_drink,
                          size: w * 0.5, color: _kGreenLight)),
                ),
                SizedBox(height: h * 0.03),
                Icon(Icons.zoom_in_rounded, size: w * 0.2, color: _kGoldDeep),
              ]),
            ),
          ),
          Positioned(
            left: -w * 0.3,
            width: w * 1.6,
            top: h * 1.04,
            child: Text(label,
                textAlign: TextAlign.center,
                maxLines: 2,
                style: TextStyle(
                    color: HexColors.silverBright,
                    fontSize: w * 0.19,
                    fontWeight: FontWeight.w700,
                    shadows: const [
                      Shadow(color: Colors.black, blurRadius: 6)
                    ])),
          ),
        ]),
      );
    });
  }
}

/// The large illustrated recipe card: title with the elixir, the ingredient
/// tiles, the numbered steps with arrows, "why it's nice", "good to know",
/// the tip, and the print button. Every size is a fraction of the card's
/// width (rubber); the content scrolls inside the frame when it is taller
/// than the screen.
class RecipeCardView extends StatelessWidget {
  const RecipeCardView({
    super.key,
    required this.data,
    required this.recipeId,
    required this.printLabel,
    this.onPrint,
    this.onClose,
    this.printMode = false,
  });

  /// The card for printing: its whole height (no scrolling), without the
  /// print button and the cross. It is drawn off screen and saved as a
  /// picture, so the printed page is the same card the player saw.
  const RecipeCardView.printable({
    super.key,
    required this.data,
    required this.recipeId,
  })  : printLabel = '',
        onPrint = null,
        onClose = null,
        printMode = true;

  final bool printMode;
  final RecipeCardData data;
  final String recipeId;
  final String printLabel;
  final VoidCallback? onPrint;
  final VoidCallback? onClose;

  static const Key cardKey = ValueKey('academy_recipe_card');
  static const Key printKey = ValueKey('academy_recipe_print');
  static const Key closeKey = ValueKey('academy_recipe_close');
  static Key iconKey(String id) => ValueKey('academy_recipe_icon_$id');

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final s = PanelScale(w, reference: 620, maxScale: 1.25);
      final pad = s.px(22);
      final buttonH = math.max(44.0, s.px(46));
      if (printMode) {
        return Stack(children: [
          Positioned.fill(
              child: GoldFrame(radius: s.px(18), line: s.px(4))),
          Padding(
            padding: EdgeInsets.all(pad),
            child: _content(s, w - 2 * pad),
          ),
        ]);
      }
      return Stack(children: [
        Positioned.fill(child: GoldFrame(radius: s.px(18), line: s.px(4))),
        Positioned.fill(
          child: Padding(
            padding: EdgeInsets.fromLTRB(pad, pad, pad, pad * 0.6),
            child: Column(children: [
              Expanded(
                child: ClipRect(
                  child: SingleChildScrollView(
                    child: _content(s, w - 2 * pad),
                  ),
                ),
              ),
              SizedBox(height: s.px(8)),
              SizedBox(
                height: buttonH,
                child: Center(
                  child: BevelButton(
                    key: printKey,
                    compact: true,
                    label: printLabel,
                    onPressed: () => onPrint?.call(),
                  ),
                ),
              ),
            ]),
          ),
        ),
        Positioned(
          top: s.px(4),
          right: s.px(4),
          width: 44,
          height: 44,
          child: Material(
            color: Colors.transparent,
            child: IconButton(
              key: closeKey,
              onPressed: onClose,
              icon: Icon(Icons.close_rounded,
                  color: _kGoldDeep, size: math.max(24.0, s.px(28))),
            ),
          ),
        ),
      ]);
    });
  }

  Widget _content(PanelScale s, double inner) {
    final id = recipeId;
    final wide = inner >= 470;
    final header = Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(data.text(id, 'title'),
                  style: TextStyle(
                      color: _kGreen,
                      fontSize: s.px(34),
                      fontWeight: FontWeight.w900,
                      fontStyle: FontStyle.italic,
                      height: 1.1)),
              SizedBox(height: s.px(6)),
              Text(data.text(id, 'subtitle'),
                  style: TextStyle(
                      color: _kGreenLight,
                      fontSize: s.px(17),
                      fontStyle: FontStyle.italic,
                      fontWeight: FontWeight.w700)),
            ],
          ),
        ),
        SizedBox(width: s.px(10)),
        Image.asset(data.text(id, 'image'),
            width: inner * 0.24,
            height: inner * 0.24,
            fit: BoxFit.contain,
            errorBuilder: (_, __, ___) => SizedBox(width: inner * 0.24)),
      ],
    );

    final tiles = Wrap(
      spacing: s.px(6),
      runSpacing: s.px(6),
      alignment: WrapAlignment.center,
      children: [
        for (final ing in data.ingredients(id)) _ingredientTile(s, ing, inner),
      ],
    );

    final steps = data.lines(id, 'steps');
    final stepRow = Wrap(
      alignment: WrapAlignment.center,
      crossAxisAlignment: WrapCrossAlignment.center,
      runSpacing: s.px(8),
      children: [
        for (var i = 0; i < steps.length; i++) ...[
          _stepTile(s, i + 1, steps[i], inner),
          if (i < steps.length - 1)
            Padding(
              padding: EdgeInsets.symmetric(horizontal: s.px(2)),
              child: Icon(Icons.arrow_forward_rounded,
                  size: s.px(18), color: _kGreenLight),
            ),
        ],
      ],
    );

    final nice = _box(
      s,
      icon: Icons.favorite_rounded,
      title: data.text(id, 'niceTitle'),
      color: Colors.white.withOpacity(0.55),
      child: Column(children: [
        for (final l in data.lines(id, 'nice'))
          Padding(
            padding: EdgeInsets.only(bottom: s.px(8)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Container(
                width: s.px(30),
                height: s.px(30),
                decoration: BoxDecoration(
                    color: _lineColor(l.icon), shape: BoxShape.circle),
                child: Icon(_iconOf(l.icon),
                    size: s.px(18), color: Colors.white),
              ),
              SizedBox(width: s.px(8)),
              Expanded(
                child: Text(l.text,
                    style: HexColors.inkText(
                        fontSize: s.px(14),
                        fontWeight: FontWeight.w600,
                        height: 1.3)),
              ),
            ]),
          ),
      ]),
    );

    final care = _box(
      s,
      icon: Icons.error_outline_rounded,
      title: data.text(id, 'careTitle'),
      color: _kCare,
      child: Column(children: [
        for (final t in data.list(id, 'care'))
          Padding(
            padding: EdgeInsets.only(bottom: s.px(6)),
            child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Padding(
                padding: EdgeInsets.only(top: s.px(6)),
                child: Container(
                    width: s.px(6),
                    height: s.px(6),
                    decoration: const BoxDecoration(
                        color: _kGoldDeep, shape: BoxShape.circle)),
              ),
              SizedBox(width: s.px(8)),
              Expanded(
                child: Text(t,
                    style: HexColors.inkText(
                        fontSize: s.px(13),
                        fontWeight: FontWeight.w600,
                        height: 1.3)),
              ),
            ]),
          ),
      ]),
    );

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        header,
        SizedBox(height: s.px(14)),
        _pill(s, Icons.eco_rounded, data.text(id, 'ingredientsTitle')),
        SizedBox(height: s.px(8)),
        tiles,
        SizedBox(height: s.px(16)),
        _pill(s, Icons.restaurant_rounded, data.text(id, 'stepsTitle')),
        SizedBox(height: s.px(8)),
        stepRow,
        SizedBox(height: s.px(6)),
        Text(data.text(id, 'noBoil'),
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _kGreen,
                fontSize: s.px(13),
                fontStyle: FontStyle.italic,
                fontWeight: FontWeight.w700)),
        SizedBox(height: s.px(14)),
        if (wide)
          IntrinsicHeight(
            child: Row(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
              Expanded(flex: 11, child: nice),
              SizedBox(width: s.px(10)),
              Expanded(flex: 9, child: care),
            ]),
          )
        else ...[
          nice,
          SizedBox(height: s.px(10)),
          care,
        ],
        SizedBox(height: s.px(12)),
        _tip(s, id),
      ],
    );
  }

  Widget _pill(PanelScale s, IconData icon, String title) => Align(
        alignment: Alignment.centerLeft,
        child: Container(
          padding:
              EdgeInsets.symmetric(horizontal: s.px(14), vertical: s.px(6)),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [_kGreen, _kGreenLight]),
            borderRadius: BorderRadius.circular(s.px(20)),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: Colors.white, size: s.px(20)),
            SizedBox(width: s.px(8)),
            Flexible(
              child: Text(title,
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: s.px(17),
                      fontWeight: FontWeight.w800)),
            ),
          ]),
        ),
      );

  Widget _ingredientTile(PanelScale s, RecipeCardIngredient ing, double inner) {
    // Five tiles in a row on a wide card, fewer when narrow; never cut.
    final perRow = inner >= 470 ? 5 : (inner >= 300 ? 4 : 3);
    final tileW = (inner - s.px(6) * (perRow - 1)) / perRow - 0.5;
    final pic = tileW * 0.62;
    return Container(
      key: iconKey(ing.id),
      width: tileW,
      padding: EdgeInsets.symmetric(vertical: s.px(6), horizontal: s.px(3)),
      decoration: BoxDecoration(
        color: _kTile,
        borderRadius: BorderRadius.circular(s.px(10)),
        border: Border.all(color: _kGold.withOpacity(0.45)),
      ),
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        if (ing.icon != null)
          SizedBox(
            width: pic,
            height: pic,
            child: Icon(_iconOf(ing.icon!),
                size: pic * 0.8, color: const Color(0xFF3C8DCB)),
          )
        else
          IngredientImage(ing.id, size: pic),
        SizedBox(height: s.px(3)),
        Text(ing.name,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: HexColors.inkText(
                fontSize: s.px(12.5), fontWeight: FontWeight.w800, height: 1.15)),
        Text(ing.amount,
            textAlign: TextAlign.center,
            style: TextStyle(
                color: _kGreen,
                fontSize: s.px(12.5),
                fontWeight: FontWeight.w800)),
        if (ing.note.isNotEmpty)
          Text('(${ing.note})',
              textAlign: TextAlign.center,
              maxLines: 2,
              style: HexColors.inkText(fontSize: s.px(10.5), height: 1.15)),
      ]),
    );
  }

  Widget _stepTile(PanelScale s, int n, RecipeCardLine l, double inner) {
    final tileW = math.min(inner * 0.27, s.px(132));
    final circle = tileW * 0.5;
    return SizedBox(
      width: tileW,
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Stack(clipBehavior: Clip.none, children: [
          Container(
            width: circle,
            height: circle,
            decoration: BoxDecoration(
              color: _kTile,
              shape: BoxShape.circle,
              border: Border.all(color: _kGold, width: s.px(2)),
            ),
            child: Icon(_iconOf(l.icon), size: circle * 0.55, color: _kGreen),
          ),
          Positioned(
            left: -s.px(4),
            top: -s.px(4),
            child: Container(
              width: s.px(22),
              height: s.px(22),
              alignment: Alignment.center,
              decoration:
                  const BoxDecoration(color: _kGreen, shape: BoxShape.circle),
              child: Text('$n',
                  style: TextStyle(
                      color: Colors.white,
                      fontSize: s.px(12),
                      fontWeight: FontWeight.w900)),
            ),
          ),
        ]),
        SizedBox(height: s.px(4)),
        Text(l.text,
            textAlign: TextAlign.center,
            maxLines: 4,
            style: HexColors.inkText(
                fontSize: s.px(12), fontWeight: FontWeight.w700, height: 1.2)),
      ]),
    );
  }

  Widget _box(PanelScale s,
          {required IconData icon,
          required String title,
          required Color color,
          required Widget child}) =>
      Container(
        padding: EdgeInsets.all(s.px(12)),
        decoration: BoxDecoration(
          color: color,
          borderRadius: BorderRadius.circular(s.px(12)),
          border: Border.all(color: _kGold.withOpacity(0.6)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(icon, color: _kGreen, size: s.px(22)),
            SizedBox(width: s.px(8)),
            Expanded(
              child: Text(title,
                  style: TextStyle(
                      color: _kGreen,
                      fontSize: s.px(17),
                      fontWeight: FontWeight.w900)),
            ),
          ]),
          SizedBox(height: s.px(8)),
          child,
        ]),
      );

  Widget _tip(PanelScale s, String id) => Container(
        padding: EdgeInsets.all(s.px(12)),
        decoration: BoxDecoration(
          gradient: const LinearGradient(colors: [_kGreen, _kGreenLight]),
          borderRadius: BorderRadius.circular(s.px(12)),
        ),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            Icon(Icons.star_rounded,
                color: HexColors.goldenGlow, size: s.px(22)),
            SizedBox(width: s.px(6)),
            Text(data.text(id, 'tipTitle'),
                style: TextStyle(
                    color: Colors.white,
                    fontSize: s.px(16),
                    fontWeight: FontWeight.w900)),
          ]),
          SizedBox(height: s.px(4)),
          Text(data.text(id, 'tip'),
              style: TextStyle(
                  color: Colors.white, fontSize: s.px(14), height: 1.3)),
          SizedBox(height: s.px(6)),
          Align(
            alignment: Alignment.centerRight,
            child: Text(data.text(id, 'footer'),
                style: TextStyle(
                    color: HexColors.goldenGlow,
                    fontSize: s.px(16),
                    fontStyle: FontStyle.italic,
                    fontWeight: FontWeight.w800)),
          ),
        ]),
      );
}

/// Parchment with a double gold frame around its edge: a thick outer line
/// and a thin inner one (point 3 of 26 Nov). Shared by the recipe card and
/// the treasures plate.
class GoldFrame extends StatelessWidget {
  const GoldFrame({super.key, required this.radius, required this.line});

  final double radius;
  final double line;

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        gradient: const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [Color(0xFFFDF6E3), HexColors.parchment, Color(0xFFE6D3A8)],
        ),
        border: Border.all(color: _kGold, width: line),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.5),
              blurRadius: radius,
              offset: Offset(0, radius * 0.25)),
        ],
      ),
      child: Padding(
        padding: EdgeInsets.all(line * 1.6),
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(math.max(0, radius - line * 2)),
            border: Border.all(
                color: _kGoldDeep.withOpacity(0.55),
                width: math.max(1, line * 0.35)),
          ),
        ),
      ),
    );
  }
}
