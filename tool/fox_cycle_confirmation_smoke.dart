import '../lib/radio/fox_cycle_confirmation.dart';

void check(bool value, String message) {
  if (!value) throw StateError(message);
}

void main() {
  final buffered = FoxCycleConfirmation();
  buffered.engineState(true);
  buffered.radioState(true);
  buffered.engineState(false); // Audio writer finishes 7s before RF.
  check(!buffered.complete, 'Do not start standby during radio TX tail');
  buffered.radioState(true);
  check(!buffered.complete, 'Still on the air');
  buffered.radioState(false);
  check(buffered.complete, 'Start standby only now');

  final physicalFirst = FoxCycleConfirmation();
  physicalFirst.radioState(true);
  physicalFirst.engineState(true);
  physicalFirst.radioState(false);
  physicalFirst.engineState(false);
  check(
    !physicalFirst.complete,
    'Require a fresh idle confirmation after audio finish',
  );
  physicalFirst.radioState(false);
  check(physicalFirst.complete, 'Fresh post-audio idle completes cycle');

  final missing = FoxCycleConfirmation();
  missing.engineState(true);
  missing.radioState(false);
  missing.engineState(false);
  missing.radioState(false);
  check(
    !missing.complete,
    'Missing radio TX confirmation must time out, not repeat',
  );

  final rekey = FoxCycleConfirmation();
  rekey.engineState(true);
  rekey.radioState(true);
  rekey.engineState(false);
  rekey.radioState(false);
  check(rekey.complete, 'Completed');
  rekey.radioState(true);
  check(!rekey.complete, 'New TX clears idle state');
  print('Radio completion ordering and missing-status checks passed.');
}
