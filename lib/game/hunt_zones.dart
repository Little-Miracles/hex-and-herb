import 'dart:ui';

/// One tappable bundle of the herb hunt. [rect] is in picture pixels.
class HuntZone {
  const HuntZone(this.id, this.right, this.rect);

  final String id;

  /// True for thyme, marjoram and rosemary; false for the decoys.
  final bool right;
  final Rect rect;
}
