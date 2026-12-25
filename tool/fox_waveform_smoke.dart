import 'dart:typed_data';
import 'dart:math';
import '../lib/radio/fox_waveform.dart';

void main() {
  for (final sound in FoxSound.values) {
    final pcm = FoxWaveform.generate(
      callsign: 'W0CES',
      seconds: 30,
      sound: sound,
      random: Random(123),
    );
    if (pcm.length != 30 * 32000 * 2) throw StateError('Wrong duration');
    final view = ByteData.sublistView(pcm);
    int peak = 0;
    for (int i = 0; i < pcm.length; i += 2) {
      peak = max(peak, view.getInt16(i, Endian.little).abs());
    }
    if (peak < 1000 || peak > 14000)
      throw StateError('Unexpected amplitude: $peak');
    print('${sound.label}: 30 seconds; peak $peak OK');
  }
  for (final seconds in [0, 60]) {
    try {
      FoxWaveform.generate(
        callsign: 'W0CES',
        seconds: seconds,
        sound: FoxSound.hiLo,
      );
      throw StateError('Invalid duration accepted');
    } on ArgumentError {}
  }
  try {
    FoxWaveform.generate(callsign: '', seconds: 30, sound: FoxSound.hiLo);
    throw StateError('Empty call accepted');
  } on ArgumentError {}
  print('Input validation OK');
  // Synthetic stand-in for Android TTS: a two-second signed PCM voice clip.
  final speech = ByteData(2 * 32000 * 2);
  for (var i = 0; i < 64000; i++) {
    speech.setInt16(i * 2, i.isEven ? 8000 : -8000, Endian.little);
  }
  for (final includeCw in [false, true]) {
    final pcm = FoxWaveform.generate(
      callsign: 'W0CES',
      seconds: 30,
      sound: FoxSound.hiLo,
      voicePcm: speech.buffer.asUint8List(),
      includeCw: includeCw,
    );
    if (pcm.length != 30 * 32000 * 2)
      throw StateError('Voice changed TX duration');
    final view = ByteData.sublistView(pcm);
    final voiceStart = includeCw ? null : (30 * 32000 - 64000 - 8000) * 2;
    if (voiceStart != null &&
        view.getInt16(voiceStart, Endian.little) != 13000) {
      throw StateError('Voice PCM was not included at expected offset');
    }
    print(
      includeCw ? 'Voice + CW duration OK' : 'Voice-only duration and PCM OK',
    );
  }
  try {
    FoxWaveform.generate(
      callsign: 'W0CES',
      seconds: 5,
      sound: FoxSound.hiLo,
      voicePcm: Uint8List(10 * 32000 * 2),
      includeCw: false,
    );
    throw StateError('Oversized announcement accepted');
  } on ArgumentError {}
  try {
    FoxWaveform.generate(
      callsign: 'W0CES',
      seconds: 30,
      sound: FoxSound.hiLo,
      includeCw: false,
    );
    throw StateError('Missing station ID accepted');
  } on ArgumentError {}
  print('Voice input validation OK');
}
