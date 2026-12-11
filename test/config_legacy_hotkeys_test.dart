import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/models/models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('loads preferences that include a retired hotkey action', () {
    final config = Config.compatibleFromJson({
      'themeProps': <String, Object?>{},
      'overrideDns': true,
      'hotKeyActions': [
        {'action': 'delayTest', 'key': 1},
        {
          'action': 'proxy',
          'key': 2,
          'modifiers': ['shift'],
        },
      ],
    });

    expect(config.overrideDns, isTrue);
    expect(config.hotKeyActions, [
      const HotKeyAction(
        action: HotAction.proxy,
        key: 2,
        modifiers: {KeyboardModifier.shift},
      ),
    ]);
  });

  test('preserves the selected profile when legacy IDs are integers', () {
    final config = Config.compatibleFromJson({
      'themeProps': <String, Object?>{},
      'currentProfileId': 42,
      'profiles': [
        {'id': 42, 'autoUpdateDuration': 3600000000},
      ],
    });

    expect(config.currentProfileId, '42');
    expect(config.currentProfile?.id, '42');
  });
}
