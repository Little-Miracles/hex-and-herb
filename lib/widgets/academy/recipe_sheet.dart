import 'dart:math' as math;

import 'package:flutter/material.dart' hide Text;

import '../../data/recipe_data.dart';
import '../../theme.dart';
import '../bevel_button.dart';
import '../finale/draw_kit.dart';
import '../finale/recipes_tab.dart' show splitCardParagraphs;
import '../finale/slot_art.dart';
import '../ingredient_image.dart';
import '../panel_scale.dart';
import '../tr_text.dart';

/// The recipe, the free gift of the quest: a parchment that floats beside the
/// desk (no glow), with the recipe title, the ingredient pictures with their
/// names and the human recipe text, and the print button under it.
///
/// Everything inside is a fraction of the sheet's width (rubber); a narrow
/// sheet shows smaller text and the text scrolls inside the parchment.
class RecipeSheet extends StatefulWidget {
  const RecipeSheet({
    super.key,
    required this.recipe,
    required this.printLabel,
    required this.onPrint,
  });

  final RecipeDef recipe;
  final String printLabel;
  final VoidCallback onPrint;

  static const Key sheetKey = ValueKey('academy_recipe_sheet');
  static const Key printKey = ValueKey('academy_recipe_print');
  static Key iconKey(String id) => ValueKey('academy_recipe_icon_$id');

  @override
  State<RecipeSheet> createState() => _RecipeSheetState();
}

class _RecipeSheetState extends State<RecipeSheet>
    with TickerProviderStateMixin {
  // One slow sine: the sheet drifts up and down a little. No glow.
  late final AnimationController _float =
      AnimationController(vsync: this, duration: const Duration(seconds: 6))
        ..repeat();
  late final AnimationController _enter = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 600))
    ..forward();

  @override
  void dispose() {
    _float.dispose();
    _enter.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final paragraphs = splitCardParagraphs(widget.recipe.card);
    return LayoutBuilder(builder: (context, c) {
      final w = c.maxWidth;
      final h = c.maxHeight;
      final s = PanelScale(w, reference: 300, maxScale: 1.3);
      final buttonH = math.max(44.0, s.px(44));
      final gap = s.px(8);
      final sheetH = math.max(0.0, h - buttonH - gap);
      return AnimatedBuilder(
        animation: Listenable.merge([_float, _enter]),
        builder: (context, child) {
          final t = Curves.easeOutCubic.transform(_enter.value);
          final drift = math.sin(_float.value * 2 * math.pi) * h * 0.008;
          return Opacity(
            opacity: t,
            child: Transform.translate(
                offset: Offset(0, drift + (1 - t) * h * 0.08), child: child),
          );
        },
        child: Column(
          children: [
            SizedBox(
              key: RecipeSheet.sheetKey,
              width: w,
              height: sheetH,
              child: SlotArt(
                slot: 'recipe_sheet',
                width: w,
                height: sheetH,
                fallback: const CustomPaint(painter: _ParchmentPainter()),
                overlay: _content(s, paragraphs),
              ),
            ),
            SizedBox(height: gap),
            SizedBox(
              height: buttonH,
              child: Center(
                child: BevelButton(
                  key: RecipeSheet.printKey,
                  compact: true,
                  label: widget.printLabel,
                  onPressed: widget.onPrint,
                ),
              ),
            ),
          ],
        ),
      );
    });
  }

  Widget _content(PanelScale s, List<String> paragraphs) {
    final title = paragraphs.isEmpty ? widget.recipe.title : paragraphs.first;
    final rest = paragraphs.length > 1 ? paragraphs.sublist(1) : <String>[];
    return Padding(
      padding: EdgeInsets.symmetric(horizontal: s.px(18), vertical: s.px(16)),
      child: ClipRect(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title,
                  style: HexColors.inkText(
                      fontSize: s.px(20),
                      fontWeight: FontWeight.w800,
                      height: 1.2)),
              SizedBox(height: s.px(10)),
              Wrap(
                spacing: s.px(6),
                runSpacing: s.px(8),
                children: [
                  for (final group in widget.recipe.groups)
                    for (final ing in group.ingredients)
                      SizedBox(
                        key: RecipeSheet.iconKey(ing.id),
                        width: s.px(60),
                        child: Column(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IngredientImage(ing.id,
                                size: s.px(46),
                                glow: group.source == 'magician'),
                            SizedBox(height: s.px(2)),
                            Text(ing.name,
                                textAlign: TextAlign.center,
                                maxLines: 3,
                                style: HexColors.inkText(
                                    fontSize: s.px(11),
                                    fontWeight: FontWeight.w700)),
                          ],
                        ),
                      ),
                ],
              ),
              SizedBox(height: s.px(10)),
              for (final p in rest)
                Padding(
                  padding: EdgeInsets.only(bottom: s.px(8)),
                  child: Text(p,
                      style: HexColors.inkText(
                          fontSize: s.px(13),
                          fontWeight: FontWeight.w600,
                          height: 1.3)),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The parchment, lit from the top left: a gradient body, a thin dark rim on
/// the shadow side, a soft shadow under it and one faint streak of light
/// (drawing rules).
class _ParchmentPainter extends CustomPainter {
  const _ParchmentPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final body =
        RRect.fromRectAndRadius(rect, Radius.circular(size.width * 0.04));
    final path = Path()..addRRect(body);
    canvas.drawShadow(path, Colors.black, size.width * 0.03, true);
    canvas.drawRRect(
      body,
      Paint()
        ..shader = const LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            Color(0xFFFBF0D6),
            HexColors.parchment,
            Color(0xFFD9C197),
          ],
          stops: [0.0, 0.5, 1.0],
        ).createShader(rect),
    );
    rim(canvas, path, HexColors.parchmentDark);
    specular(canvas, rect, 0.2);
  }

  @override
  bool shouldRepaint(_ParchmentPainter old) => false;
}
