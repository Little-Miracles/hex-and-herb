import 'package:flutter/widgets.dart';

/// Width of one page of the open book (the right page) on a 390 px phone.
/// The book pages are written for this width.
const double kBookPageReference = 178;

/// Sizes for everything inside one panel, derived from the panel width
/// (scene-layout rule 5a). Write sizes as they look on the reference panel
/// (a panel on a 390 px phone) and call [px]: the result is that same
/// fraction of the real panel width, so a narrow panel shrinks and a wide
/// one grows, up to [maxScale] so a laptop panel does not get giant text.
class PanelScale {
  const PanelScale(this.width, {this.reference = 360, this.maxScale = 1.3});

  /// The real width of the panel.
  final double width;

  /// The panel width the design numbers were written for.
  final double reference;

  final double maxScale;

  double get factor {
    final f = width / reference;
    return f > maxScale ? maxScale : f;
  }

  /// A size written for the reference panel, scaled to this panel.
  double px(double designPx) => designPx * factor;

  /// A fraction of the panel width (for sizes that are naturally relative).
  double fraction(double f) => width * f;

  /// The scale of the nearest [PanelScaleScope]; the reference size without
  /// one (so a widget used alone keeps its design look).
  static PanelScale of(BuildContext context) {
    final scope = context.dependOnInheritedWidgetOfExactType<PanelScaleScope>();
    return scope?.scale ?? const PanelScale(360);
  }
}

/// Gives the scale of a panel to everything below it.
class PanelScaleScope extends InheritedWidget {
  const PanelScaleScope({super.key, required this.scale, required super.child});

  final PanelScale scale;

  @override
  bool updateShouldNotify(PanelScaleScope oldWidget) =>
      oldWidget.scale.width != scale.width ||
      oldWidget.scale.reference != scale.reference ||
      oldWidget.scale.maxScale != scale.maxScale;
}

/// Measures the space it is given and builds its child with a [PanelScale]
/// for that width (also available below through [PanelScale.of]).
class PanelScaleBuilder extends StatelessWidget {
  const PanelScaleBuilder({
    super.key,
    this.reference = 360,
    this.maxScale = 1.3,
    required this.builder,
  });

  final double reference;
  final double maxScale;
  final Widget Function(BuildContext context, PanelScale scale) builder;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
        builder: (context, c) {
          final scale = PanelScale(
              c.hasBoundedWidth
                  ? c.maxWidth
                  : MediaQuery.of(context).size.width,
              reference: reference,
              maxScale: maxScale);
          return PanelScaleScope(scale: scale, child: builder(context, scale));
        },
      );
}
