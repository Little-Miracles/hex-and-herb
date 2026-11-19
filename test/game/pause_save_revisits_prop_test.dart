import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/progress_reset.dart';
import 'package:hex_and_herb/game/pause_controller.dart';
import 'package:hex_and_herb/game/place_store.dart';
import 'package:hex_and_herb/game/visit_store.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../helpers/prop_test.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // Feature: pause-save-revisits, Property 1: lines come in order and never
  // repeat twice in a row.
  propTest('P1 the chosen line index never repeats and stays in the list', (r) {
    final g = Gen(r);
    final length = g.intInRange(2, 8);
    var n = g.intInRange(1, 5);
    int? previous;
    final visits = g.intInRange(1, 40);
    for (var i = 0; i < visits; i++) {
      final index = VisitStore.lineIndex(n, length);
      expect(index, inInclusiveRange(0, length - 1));
      if (previous != null) expect(index, isNot(previous));
      previous = index;
      n++;
    }
    expect(VisitStore.lineIndex(3, 0), -1);
  });

  // Feature: pause-save-revisits, Property 2: while paused the remaining time
  // of a game timer never goes down; it only goes down while running.
  propTest('P2 remaining time never drops while paused', (r) {
    final g = Gen(r);
    var now = 0;
    final total = g.intInRange(1000, 60000);
    final c = PauseCountdown(total, () => now);
    var last = c.remainingMs;
    final steps = g.intInRange(1, 60);
    for (var i = 0; i < steps; i++) {
      final action = g.intInRange(0, 2);
      if (action == 0) {
        c.pause();
      } else if (action == 1) {
        c.resume();
      }
      final wasPaused = c.paused;
      now += g.intInRange(0, 5000);
      final left = c.remainingMs;
      if (wasPaused) {
        expect(left, last, reason: 'paused: time must stand still');
      } else {
        expect(left, lessThanOrEqualTo(last));
      }
      expect(left, greaterThanOrEqualTo(0));
      last = left;
    }
  });

  // Feature: pause-save-revisits, Property 3: a saved place loads back the
  // same; Play again leaves it empty.
  propTest('P3 save then load returns the same place; reset empties it',
      (r) async {
    final g = Gen(r);
    SharedPreferences.setMockInitialValues({});
    final store = PlaceStore.instance..forgetForTesting();
    await store.load();
    final route = g.pick(PlaceStore.routes.toList());
    final args = <String, Object?>{
      if (g.boolean()) 'startAtRopes': g.boolean(),
      if (g.boolean()) 'skipGreeting': g.boolean(),
    };
    store.save(route, args);
    await Future<void>.delayed(Duration.zero);

    store.forgetForTesting();
    await store.load();
    expect(store.place?.route, route);
    expect(store.place?.args, args);

    await resetAll();
    expect(store.place, isNull);
    store.forgetForTesting();
    await store.load();
    expect(store.place, isNull);
  });

  test('an unknown route is never saved', () async {
    SharedPreferences.setMockInitialValues({});
    final store = PlaceStore.instance..forgetForTesting();
    await store.load();
    store.save('/title');
    expect(store.place, isNull);
    expect(Place.decode('{"route":"/nope"}'), isNull);
  });

  test('visit counters count, persist and reset', () async {
    SharedPreferences.setMockInitialValues({});
    final v = VisitStore.instance..forgetForTesting();
    expect(v.bump(VisitStore.yagaHutVisits), 0); // inert before load
    await v.load();
    expect(v.bump(VisitStore.yagaHutVisits), 1);
    expect(v.bump(VisitStore.yagaHutVisits), 2);
    await Future<void>.delayed(Duration.zero);
    v.forgetForTesting();
    await v.load();
    expect(v.count(VisitStore.yagaHutVisits), 2);
    await resetAll();
    expect(v.count(VisitStore.yagaHutVisits), 0);
  });
}
