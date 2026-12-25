import 'dart:typed_data';

import '../lib/radio/fox_remote_ack.dart';
import '../lib/radio/fox_remote_parser.dart';
import '../lib/radio/fox_waveform.dart';

void check(bool value, String description) {
  if (!value) throw StateError(description);
  print('PASS: $description');
}

void main() {
  final now = DateTime.utc(2026, 12, 25);
  const spoken = 'W zero C E S';
  final phrases = {
    FoxRemoteCommand.resume: '$spoken. Beacon activated.',
    FoxRemoteCommand.pause: '$spoken. Beacon paused. Awaiting remote command.',
    FoxRemoteCommand.shutdown: '$spoken. Beacon shutting down.',
  };
  for (final entry in phrases.entries) {
    check(
      FoxRemoteAck.message(entry.key, spoken) == entry.value,
      '${entry.key.name} phrase',
    );
    final ack = FoxRemoteAck(entry.key, now);
    check(
      ack.shutdown == (entry.key == FoxRemoteCommand.shutdown),
      'Only shutdown is final (${entry.key.name})',
    );
    check(
      !ack.expired(now.add(const Duration(seconds: 14))),
      'Reply still eligible before expiry',
    );
    check(
      ack.expired(now.add(const Duration(seconds: 15))),
      'Reply expires at 15 seconds',
    );
  }
  const sampleRate = FoxWaveform.sampleRate;
  final voice = ByteData(sampleRate * 2);
  for (var i = 0; i < voice.lengthInBytes; i += 2) {
    voice.setInt16(i, i % 4 == 0 ? 12000 : -12000, Endian.little);
  }
  final pcm = FoxRemoteAck.preparePcm(voice.buffer.asUint8List());
  const pad = sampleRate ~/ 4 * 2;
  check(
    pcm.length == voice.lengthInBytes + pad * 2,
    'Quarter-second lead and tail',
  );
  check(
    pcm.take(pad).every((v) => v == 0) &&
        pcm.skip(pcm.length - pad).every((v) => v == 0),
    'Silent lead and tail',
  );
  check(
    ByteData.sublistView(pcm).getInt16(pad, Endian.little) == 21000,
    'Voice gain matches ID',
  );
  final reply = FoxRemoteAck(FoxRemoteCommand.shutdown, now);
  check(FoxRemoteAck.seconds(pcm) == 2, 'Reply duration rounds up');
  check(reply.fits(now, null, pcm), 'Continuous hunt permits reply');
  check(
    !reply.fits(now, now.add(const Duration(seconds: 4)), pcm),
    'Skip reply too close to scheduled shutdown',
  );
  check(
    reply.fits(now, now.add(const Duration(seconds: 5)), pcm),
    'Reply fits shutdown with guard',
  );
  check(
    !reply.fits(now.add(const Duration(seconds: 15)), null, pcm),
    'Expired reply cannot transmit',
  );
  for (final invalid in [
    Uint8List(0),
    Uint8List(3),
    Uint8List(20),
    Uint8List(sampleRate * 2 * 12),
  ]) {
    var rejected = false;
    try {
      FoxRemoteAck.preparePcm(invalid);
    } on ArgumentError {
      rejected = true;
    }
    check(
      rejected,
      'Reject invalid, silent or excessive PCM (${invalid.length} bytes)',
    );
  }
}
