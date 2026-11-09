import 'package:flutter/material.dart' hide Text;

import '../widgets/book_button.dart';
import '../widgets/dialogue_label.dart';
import '../widgets/top_bar.dart';
import '../widgets/tr_text.dart';

/// Temporary placeholder screen for the Wizard's Workshop area.
///
/// Displays a "coming soon" message and a Back button that returns to
/// the Path_Selection_Screen (CrossroadsScreen).
class WizardPlaceholderScreen extends StatelessWidget {
  const WizardPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Stack(
        children: [
          Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DialogueLabel(
                  textKey: 'wizard.coming_soon',
                  builder: (_, t) => Text(t, textAlign: TextAlign.center),
                ),
                const SizedBox(height: 24),
                ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  child: DialogueLabel(
                    textKey: 'placeholder.back_button',
                    builder: (_, t) => Text(t),
                  ),
                ),
              ],
            ),
          ),
          const TopBar(bookButton: BookButton()),
        ],
      ),
    );
  }
}
