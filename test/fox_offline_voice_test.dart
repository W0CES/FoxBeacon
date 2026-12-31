import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/fox_voice_profiles.dart';

void main() {
  test('voice picker excludes network-only and uninstalled voices', () {
    final choices = FoxVoiceChoice.fromInstalled([
      {'name': 'offline', 'locale': 'en-US', 'network_required': '0'},
      {'name': 'cloud', 'locale': 'en-US', 'network_required': '1'},
      {'name': 'cloud2', 'locale': 'en-US', 'network_required': 'true'},
      {
        'name': 'missing',
        'locale': 'en-US',
        'network_required': '0',
        'features': 'notInstalled',
      },
    ]);
    expect(choices.map((choice) => choice.label), ['offline (en-US)']);
    expect(jsonDecode(choices.single.key)['name'], 'offline');
  });

  test(
    'existing default and installed voice preferences remain compatible',
    () {
      expect(FoxVoiceChoice.migrateSelection(selected: ''), '');
      expect(
        FoxVoiceChoice.migrateSelection(selected: 'saved voice'),
        'saved voice',
      );
    },
  );
}
