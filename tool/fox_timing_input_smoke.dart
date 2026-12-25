import '../lib/radio/fox_timing_input.dart';

void check(bool ok, String msg) {
  if (!ok) throw StateError(msg);
}

void reject(
  String field, {
  String tx = '15',
  String rx = '15',
  String delay = '10',
  String minutes = '1',
}) {
  try {
    FoxTimingInput.parse(tx: tx, rx: rx, delay: delay, minutes: minutes);
  } on FoxTimingInputException catch (e) {
    check(
      e.message.startsWith(field) && e.message.contains('whole number'),
      'Unexpected error: $e',
    );
    print(e.message);
    return;
  }
  throw StateError('Invalid timing accepted');
}

void main() {
  final correct = FoxTimingInput.parse(
    tx: '15',
    rx: '15',
    delay: '10',
    minutes: ' 2 ',
  );
  check(
    correct.tx == 15 &&
        correct.rx == 15 &&
        correct.delay == 10 &&
        correct.minutes == 2,
    'Valid timing rejected',
  );
  check(
    FoxTimingInput.parse(
          tx: '5',
          rx: '600',
          delay: '0',
          minutes: '0',
        ).minutes ==
        0,
    'Continuous mode rejected',
  );
  reject('Shutdown time', minutes: '1.5');
  reject('Shutdown time', minutes: '');
  reject('Shutdown time', minutes: '1441');
  reject('TX time', tx: '4');
  reject('Standby time', rx: '15.5');
  reject('Start delay', delay: '-1');
  print('All timing validation checks passed.');
}
