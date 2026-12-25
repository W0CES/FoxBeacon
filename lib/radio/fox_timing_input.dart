/// User-facing validation for all four hunt timing fields.
class FoxTimingInputException implements Exception {
  final String message;
  const FoxTimingInputException(this.message);
  @override
  String toString() => message;
}

class FoxTimingInput {
  final int tx, rx, delay, minutes;
  const FoxTimingInput(this.tx, this.rx, this.delay, this.minutes);

  factory FoxTimingInput.parse({
    required String tx,
    required String rx,
    required String delay,
    required String minutes,
  }) => FoxTimingInput(
    _whole(tx, 'TX time', 'seconds', 5, 45),
    _whole(rx, 'Standby time', 'seconds', 5, 600),
    _whole(delay, 'Start delay', 'seconds', 0, 600),
    _whole(
      minutes,
      'Shutdown time',
      'minutes',
      0,
      1440,
      extra: ' Use 0 for continuous operation.',
    ),
  );

  static int _whole(
    String input,
    String label,
    String units,
    int min,
    int max, {
    String extra = '',
  }) {
    final value = input.trim();
    final number = RegExp(r'^[0-9]+$').hasMatch(value)
        ? int.tryParse(value)
        : null;
    if (number == null || number < min || number > max) {
      throw FoxTimingInputException(
        '$label: enter a whole number of $units from $min to $max.$extra',
      );
    }
    return number;
  }
}
