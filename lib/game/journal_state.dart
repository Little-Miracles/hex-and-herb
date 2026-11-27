import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'rope_round.dart';
import 'yaga_kitchen.dart';

/// One possible journal entry (from `assets/data/journal.json`).
class JournalEntryDef {
  const JournalEntryDef({
    required this.id,
    required this.text,
    required this.points,
    this.doneText,
    this.awardText,
  });

  final String id;

  /// Shown while the entry is an open task (or always, when [doneText] is null).
  final String text;

  /// Shown once the task is done, when it differs from [text].
  final String? doneText;

  /// What the floating "+N · text" says when the task is done, when it
  /// differs from [text].
  final String? awardText;

  /// Points by attempt: index 0 is the first try, 1 the second, and the last
  /// value counts for every later try. Never negative.
  final List<int> points;

  int pointsFor(int attempt) {
    if (points.isEmpty) return 0;
    final index = (attempt < 1 ? 1 : attempt) - 1;
    final value = points[index < points.length ? index : points.length - 1];
    return value < 0 ? 0 : value;
  }
}

/// An entry that is in the player's journal.
class JournalEntry {
  JournalEntry(this.def,
      {this.done = false, this.points = 0, this.penalty = false});

  final JournalEntryDef def;
  bool done;

  /// True for an event that took points away (also when the score was
  /// already 0 and nothing was really taken).
  final bool penalty;

  /// Points this entry earned (0 while it is an open task).
  int points;

  String get text => done ? (def.doneText ?? def.text) : def.text;
}

/// What an award announces.
enum AwardKind { points, newTask, taskDone }

/// "+10" floating near the book button. [points] is what really changed the
/// score; a negative value is points taken away. [shown] is what the player
/// is told: normally the same number; a ledger that stops at 0 (the tests'
/// fakes) may show the full penalty while taking less. [text] is the reason
/// the event was recorded with. The old two-argument form still works.
@immutable
class PointsAward {
  const PointsAward(this.serial, this.points,
      {this.text = '', this.kind = AwardKind.points, int? shown})
      : shown = shown ?? points;
  final int serial;
  final int points;
  final int shown;
  final String text;
  final AwardKind kind;
}

/// A task that was just completed (the banner listens to this).
@immutable
class TaskDone {
  const TaskDone(this.serial, this.id, this.text);
  final int serial;
  final String id;
  final String text;
}

/// The journal on the Tonight page: entries appear as the player progresses,
/// each at most once. The score goes up and down (every mistake costs, and
/// may take it below 0). Saved locally.
class JournalState extends ChangeNotifier
    implements PointsLedger, KitchenLedger {
  JournalState();

  /// For tests and tools.
  JournalState.fromDefs(List<JournalEntryDef> defs, {String scoreLabel = ''})
      : _defs = {for (final d in defs) d.id: d},
        _scoreLabel = scoreLabel,
        _persist = false,
        _loaded = true;

  static final JournalState instance = JournalState();

  /// Saved journal and score (cleared in debug builds on every start).
  static const String prefsKey = 'journal_progress';

  Map<String, JournalEntryDef> _defs = {};
  final List<JournalEntry> _entries = [];
  String _scoreLabel = '';
  int _score = 0;
  int _serial = 0;
  bool _loaded = false;
  bool _persist = true;

  /// Set whenever points are earned; the book button shows a floating "+N".
  final ValueNotifier<PointsAward?> lastAward =
      ValueNotifier<PointsAward?>(null);

  /// Set whenever a task is completed (also a task worth 0 points). Plain
  /// events that were never an open task do not set it.
  final ValueNotifier<TaskDone?> lastCompleted = ValueNotifier<TaskDone?>(null);

  String _completedPrefix = 'Task completed:';
  String _newTaskPrefix = 'New task:';

  /// "Task completed:" and "New task:" from `journal.json`.
  String get taskCompletedPrefix => _completedPrefix;
  String get newTaskPrefix => _newTaskPrefix;

  bool get loaded => _loaded;
  String get scoreLabel => _scoreLabel;
  @override
  int get score => _score;
  List<JournalEntry> get entries => List.unmodifiable(_entries);

  JournalEntry? entry(String id) {
    for (final e in _entries) {
      if (e.def.id == id) return e;
    }
    return null;
  }

  bool has(String id) => entry(id) != null;

  /// Adds [id] as an open task (no points). False if it is already there.
  /// With [announce] the book shows a floating "+" (a [PointsAward] of 0).
  bool open(String id, {bool announce = false}) {
    final def = _defs[id];
    if (def == null || has(id)) return false;
    _entries.add(JournalEntry(def));
    _changed();
    if (announce) {
      lastAward.value =
          PointsAward(++_serial, 0, text: def.text, kind: AwardKind.newTask);
    }
    return true;
  }

  /// Adds [id] as done, or turns its open task into done, and awards the
  /// points for [attempt]. False if it was already done.
  bool complete(String id, {int attempt = 1}) {
    final def = _defs[id];
    if (def == null) return false;
    var e = entry(id);
    if (e != null && e.done) return false;
    // Only an entry that was an open task counts as a completed task; plain
    // events (walked through the forest) get no banner.
    final wasTask = e != null || def.doneText != null;
    if (e == null) {
      e = JournalEntry(def);
      _entries.add(e);
    }
    final earned = def.pointsFor(attempt);
    e.done = true;
    e.points = earned;
    _score += earned;
    _changed();
    if (earned > 0) {
      lastAward.value = PointsAward(++_serial, earned,
          text: def.awardText ?? def.text, kind: AwardKind.taskDone);
    }
    if (wasTask) lastCompleted.value = TaskDone(++_serial, id, def.text);
    return true;
  }

  /// Writes one game event as a done entry (the one place for events that
  /// have no entry in journal.json). [points] > 0 earns, < 0 takes away; the
  /// score may go below 0 (every mistake costs, 14 Nov).
  /// An id that is in journal.json completes that entry with its own points.
  /// False if the id is already done.
  @override
  bool record(String id, {required String text, required int points}) {
    if (_defs.containsKey(id)) return complete(id);
    if (has(id)) return false;
    final earned = points;
    final def =
        JournalEntryDef(id: id, text: text, points: [points < 0 ? 0 : points]);
    _defs[id] = def;
    _entries.add(
        JournalEntry(def, done: true, points: earned, penalty: points < 0));
    _score += earned;
    _changed();
    // The number shown is the one recorded (the score may go below 0).
    if (points != 0) {
      lastAward.value =
          PointsAward(++_serial, earned, text: text, shown: points);
    }
    return true;
  }

  /// Takes [amount] points away; the score may go below 0 (every mistake
  /// costs, 14 Nov). Returns the points taken and shows a floating "-N".
  @override
  int deduct(int amount, {String reason = ''}) {
    if (amount <= 0) return 0;
    final taken = amount;
    _score -= taken;
    _changed();
    lastAward.value = PointsAward(++_serial, -taken, text: reason);
    return taken;
  }

  /// Adds [amount] stars without a journal line (a prize in a small game).
  /// Shows a floating "+N". Returns the stars added.
  @override
  int award(int amount, {String reason = ''}) {
    if (amount <= 0) return 0;
    _score += amount;
    _changed();
    lastAward.value = PointsAward(++_serial, amount, text: reason);
    return amount;
  }

  /// Pays [amount] stars for something the player chose (a card): a spend,
  /// not a mistake. The score never goes below 0; returns the stars paid.
  int spend(int amount, {String reason = ''}) {
    if (amount <= 0) return 0;
    final paid = amount > _score ? (_score < 0 ? 0 : _score) : amount;
    if (paid == 0) return 0;
    _score -= paid;
    _changed();
    lastAward.value = PointsAward(++_serial, -paid, text: reason);
    return paid;
  }

  /// Forgets everything (Play again): entries, score and notifiers. A saved
  /// journal is removed and the data file is read again.
  Future<void> reset() async {
    _entries.clear();
    _score = 0;
    lastAward.value = null;
    lastCompleted.value = null;
    if (_persist) {
      _defs = {};
      _loaded = false;
      try {
        final prefs = await SharedPreferences.getInstance();
        await prefs.remove(prefsKey);
      } catch (_) {/* best effort */}
      await load();
    }
    notifyListeners();
  }

  void _changed() {
    notifyListeners();
    _save();
  }

  Future<void> load() async {
    if (_loaded) return;
    try {
      final json =
          jsonDecode(await rootBundle.loadString('assets/data/journal.json'))
              as Map<String, dynamic>;
      _scoreLabel = json['score_label'].toString();
      _completedPrefix =
          json['task_completed_prefix']?.toString() ?? _completedPrefix;
      _newTaskPrefix = json['new_task_prefix']?.toString() ?? _newTaskPrefix;
      _defs = {
        for (final e in (json['entries'] as List).cast<Map<String, dynamic>>())
          e['id'].toString(): JournalEntryDef(
            id: e['id'].toString(),
            text: e['text'].toString(),
            doneText: e['done_text']?.toString(),
            awardText: e['award_text']?.toString(),
            points: [for (final p in e['points'] as List) (p as num).toInt()],
          ),
      };
      await _restore();
      _loaded = true;
      notifyListeners();
    } catch (e) {
      debugPrint('[JournalState] could not load the journal: $e');
    }
  }

  Future<void> _restore() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      final raw = prefs.getString(prefsKey);
      if (raw == null) return;
      final saved = jsonDecode(raw) as Map<String, dynamic>;
      for (final e in (saved['entries'] as List).cast<Map<String, dynamic>>()) {
        final id = e['id'].toString();
        // A game event (see [record]) is saved with its own text.
        if (_defs[id] == null && e['text'] != null) {
          _defs[id] = JournalEntryDef(
              id: id, text: e['text'].toString(), points: const [0]);
        }
        final def = _defs[id];
        if (def == null || has(def.id)) continue;
        _entries.add(JournalEntry(def,
            done: e['done'] == true,
            points: (e['points'] as num).toInt(),
            penalty: e['penalty'] == true));
      }
      _score = (saved['score'] as num).toInt();
    } catch (_) {/* best effort */}
  }

  Future<void> _save() async {
    if (!_persist) return;
    try {
      final prefs = await SharedPreferences.getInstance();
      await prefs.setString(
        prefsKey,
        jsonEncode({
          'score': _score,
          'entries': [
            for (final e in _entries)
              {
                'id': e.def.id,
                'done': e.done,
                'points': e.points,
                'penalty': e.penalty,
                'text': e.def.text,
              },
          ],
        }),
      );
    } catch (_) {/* best effort */}
  }
}
