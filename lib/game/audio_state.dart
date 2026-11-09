import 'package:flutter/widgets.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Manages the sound-on/off preference and persists it across sessions.
class AudioState extends ChangeNotifier {
  static const _prefKey = 'sound_on';

  bool _isSoundOn = true;
  bool get isSoundOn => _isSoundOn;

  /// Loads the persisted preference from [SharedPreferences].
  /// Defaults to `true` if the key has never been written.
  Future<void> init() async {
    final prefs = await SharedPreferences.getInstance();
    _isSoundOn = prefs.getBool(_prefKey) ?? true;
    notifyListeners();
  }

  /// Flips [isSoundOn], notifies listeners, and persists the new value.
  Future<void> toggle() async {
    _isSoundOn = !_isSoundOn;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefKey, _isSoundOn);
  }
}

/// Provides [AudioState] to the widget tree via Flutter's built-in
/// [InheritedNotifier] — no extra packages required.
class AudioStateScope extends InheritedNotifier<AudioState> {
  const AudioStateScope({
    super.key,
    required AudioState notifier,
    required super.child,
  }) : super(notifier: notifier);

  /// Returns the [AudioState] from the nearest [AudioStateScope] ancestor.
  static AudioState? maybeOf(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AudioStateScope>()
        ?.notifier;
  }

  static AudioState of(BuildContext context) {
    return context
        .dependOnInheritedWidgetOfExactType<AudioStateScope>()!
        .notifier!;
  }
}
