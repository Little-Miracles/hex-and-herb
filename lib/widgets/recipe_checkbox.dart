import 'package:flutter/material.dart';

import '../theme.dart';

/// A small box in front of an ingredient: an empty ring or a green circle with
/// a check mark (drawn like the journal entries).
class RecipeCheckbox extends StatelessWidget {
  const RecipeCheckbox({
    super.key,
    required this.ticked,
    this.size = 24,
    this.onTap,
  });

  final bool ticked;
  final double size;

  /// Null makes the box read-only.
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final box = Container(
      width: size,
      height: size,
      decoration: ticked
          ? const BoxDecoration(
              shape: BoxShape.circle,
              color: Color(0xFF2E7D32),
            )
          : BoxDecoration(
              shape: BoxShape.circle,
              border: Border.all(color: HexColors.ink, width: 2),
            ),
      child: ticked
          ? Icon(Icons.check, size: size * 0.75, color: Colors.white)
          : null,
    );
    if (onTap == null) return box;
    // Keep the touch target comfortable even when the box itself is small.
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: onTap,
      child: box,
    );
  }
}
