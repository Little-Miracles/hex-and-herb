import 'package:flutter/material.dart';

import '../data/dialogue_service.dart';
import '../widgets/sound_toggle.dart';

/// Temporary placeholder screen for Baba Yaga's Hut area.
///
/// Displays a "coming soon" message and a Back button that returns to
/// the Path_Selection_Screen (CrossroadsScreen).
class YagaPlaceholderScreen extends StatelessWidget {
  const YagaPlaceholderScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(
              DialogueService.instance.get('yaga.coming_soon'),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 24),
            const SoundToggleWidget(),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: () => Navigator.pop(context),
              child: Text(
                DialogueService.instance.get('placeholder.back_button'),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
