import '../lib/widgets/fox_sneak_motion.dart';

void check(bool condition, String message) {
  if (!condition) throw StateError(message);
}

void main() {
  FoxSneakMotion at(double seconds) => FoxSneakMotion.at(seconds / 13.5);
  check(at(0).progress == 0, 'starts off left edge');
  check(at(2).phase == FoxSneakPhase.walk, 'walks to midpoint');
  check(at(4.8).phase == FoxSneakPhase.look, 'pauses and looks');
  check(at(4.8).progress == at(6).progress, 'stationary during pause');
  check(at(6.5).phase == FoxSneakPhase.checkRadio, 'checks the HT');
  check(at(6.5).progress == at(4.8).progress, 'stationary while checking HT');
  check(at(8).phase == FoxSneakPhase.walk, 'resumes walking');
  check(at(8).progress > 0.5, 'moves toward right edge');
  check(at(13).phase == FoxSneakPhase.hidden, 'leaves screen before repeat');
  print('Fox sneak timeline checks passed.');
}
