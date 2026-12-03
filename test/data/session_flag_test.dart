// The "game is open" mark: set by Play/Continue, taken off by the exit door
// and by the last scene.
import 'package:flutter_test/flutter_test.dart';
import 'package:hex_and_herb/data/session_flag.dart';
import 'package:hex_and_herb/main.dart' show leaveGame;
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('closed by default, open after open(), closed after close()', () async {
    expect(await SessionFlag.isOpen(), isFalse);
    await SessionFlag.open();
    expect(await SessionFlag.isOpen(), isTrue);
    await SessionFlag.close();
    expect(await SessionFlag.isOpen(), isFalse);
  });

  test('the exit door takes the open mark off', () async {
    await SessionFlag.open();
    await leaveGame(keepProgress: true);
    expect(await SessionFlag.isOpen(), isFalse);
  });
}
