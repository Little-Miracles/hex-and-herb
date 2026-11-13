// Spec game-start, task 7.7: the placeholder for missing art.
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/widgets/placeholder_asset.dart';

void main() {
  testWidgets('renders with the given color and label', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: Center(
        child: PlaceholderWidget(
          color: Colors.orange,
          label: 'Crossroads Scene',
          width: 120,
          height: 80,
        ),
      ),
    ));
    expect(find.text('Crossroads Scene'), findsOneWidget);
    final box = tester.widget<ColoredBox>(find.descendant(
        of: find.byType(PlaceholderWidget), matching: find.byType(ColoredBox)));
    expect(box.color, Colors.orange);
    expect(tester.getSize(find.byType(PlaceholderWidget)), const Size(120, 80));
  });
}
