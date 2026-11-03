import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';

/// A colored box with a centered label, used wherever a real art asset is
/// missing. Renders immediately without requiring any file on disk.
///
/// On first build (in debug mode only) the widget logs the missing asset name
/// so the author can track which files are still needed.
class PlaceholderWidget extends StatelessWidget {
  const PlaceholderWidget({
    super.key,
    required this.label,
    this.color = Colors.purple,
    this.width,
    this.height,
  });

  final String label;
  final Color color;
  final double? width;
  final double? height;

  @override
  Widget build(BuildContext context) {
    if (kDebugMode) {
      debugPrint('[Placeholder] missing asset: $label');
    }
    return SizedBox(
      width: width,
      height: height,
      child: ColoredBox(
        color: color,
        child: Center(
          child: Text(label),
        ),
      ),
    );
  }
}
