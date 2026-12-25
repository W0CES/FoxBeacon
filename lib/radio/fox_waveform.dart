/*
FoxTX prototype, added to HTCommander (Apache-2.0).
Uses the existing HTCommander Morse engine and radio audio pipeline.
*/
import 'dart:math' as math;
import 'dart:typed_data';

import 'morse_code_engine.dart';

enum FoxSound {
  hiLo('Two-tone siren'),
  wail('Wail'),
  yelp('Yelp'),
  warble('Warble'),
  chirp('Bird chirp'),
  pulses('Pulse beacon'),
  steady('Steady tone'),
  random('Random per transmission'),
  mix('Random mix');

  const FoxSound(this.label);
  final String label;
}

class FoxWaveform {
  static const sampleRate = 32000;
  static const _sounds = [
    FoxSound.hiLo,
    FoxSound.wail,
    FoxSound.yelp,
    FoxSound.warble,
    FoxSound.chirp,
    FoxSound.pulses,
    FoxSound.steady,
  ];

  /// Five seconds of the selected tone, as a local-playback WAV. No station
  /// ID is present; this data must not be sent to the radio transport.
  static Uint8List previewWav(FoxSound sound) {
    final full = generate(callsign: 'N0CALL', seconds: 15, sound: sound);
    const samples = sampleRate * 5;
    const length = samples * 2;
    final wav = ByteData(44 + length);
    final pcm = ByteData.sublistView(full);
    void tag(int offset, String value) {
      for (var i = 0; i < value.length; i++) {
        wav.setUint8(offset + i, value.codeUnitAt(i));
      }
    }

    tag(0, 'RIFF');
    wav.setUint32(4, 36 + length, Endian.little);
    tag(8, 'WAVE');
    tag(12, 'fmt ');
    wav.setUint32(16, 16, Endian.little);
    wav.setUint16(20, 1, Endian.little);
    wav.setUint16(22, 1, Endian.little);
    wav.setUint32(24, sampleRate, Endian.little);
    wav.setUint32(28, sampleRate * 2, Endian.little);
    wav.setUint16(32, 2, Endian.little);
    wav.setUint16(34, 16, Endian.little);
    tag(36, 'data');
    wav.setUint32(40, length, Endian.little);
    for (var i = 0; i < samples; i++) {
      final fade = math.min(1.0, (samples - 1 - i) / 160);
      wav.setInt16(
        44 + i * 2,
        (pcm.getInt16(i * 2, Endian.little) * fade).round(),
        Endian.little,
      );
    }
    return wav.buffer.asUint8List();
  }

  /// Raise spoken ID/announcement level independently of the beacon tones.
  /// Limit amplification for quiet voices and retain headroom for the radio.
  static Uint8List levelVoice(Uint8List pcm) {
    if (pcm.isEmpty || pcm.length.isOdd) {
      throw ArgumentError('Invalid synthesized voice audio.');
    }
    final voice = ByteData.sublistView(pcm);
    var peak = 0;
    for (var i = 0; i < pcm.length; i += 2) {
      peak = math.max(peak, voice.getInt16(i, Endian.little).abs());
    }
    if (peak < 100) throw ArgumentError('Synthesized voice audio is silent.');
    const targetPeak = 21000;
    const maxGain = 4.0;
    final gain = math.min(maxGain, targetPeak / peak);
    final result = ByteData(pcm.length);
    for (var i = 0; i < pcm.length; i += 2) {
      result.setInt16(
        i,
        (voice.getInt16(i, Endian.little) * gain).round(),
        Endian.little,
      );
    }
    return result.buffer.asUint8List();
  }

  /// Exactly [seconds] of signed little-endian PCM, including station ID.
  /// The transmitter receives a single precomputed, bounded audio job.
  static Uint8List generate({
    required String callsign,
    required int seconds,
    required FoxSound sound,
    int wpm = 15,
    int pitch = 800,
    math.Random? random,
    Uint8List? voicePcm,
    bool includeCw = true,
  }) {
    final call = callsign.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,7}$').hasMatch(call) ||
        !RegExp(r'[0-9]').hasMatch(call)) {
      throw ArgumentError(
        'Enter a valid station callsign (letters and digits).',
      );
    }
    if (seconds < 5 ||
        seconds > 45 ||
        wpm < 10 ||
        wpm > 20 ||
        pitch < 400 ||
        pitch > 1200) {
      throw ArgumentError('TX: 5–45 seconds; CW: 10–20 WPM, 400–1200 Hz.');
    }
    if (!includeCw && (voicePcm == null || voicePcm.isEmpty)) {
      throw ArgumentError('A station ID is required.');
    }
    if (voicePcm != null && (voicePcm.isEmpty || voicePcm.length.isOdd)) {
      throw ArgumentError('Invalid synthesized voice audio.');
    }
    final cw = includeCw
        ? MorseCodeEngine.generateMorsePcm(call, frequency: pitch, wpm: wpm)
        : Uint8List(0);
    final total = seconds * sampleRate;
    const lead = sampleRate ~/ 4;
    const gap = sampleRate ~/ 3;
    final voiceSamples = (voicePcm?.length ?? 0) ~/ 2;
    final idGap = voiceSamples > 0 && includeCw ? gap : 0;
    final idStart = total - cw.length - voiceSamples - idGap - lead;
    if (idStart < lead + gap) {
      throw ArgumentError(
        'TX time is too short for the complete ID. Increase TX seconds or shorten the message.',
      );
    }
    final out = ByteData(total * 2);
    final rng = random ?? math.Random();
    FoxSound active = sound == FoxSound.random || sound == FoxSound.mix
        ? _sounds[rng.nextInt(_sounds.length)]
        : sound;
    var phase = 0.0;
    var segmentStart = 0;
    for (var i = lead; i < idStart - gap; i++) {
      final offset = i - lead;
      if (sound == FoxSound.mix &&
          offset > 0 &&
          offset % (sampleRate * 3) == 0) {
        active = _sounds[rng.nextInt(_sounds.length)];
        segmentStart = offset;
      }
      final t = (offset - segmentStart) / sampleRate;
      final freq = switch (active) {
        FoxSound.hiLo => (t * 2).floor().isEven ? 700.0 : 1500.0,
        FoxSound.wail => 1100 + 500 * math.sin(2 * math.pi * t / 3),
        FoxSound.yelp => 1100 + 500 * math.sin(2 * math.pi * t * 3),
        FoxSound.warble => (t * 12).floor().isEven ? 850.0 : 1450.0,
        FoxSound.chirp => 650 + 1500 * ((t % 0.5) / 0.5),
        FoxSound.pulses => 1100.0,
        _ => 1000.0,
      };
      phase = (phase + 2 * math.pi * freq / sampleRate) % (2 * math.pi);
      final gate = active == FoxSound.pulses
          ? (t % 0.5 < 0.25 ? 1.0 : 0.0)
          : active == FoxSound.chirp
          ? (t % 0.5 < 0.32 ? 1.0 : 0.0)
          : 1.0;
      final ramp = math.min(
        1.0,
        math.min((i - lead) / 160, (idStart - gap - i) / 160),
      );
      out.setInt16(
        i * 2,
        (math.sin(phase) * gate * ramp * 13000).round(),
        Endian.little,
      );
    }
    if (voicePcm != null) {
      final voice = levelVoice(voicePcm);
      out.buffer.asUint8List().setRange(
        idStart * 2,
        (idStart + voiceSamples) * 2,
        voice,
      );
    }
    final cwStart = idStart + voiceSamples + idGap;
    for (var i = 0; i < cw.length; i++) {
      out.setInt16((cwStart + i) * 2, (cw[i] - 128) * 100, Endian.little);
    }
    return out.buffer.asUint8List();
  }
}
