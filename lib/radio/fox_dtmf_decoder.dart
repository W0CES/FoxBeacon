import 'dart:math' as math;
import 'dart:typed_data';

/// Streaming receive-only DTMF recognizer for signed, little-endian PCM16.
/// Diagnostic thresholds are provisional until tested over real radio audio.
class FoxDtmfDecoder {
  FoxDtmfDecoder({this.sampleRate = 32000})
    : assert(sampleRate >= 8000),
      _window = Float64List((sampleRate * 0.04).round()),
      _hop = (sampleRate * 0.02).round() {
    _weights = Float64List.fromList([
      for (var i = 0; i < _window.length; i++)
        0.5 - 0.5 * math.cos(2 * math.pi * i / (_window.length - 1)),
    ]);
    _coefficients = [
      for (final hz in [697, 770, 852, 941, 1209, 1336, 1477, 1633])
        for (final factor in [0.985, 1.0, 1.015])
          2 * math.cos(2 * math.pi * hz * factor / sampleRate),
    ];
  }

  final int sampleRate;
  final Float64List _window;
  final int _hop;
  late final Float64List _weights;
  late final List<double> _coefficients;
  static const _keys = ['123A', '456B', '789C', '*0#D'];
  int _filled = 0;
  int? _lowByte;
  String? _candidate;
  String? _latched;
  int _candidateFrames = 0;
  int _releaseFrames = 0;

  /// Reset between receive bursts, when TX starts, or on disconnect.
  void reset() {
    _filled = 0;
    _lowByte = null;
    _candidate = null;
    _latched = null;
    _candidateFrames = 0;
    _releaseFrames = 0;
  }

  /// Feed any packet size, including a split PCM sample.
  List<String> addPcm(Uint8List bytes, {int offset = 0, int? length}) {
    final end = offset + (length ?? bytes.length - offset);
    if (offset < 0 || end < offset || end > bytes.length) {
      throw RangeError('Invalid PCM range');
    }
    final digits = <String>[];
    for (var i = offset; i < end; i++) {
      final low = _lowByte;
      if (low == null) {
        _lowByte = bytes[i];
        continue;
      }
      _lowByte = null;
      final unsigned = low | (bytes[i] << 8);
      _window[_filled++] = (unsigned >= 32768 ? unsigned - 65536 : unsigned)
          .toDouble();
      if (_filled != _window.length) continue;
      _classify(_detect(), digits);
      _window.setRange(0, _window.length - _hop, _window, _hop);
      _filled = _window.length - _hop;
    }
    return digits;
  }

  void _classify(String? digit, List<String> output) {
    if (digit == null) {
      _candidate = null;
      _candidateFrames = 0;
      if (++_releaseFrames >= 2) _latched = null;
      return;
    }
    _releaseFrames = 0;
    if (digit != _candidate) {
      _candidate = digit;
      _candidateFrames = 1;
    } else {
      _candidateFrames++;
    }
    // Require two consecutive overlapping frames; don't repeat a held key.
    if (_candidateFrames >= 2 && _latched != digit) {
      _latched = digit;
      output.add(digit);
    }
  }

  String? _detect() {
    var mean = 0.0;
    for (final s in _window) {
      mean += s;
    }
    mean /= _window.length;
    var energy = 0.0;
    final s1 = Float64List(_coefficients.length);
    final s2 = Float64List(_coefficients.length);
    for (var i = 0; i < _window.length; i++) {
      final x = (_window[i] - mean) * _weights[i];
      energy += x * x;
      for (var k = 0; k < _coefficients.length; k++) {
        final s0 = x + _coefficients[k] * s1[k] - s2[k];
        s2[k] = s1[k];
        s1[k] = s0;
      }
    }
    if (energy / _window.length < 70 * 70) return null;
    final binPowers = [
      for (var k = 0; k < _coefficients.length; k++)
        s1[k] * s1[k] + s2[k] * s2[k] - _coefficients[k] * s1[k] * s2[k],
    ];
    final powers = [
      for (var k = 0; k < 8; k++)
        math.max(
          binPowers[k * 3],
          math.max(binPowers[k * 3 + 1], binPowers[k * 3 + 2]),
        ),
    ];
    int strongest(int start) {
      var best = start;
      for (var k = start + 1; k < start + 4; k++) {
        if (powers[k] > powers[best]) best = k;
      }
      return best;
    }

    final row = strongest(0);
    final col = strongest(4);
    final low = powers[row];
    final high = powers[col];
    // Reject single tones, noise, excessive tone imbalance, and ambiguous rows.
    if (low <= 0 ||
        high <= 0 ||
        low / high < 0.16 ||
        low / high > 6.3 ||
        (low + high) / (energy * _window.length) < 0.23) {
      return null;
    }
    for (var k = 0; k < 8; k++) {
      if (k == row || k == col) continue;
      if (powers[k] * 4 > (k < 4 ? low : high)) return null;
    }
    return _keys[row][col - 4];
  }
}
