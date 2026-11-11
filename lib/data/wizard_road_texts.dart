import 'wizard_road_config.dart';

/// Player-facing texts of the Wizard's road, copied word for word from the JSON.
class WizardRoadTexts {
  const WizardRoadTexts._();

  /// Exact config text for [key], or the visible marker when it is missing.
  /// Uses [config] or the last good config.
  static String resolve(String key, {WizardRoadConfig? config}) {
    final text = (config ?? WizardRoadConfig.lastGood)?.texts[key];
    return (text == null || text.trim().isEmpty) ? kWizardTextMissing : text;
  }
}
