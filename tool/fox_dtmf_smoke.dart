import 'dart:math' as math;
import 'dart:typed_data';
import '../lib/radio/fox_dtmf_decoder.dart';

const rate = 32000;
final rng = math.Random(123);

Uint8List tones(
  String keys, {
  double amplitude = 2500,
  double noise = 0,
  double drift = 0,
  int ms = 150,
  int gap = 80,
}) {
  final list = <int>[];
  const rows = [697, 770, 852, 941];
  const cols = [1209, 1336, 1477, 1633];
  const layout = '123A456B789C*0#D';
  void sample(double x) {
    final s = x.round().clamp(-32768, 32767);
    list.add(s & 255);
    list.add((s >> 8) & 255);
  }

  for (final key in keys.split('')) {
    final p = layout.indexOf(key);
    for (var i = 0; i < ms * 32; i++) {
      sample(
        amplitude *
                (math.sin(2 * math.pi * rows[p ~/ 4] * (1 + drift) * i / rate) +
                    math.sin(
                      2 * math.pi * cols[p % 4] * (1 - drift) * i / rate,
                    )) +
            noise * (rng.nextDouble() * 2 - 1),
      );
    }
    for (var i = 0; i < gap * 32; i++) {
      sample(noise * (rng.nextDouble() * 2 - 1));
    }
  }
  return Uint8List.fromList(list);
}

String decode(Uint8List pcm) {
  final decoder = FoxDtmfDecoder();
  final output = <String>[];
  // Uneven packets, including odd byte boundaries.
  for (var i = 0; i < pcm.length;) {
    final n = math.min(pcm.length - i, 1 + rng.nextInt(1100));
    output.addAll(decoder.addPcm(pcm, offset: i, length: n));
    i += n;
  }
  return output.join();
}

void check(String msg, String expected, Uint8List input) {
  final actual = decode(input);
  if (actual != expected)
    throw StateError('$msg: expected $expected, got $actual');
  print('$msg: PASS');
}

void main() {
  const all = '123A456B789C*0#D';
  check('All 16 DTMF keys', all, tones(all));
  check('Repeated keys and hold', '112233', tones('112233', ms: 350));
  check('Quiet input', '123*0#', tones('123*0#', amplitude: 250));
  check(
    'Noise and simulated frequency drift',
    '123*0#',
    tones('123*0#', amplitude: 2200, noise: 1300, drift: 0.012),
  );
  check('Short bursts rejected', '', tones('1', ms: 10));
  check('Silence', '', Uint8List(rate * 2));
  final single = ByteData(rate * 2);
  for (var i = 0; i < rate; i++) {
    single.setInt16(
      i * 2,
      (5000 * math.sin(2 * math.pi * 697 * i / rate)).round(),
      Endian.little,
    );
  }
  check('Single tone rejected', '', single.buffer.asUint8List());
  final random = ByteData(rate * 2);
  for (var i = 0; i < rate; i++) {
    random.setInt16(i * 2, rng.nextInt(12000) - 6000, Endian.little);
  }
  check('Random noise rejected', '', random.buffer.asUint8List());
  final decoder = FoxDtmfDecoder();
  if (decoder.addPcm(tones('1', gap: 0)).join() != '1')
    throw StateError('First burst');
  decoder.reset();
  if (decoder.addPcm(tones('1', gap: 0)).join() != '1')
    throw StateError('Reset did not release held digit');
  print('Receive boundary reset: PASS');
}
