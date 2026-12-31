import 'dart:convert';
import 'dart:typed_data';

/// A selectable on-device TTS voice; no inferred gender labels.
class FoxVoiceChoice {
  final String key, label;
  const FoxVoiceChoice(this.key, this.label);

  /// An empty selection means the offline default on Android. Migrate a selected
  /// legacy male/female profile only when the new key has never been saved.
  static String migrateSelection({
    String? selected,
    String? oldProfile,
    String? oldMale,
    String? oldFemale,
  }) {
    if (selected != null) return selected;
    return switch (oldProfile) {
      'male' => oldMale ?? '',
      'female' => oldFemale ?? '',
      _ => '',
    };
  }

  static List<FoxVoiceChoice> fromInstalled(List<Map<String, String>> voices) {
    final result = <String, FoxVoiceChoice>{};
    for (final voice in voices) {
      final name = voice['name'] ?? '';
      final locale = voice['locale'] ?? '';
      if (name.isEmpty ||
          locale.isEmpty ||
          voice['network_required'] == '1' ||
          voice['network_required'] == 'true' ||
          (voice['features'] ?? '').toLowerCase().contains('notinstalled')) {
        continue;
      }
      final key = jsonEncode({
        'name': name,
        'locale': locale,
        if ((voice['identifier'] ?? '').isNotEmpty)
          'identifier': voice['identifier']!,
      });
      result[key] = FoxVoiceChoice(key, '$name ($locale)');
    }
    int rank(FoxVoiceChoice c) {
      final locale = (jsonDecode(c.key) as Map)['locale']
          .toString()
          .toLowerCase();
      return locale == 'en-us'
          ? 0
          : locale.startsWith('en')
          ? 1
          : 2;
    }

    return result.values.toList()..sort((a, b) {
      final r = rank(a).compareTo(rank(b));
      return r != 0 ? r : a.label.compareTo(b.label);
    });
  }

  /// Wrap local preview PCM without dispatching anything to the radio.
  static Uint8List previewWav(Uint8List pcm, {int sampleRate = 32000}) {
    if (pcm.isEmpty || pcm.length.isOdd)
      throw ArgumentError('Invalid voice PCM');
    final header = ByteData(44);
    void tag(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        header.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    header.setUint32(4, 36 + pcm.length, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    header.setUint32(16, 16, Endian.little);
    header.setUint16(20, 1, Endian.little);
    header.setUint16(22, 1, Endian.little);
    header.setUint32(24, sampleRate, Endian.little);
    header.setUint32(28, sampleRate * 2, Endian.little);
    header.setUint16(32, 2, Endian.little);
    header.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    header.setUint32(40, pcm.length, Endian.little);
    final result = Uint8List(44 + pcm.length);
    result.setRange(0, 44, header.buffer.asUint8List());
    result.setRange(44, result.length, pcm);
    return result;
  }
}
