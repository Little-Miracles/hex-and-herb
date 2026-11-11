import 'yaga_road_config.dart';

/// Player-facing texts of the Yaga road, copied word for word from the JSON.
class YagaRoadTexts {
  const YagaRoadTexts._();

  /// Visible marker shown when a text is missing; never invent text.
  static const String missing = 'TODO: text from author';

  /// Exact config text for [key], or [missing]. Uses [config] or the last
  /// good config.
  static String resolve(String key, {YagaRoadConfig? config}) {
    final text = (config ?? YagaRoadConfig.lastGood)?.texts[key];
    return (text == null || text.trim().isEmpty) ? missing : text;
  }
}
