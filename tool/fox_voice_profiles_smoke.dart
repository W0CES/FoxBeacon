import 'dart:typed_data';
import '../lib/radio/fox_voice_profiles.dart';

void check(bool ok, String msg) {
  if (!ok) throw StateError(msg);
}

void main() {
  final choices = FoxVoiceChoice.fromInstalled([
    {'name': 'voice-a', 'locale': 'en-US', 'network_required': '0'},
    {'name': 'voice-a', 'locale': 'en-US', 'network_required': '0'},
    {'name': 'voice-b', 'locale': 'en-US', 'network_required': '0'},
    {'name': 'network', 'locale': 'en-US', 'network_required': '1'},
    {'name': 'download', 'locale': 'en-US', 'features': 'notInstalled'},
    {'name': 'voice-c', 'locale': 'fr-FR', 'network_required': '0'},
  ]);
  check(
    choices.length == 3,
    'Duplicate, network or missing-data voice included',
  );
  check(choices.first.label == 'voice-a (en-US)', 'Unexpected voice order');
  check(
    FoxVoiceChoice.migrateSelection(
          oldProfile: 'male',
          oldMale: choices.first.key,
        ) ==
        choices.first.key,
    'Male profile migration failed',
  );
  check(
    FoxVoiceChoice.migrateSelection(
          oldProfile: 'female',
          oldFemale: choices[1].key,
        ) ==
        choices[1].key,
    'Female profile migration failed',
  );
  check(
    FoxVoiceChoice.migrateSelection(
      selected: '',
      oldProfile: 'male',
      oldMale: choices.first.key,
    ).isEmpty,
    'Explicit System default overridden',
  );
  check(
    FoxVoiceChoice.migrateSelection().isEmpty,
    'Fresh installation must default to system voice',
  );
  final pcm = Uint8List.fromList([1, 0, 2, 0, 3, 0]);
  final wav = FoxVoiceChoice.previewWav(pcm);
  check(String.fromCharCodes(wav.take(4)) == 'RIFF', 'Missing WAV header');
  check(
    ByteData.sublistView(wav).getUint32(24, Endian.little) == 32000,
    'Unexpected sample rate',
  );
  check(
    ByteData.sublistView(wav).getUint32(40, Endian.little) == pcm.length,
    'Unexpected PCM size',
  );
  check(wav.sublist(44).join(',') == pcm.join(','), 'Modified PCM');
  print('Voice catalog filtering, profile identity and preview WAV passed.');
}
