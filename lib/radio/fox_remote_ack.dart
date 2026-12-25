import 'dart:typed_data';

import 'fox_remote_parser.dart';
import 'fox_waveform.dart';

/// A bounded, one-shot reply. A busy channel never causes a late reply.
class FoxRemoteAck {
  FoxRemoteAck(this.command, DateTime received)
    : expiresAt = received.add(const Duration(seconds: 15));

  final FoxRemoteCommand command;
  final DateTime expiresAt;
  bool get shutdown => command == FoxRemoteCommand.shutdown;

  bool expired(DateTime now) => !now.isBefore(expiresAt);

  static String message(FoxRemoteCommand command, String spokenCall) =>
      '$spokenCall. ${switch (command) {
        FoxRemoteCommand.resume => 'Beacon activated.',
        FoxRemoteCommand.pause => 'Beacon paused. Awaiting remote command.',
        FoxRemoteCommand.shutdown => 'Beacon shutting down.',
      }}';

  /// Keep replies short, add key-up/tail silence, and match beacon voice gain.
  static Uint8List preparePcm(Uint8List voice) {
    const pad = FoxWaveform.sampleRate ~/ 4 * 2;
    const maxBytes = 12 * FoxWaveform.sampleRate * 2;
    if (voice.length + 2 * pad > maxBytes) {
      throw ArgumentError(
        'Voice acknowledgment too long. Increase speech rate.',
      );
    }
    final leveled = FoxWaveform.levelVoice(voice);
    return Uint8List(leveled.length + 2 * pad)
      ..setRange(pad, pad + leveled.length, leveled);
  }

  static int seconds(Uint8List pcm) =>
      (pcm.length / (FoxWaveform.sampleRate * 2)).ceil();

  bool fits(DateTime now, DateTime? shutdownAt, Uint8List pcm) =>
      !expired(now) &&
      (shutdownAt == null ||
          !now.add(Duration(seconds: seconds(pcm) + 3)).isAfter(shutdownAt));
}
