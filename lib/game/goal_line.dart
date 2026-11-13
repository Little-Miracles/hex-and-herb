/// Keeps the text of the goal line. A step without text keeps the previous
/// line; with no earlier line the author's marker is shown. A text equal to
/// the marker is returned unchanged (no fallback). Pure Dart.
class GoalLineResolver {
  static const String placeholder = 'TODO: text from author';

  String? _last;

  /// The text to show for a step whose data text is [stepText].
  String resolve(String? stepText) {
    if (stepText != null && stepText.trim().isNotEmpty) {
      _last = stepText;
    }
    return _last ?? placeholder;
  }
}
