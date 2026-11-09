import 'package:flutter/material.dart';

import '../data/recipe_data.dart';
import '../game/recipe_store.dart';
import '../theme.dart';
import 'book_painter.dart';
import 'placeholder_asset.dart';
import 'recipe_checkbox.dart';
import 'typewriter_text.dart';

const String _kClosedBook = 'assets/images/academy/book_closed.webp';

/// One thing the page writes: the title, a heading or one ingredient name.
class _Step {
  const _Step.title(this.text)
      : kind = RecipeLineKind.title,
        group = -1,
        ingredientId = null,
        hasSeparator = false;
  const _Step.heading(this.text, this.group)
      : kind = RecipeLineKind.heading,
        ingredientId = null,
        hasSeparator = false;
  const _Step.item(this.text, this.group, this.ingredientId, this.hasSeparator)
      : kind = RecipeLineKind.items;

  final RecipeLineKind kind;
  final String text;
  final int group;
  final String? ingredientId;
  final bool hasSeparator;
}

/// The open recipe book over the stump. It grows out of the closed book, then
/// writes the recipe line by line. All words come from [recipe].
///
/// Must be a child of a [Stack] (it positions itself at [rect]).
class RecipePage extends StatefulWidget {
  const RecipePage({
    super.key,
    required this.recipe,
    required this.store,
    required this.rect,
    required this.onWritten,
  });

  final RecipeDef recipe;
  final RecipeStore store;

  /// Where the book sits, in the parent stack's coordinates.
  final Rect rect;

  /// Called once, after the last name has been typed.
  final VoidCallback onWritten;

  @override
  State<RecipePage> createState() => _RecipePageState();
}

class _RecipePageState extends State<RecipePage>
    with SingleTickerProviderStateMixin {
  late final AnimationController _open;
  late final List<_Step> _steps;

  /// Index of the step being typed; steps before it are finished.
  int _current = 0;
  bool _opened = false;
  bool _reported = false;

  @override
  void initState() {
    super.initState();
    _steps = _buildSteps(widget.recipe);
    _open = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 700),
    )..addStatusListener((s) {
        if (s == AnimationStatus.completed && mounted) {
          setState(() => _opened = true);
        }
      });
    _open.forward();
  }

  static List<_Step> _buildSteps(RecipeDef def) {
    final steps = <_Step>[_Step.title(def.title)];
    for (var g = 0; g < def.groups.length; g++) {
      final group = def.groups[g];
      steps.add(_Step.heading(group.heading, g));
      for (var i = 0; i < group.ingredients.length; i++) {
        final ing = group.ingredients[i];
        steps.add(
          _Step.item(ing.name, g, ing.id, i < group.ingredients.length - 1),
        );
      }
    }
    return steps;
  }

  void _stepDone(int index) {
    if (!mounted || index != _current) return;
    if (index + 1 >= _steps.length) {
      setState(() => _current = _steps.length);
      if (!_reported) {
        _reported = true;
        widget.onWritten();
      }
    } else {
      setState(() => _current = index + 1);
    }
  }

  @override
  void dispose() {
    _open.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final rect = widget.rect;
    return Positioned.fromRect(
      rect: rect,
      child: AnimatedBuilder(
        animation: _open,
        builder: (context, _) {
          final t = Curves.easeOut.transform(_open.value);
          // The closed book fades out while the spread grows in.
          final closedOpacity = (1 - t * 2).clamp(0.0, 1.0);
          final spreadOpacity = (t * 2 - 0.2).clamp(0.0, 1.0);
          return Stack(
            alignment: Alignment.center,
            children: [
              Opacity(
                opacity: spreadOpacity,
                child: Transform.scale(
                  scale: 0.35 + 0.65 * t,
                  child: _spread(rect.size),
                ),
              ),
              if (closedOpacity > 0)
                Opacity(
                  opacity: closedOpacity,
                  child: Transform.scale(
                    scale: 0.35 + 0.3 * t,
                    child: SizedBox(
                      width: rect.width * 0.5,
                      height: rect.height * 0.7,
                      child: Image.asset(
                        _kClosedBook,
                        fit: BoxFit.contain,
                        errorBuilder: (_, __, ___) => const PlaceholderWidget(
                          label: 'Book',
                          color: Color(0xFF3A2A16),
                        ),
                      ),
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  Widget _spread(Size size) {
    final geometry = BookGeometry.of(size.width, size.height, spine: 0.5);
    final unit = size.height;
    final left = geometry.spineX + size.width * 0.05;
    final right = size.width - (size.width - geometry.outerRight) - 12;
    final top = geometry.pageTop + unit * 0.06;
    final fontSize = (unit * 0.075).clamp(11.0, 26.0);

    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: SizedBox(
        width: size.width,
        height: size.height,
        child: Stack(
          children: [
            Positioned.fill(
              child: CustomPaint(
                painter: OpenBookPainter(geometry: geometry),
              ),
            ),
            if (_opened)
              Positioned(
                left: left,
                top: top,
                width: (right - left).clamp(0.0, size.width),
                height: geometry.pageBottom - top,
                // Shrinks the text if a long line or a big font needs more
                // height than the page has.
                child: LayoutBuilder(
                  builder: (context, box) => FittedBox(
                    fit: BoxFit.scaleDown,
                    alignment: Alignment.topLeft,
                    child: SizedBox(
                      width: box.maxWidth,
                      child: AnimatedBuilder(
                        animation: widget.store,
                        builder: (context, _) => _writing(fontSize),
                      ),
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  Widget _writing(double fontSize) {
    final def = widget.recipe;
    final children = <Widget>[];
    for (var i = 0; i < _steps.length && i <= _current; i++) {
      final step = _steps[i];
      if (step.kind == RecipeLineKind.title) {
        children.add(Padding(
          padding: EdgeInsets.only(bottom: fontSize * 0.5),
          child: _typed(i, step.text,
              HexColors.inkText(fontSize: fontSize * 1.2, fontWeight: FontWeight.w800)),
        ));
      } else if (step.kind == RecipeLineKind.heading) {
        children.add(Padding(
          padding: EdgeInsets.only(top: fontSize * 0.3, bottom: fontSize * 0.2),
          child: _typed(i, step.text,
              HexColors.inkText(fontSize: fontSize, fontWeight: FontWeight.w800)),
        ));
        children.add(_items(def, step.group, i, fontSize));
      }
    }
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      mainAxisSize: MainAxisSize.min,
      children: children,
    );
  }

  /// The ingredients of one group typed so far, as [checkbox][name] pieces.
  Widget _items(RecipeDef def, int group, int headingIndex, double fontSize) {
    final style = HexColors.inkText(fontSize: fontSize);
    final pieces = <Widget>[];
    for (var i = headingIndex + 1;
        i < _steps.length && i <= _current && _steps[i].group == group;
        i++) {
      final step = _steps[i];
      final done = i < _current;
      pieces.add(Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          RecipeCheckbox(
            ticked: widget.store.isTicked(def.id, step.ingredientId!),
            size: fontSize * 0.9,
          ),
          SizedBox(width: fontSize * 0.25),
          _typed(i, step.text, style),
          if (done && step.hasSeparator)
            Text(def.separator, style: style),
        ],
      ));
    }
    // Each piece shrinks to fit the page width instead of overflowing.
    return LayoutBuilder(
      builder: (context, constraints) => Wrap(
        crossAxisAlignment: WrapCrossAlignment.center,
        runSpacing: fontSize * 0.2,
        children: [
          for (final p in pieces)
            ConstrainedBox(
              constraints: BoxConstraints(maxWidth: constraints.maxWidth),
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: p,
              ),
            ),
        ],
      ),
    );
  }

  /// Finished steps show their full text at once; the current one types.
  Widget _typed(int index, String text, TextStyle style) {
    return TypewriterText(
      key: ValueKey<int>(index),
      text: text,
      style: style,
      onFinished: () => _stepDone(index),
    );
  }
}
