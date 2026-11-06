import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// The four layouts of scene-layout.md, chosen by width / height.
enum SceneLayout { phonePortrait, tabletPortrait, landscape, phoneLandscape }

SceneLayout sceneLayoutFor(double ratio) {
  if (ratio < 0.65) return SceneLayout.phonePortrait;
  if (ratio < 1.0) return SceneLayout.tabletPortrait;
  if (ratio < 1.9) return SceneLayout.landscape;
  return SceneLayout.phoneLandscape;
}

/// One thing standing on the backdrop (from `assets/data/scenes/<scene>.json`).
@immutable
class SceneItem {
  const SceneItem({
    required this.id,
    required this.x,
    required this.y,
    required this.size,
    this.draw,
    this.label,
    this.onTap,
  });

  final String id;

  /// Anchor (bottom-center), fractions of the square backdrop.
  final double x;
  final double y;

  /// Fraction of the displayed backdrop height.
  final double size;

  /// Name of a code-drawn shape ('signpost', 'pumpkin'), if any.
  final String? draw;

  /// DialogueService key of the label, if any.
  final String? label;
  final String? onTap;
}

class SceneDef {
  const SceneDef(this.backdrop, this.layouts);

  final String backdrop;
  final Map<SceneLayout, List<SceneItem>> layouts;

  List<SceneItem> itemsFor(SceneLayout layout) => layouts[layout] ?? const [];

  static Future<SceneDef> load(String assetPath) async {
    final json =
        jsonDecode(await rootBundle.loadString(assetPath)) as Map<String, dynamic>;
    final layouts = <SceneLayout, List<SceneItem>>{};
    final raw = json['layouts'] as Map<String, dynamic>;
    for (final layout in SceneLayout.values) {
      final list = raw[layout.name] as List? ?? const [];
      layouts[layout] = [
        for (final e in list.cast<Map<String, dynamic>>())
          if (e['draw'] != null)
            SceneItem(
              id: e['id'] as String,
              x: (e['anchor']['x'] as num).toDouble(),
              y: (e['anchor']['y'] as num).toDouble(),
              size: (e['size'] as num).toDouble(),
              draw: e['draw'] as String,
              label: e['label'] as String?,
              onTap: e['onTap'] as String?,
            ),
      ];
    }
    return SceneDef(json['backdrop'] as String, layouts);
  }
}
