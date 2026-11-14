import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

import 'artifacts_state.dart';

/// One thing lying in the Academy storeroom.
@immutable
class StoreroomItem {
  const StoreroomItem({
    required this.id,
    required this.label,
    required this.image,
    this.startInSatchel = false,
    this.note = '',
  });

  final String id;
  final String label;
  final String image;
  final bool startInSatchel;

  /// Shown under the satchel when the item goes in: why it is (not) needed.
  final String note;
}

enum StoreroomToggle { added, removed, unknown, ignored }

/// Packing the satchel by hand (pure logic, no widgets). A useless item costs
/// points when it goes in; it may be taken out again, but the points stay
/// spent. The items, the
/// texts and which items are needed for the step all come from
/// `assets/data/storeroom.json`.
class StoreroomState extends ChangeNotifier {
  StoreroomState();

  /// For tests and tools.
  StoreroomState.fromData({
    required List<StoreroomItem> items,
    required Set<String> needed,
    String title = '',
    String line = '',
    String hint = '',
  })  : _items = List.of(items),
        _needed = Set.of(needed),
        _title = title,
        _line = line,
        _hint = hint,
        _loaded = true {
    _reset();
  }

  static final StoreroomState instance = StoreroomState();

  List<StoreroomItem> _items = const [];
  Set<String> _needed = const {};
  String _title = '';
  String _line = '';
  String _hint = '';
  bool _loaded = false;

  /// Ids in the satchel, in the order they were put in.
  final List<String> _inSatchel = [];

  /// Same item tapped again within this time: ignored.
  static const int tapGuardMs = 400;

  final Map<String, int> _lastTapMs = {};

  /// True when the last [toggle] put a not-needed item in (the window then
  /// plays the giggle).
  bool lastAddedWrong = false;

  /// The item put in last (its note shows under the satchel); null at first.
  String? lastAddedId;

  /// The "ready to go?" question when the satchel is packed: texts.
  String readyQuestion = '';
  String readyYes = '';
  String readyNo = '';
  String readyBookHint = '';

  /// The button under a packed scroll's note.
  String readLabel = 'Read';

  /// Bumped when the player answers "Yes, let's go!": the Academy listens
  /// and goes on to the forest.
  final ValueNotifier<int> goRequest = ValueNotifier<int>(0);

  /// True once the player answered "Not yet": from then on the Academy's
  /// Continue button is the way out (the two exits take turns, 14 Nov).
  bool readyDeclined = false;

  /// "Not yet" in the storeroom.
  void declineReady() {
    readyDeclined = true;
    notifyListeners();
  }

  /// Points for putting a needed item in, and for a useless one (negative).
  int pointsNeeded = 5;
  int pointsUseless = -5;

  bool get loaded => _loaded;
  String get title => _title;
  String get line => _line;
  String get hint => _hint;
  List<StoreroomItem> get items => List.unmodifiable(_items);
  Set<String> get needed => Set.unmodifiable(_needed);
  List<String> get inSatchel => List.unmodifiable(_inSatchel);

  StoreroomItem? itemById(String id) {
    for (final i in _items) {
      if (i.id == id) return i;
    }
    return null;
  }

  bool isInSatchel(String id) => _inSatchel.contains(id);
  bool isNeeded(String id) => _needed.contains(id);

  /// Every needed item is in the satchel (useless extras may be in too):
  /// green check.
  bool get isCorrect => _needed.every(_inSatchel.contains);

  /// The Academy's Continue button may show only when this is true.
  bool get canContinue => _loaded && isCorrect;

  /// Puts the item in, or takes it out when it is already inside.
  StoreroomToggle toggle(String id) {
    if (itemById(id) == null) return StoreroomToggle.unknown;
    if (_inSatchel.remove(id)) {
      lastAddedWrong = false;
      if (lastAddedId == id) lastAddedId = null;
      _changed();
      return StoreroomToggle.removed;
    }
    _inSatchel.add(id);
    lastAddedId = id;
    lastAddedWrong = !isNeeded(id);
    _changed();
    return StoreroomToggle.added;
  }

  /// A player tap: like [toggle], but a second tap on the same item within
  /// [tapGuardMs] is ignored, so a double tap cannot put it in and out again.
  /// [nowMs] is any steadily growing clock in milliseconds.
  StoreroomToggle tap(String id, int nowMs) {
    if (itemById(id) == null) return StoreroomToggle.unknown;
    final last = _lastTapMs[id];
    if (last != null && nowMs - last < tapGuardMs) {
      return StoreroomToggle.ignored;
    }
    _lastTapMs[id] = nowMs;
    return toggle(id);
  }

  /// Fresh packing: only the items that start inside.
  void _reset() {
    _lastTapMs.clear();
    _inSatchel
      ..clear()
      ..addAll(_items.where((i) => i.startInSatchel).map((i) => i.id));
  }

  /// Starts a new first visit.
  void reset() {
    _reset();
    lastAddedWrong = false;
    lastAddedId = null;
    readyDeclined = false;
    notifyListeners();
  }

  /// Returning visit: the satchel is already packed correctly.
  void solve() {
    _inSatchel
      ..clear()
      ..addAll(_items.where((i) => _needed.contains(i.id)).map((i) => i.id));
    _syncArtifacts();
    notifyListeners();
  }

  void _changed() {
    if (isCorrect) _syncArtifacts();
    notifyListeners();
  }

  /// The needed things become real satchel items (spell, candle ...).
  void _syncArtifacts() {
    if (!_loaded || !ArtifactsState.instance.loaded) return;
    ArtifactsState.instance.collectAllGathered();
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json =
          jsonDecode(await rootBundle.loadString('assets/data/storeroom.json'))
              as Map<String, dynamic>;
      final step = json['step'].toString();
      _title = json['title'].toString();
      _line = json['line'].toString();
      _hint = json['hint'].toString();
      _needed = {
        for (final s
            in ((json['needed'] as Map<String, dynamic>)[step] as List))
          s.toString(),
      };
      _items = [
        for (final e in (json['items'] as List).cast<Map<String, dynamic>>())
          StoreroomItem(
            id: e['id'].toString(),
            label: e['label'].toString(),
            image: e['image'].toString(),
            startInSatchel: e['start_in_satchel'] == true,
            note: e['note']?.toString() ?? '',
          ),
      ];
      final ready = json['ready'];
      if (ready is Map) {
        readyQuestion = ready['question']?.toString() ?? '';
        readyYes = ready['yes']?.toString() ?? '';
        readyNo = ready['no']?.toString() ?? '';
        readyBookHint = ready['book_hint']?.toString() ?? '';
        readLabel = json['read_label']?.toString() ?? readLabel;
      }
      final pts = json['points'];
      if (pts is Map) {
        pointsNeeded = (pts['needed'] as num?)?.toInt() ?? pointsNeeded;
        pointsUseless = (pts['useless'] as num?)?.toInt() ?? pointsUseless;
      }
      _reset();
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[StoreroomState] could not load storeroom: $e');
    }
  }
}
