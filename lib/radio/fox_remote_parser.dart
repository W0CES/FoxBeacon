/// Exact, bounded DTMF command framing. A code is a convenience against
/// accidental operation, not authentication: anyone hearing it can replay it.
enum FoxRemoteCommand { resume, pause, shutdown }

class FoxRemoteParser {
  FoxRemoteParser(this.code) {
    if (!validCode(code)) throw ArgumentError('Use a 4-8 digit access code.');
  }

  final String code;
  static bool validCode(String code) => RegExp(r'^[0-9]{4,8}$').hasMatch(code);
  final Stopwatch _clock = Stopwatch()..start();
  String _buffer = '';
  int? _last;
  static const gapMs = 5000;

  /// A partial valid frame holds off scheduled TX until completed or expired.
  bool get hasPendingFrame =>
      _last != null && _clock.elapsedMilliseconds - _last! <= gapMs;

  void reset() {
    _buffer = '';
    _last = null;
  }

  FoxRemoteCommand? add(String digit, {int? atMs}) {
    final now = atMs ?? _clock.elapsedMilliseconds;
    if (_last != null && (now < _last! || now - _last! > gapMs)) reset();
    if (digit.length != 1) {
      reset();
      return null;
    }
    final valid = {
      '*$code*1#': FoxRemoteCommand.resume,
      '*$code*2#': FoxRemoteCommand.pause,
      '*$code*0#': FoxRemoteCommand.shutdown,
    };
    final next = _buffer + digit;
    final action = valid[next];
    if (action != null) {
      reset();
      return action;
    }
    if (valid.keys.any((frame) => frame.startsWith(next))) {
      _buffer = next;
      _last = now;
    } else {
      reset();
      // A new star can resynchronize, never a suffix of an old command.
      if (digit == '*') {
        _buffer = '*';
        _last = now;
      }
    }
    return null;
  }
}
