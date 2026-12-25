import 'dart:typed_data';
import '../lib/radio/fox_waveform.dart';

void main() {
  for (final sound in FoxSound.values) {
    final wav = FoxWaveform.previewWav(sound);
    final data = ByteData.sublistView(wav);
    if (String.fromCharCodes(wav.take(4)) != 'RIFF' ||
        String.fromCharCodes(wav.skip(8).take(4)) != 'WAVE' ||
        data.getUint32(24, Endian.little) != 32000 ||
        data.getUint32(40, Endian.little) != 320000 ||
        wav.length != 320044 ||
        data.getInt16(wav.length - 2, Endian.little) != 0 ||
        !wav.skip(44).any((b) => b != 0)) {
      throw StateError('Invalid preview for $sound');
    }
    print('${sound.label}: 5 s WAV OK');
  }
}
