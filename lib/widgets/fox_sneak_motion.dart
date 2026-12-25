/// Visual-only timeline for the sneaking mascot, independent of hunt timing.
enum FoxSneakPhase { walk, look, checkRadio, hidden }

class FoxSneakMotion {
  const FoxSneakMotion(this.phase, this.progress);

  final FoxSneakPhase phase;
  final double progress;

  static const duration = Duration(milliseconds: 13500);

  factory FoxSneakMotion.at(double fraction) {
    final seconds = fraction.clamp(0.0, 1.0) * 13.5;
    if (seconds < 4.5) {
      return FoxSneakMotion(FoxSneakPhase.walk, seconds / 9);
    }
    if (seconds < 6.3) {
      return const FoxSneakMotion(FoxSneakPhase.look, 0.5);
    }
    if (seconds < 7.8) {
      return const FoxSneakMotion(FoxSneakPhase.checkRadio, 0.5);
    }
    if (seconds < 12.3) {
      return FoxSneakMotion(FoxSneakPhase.walk, 0.5 + (seconds - 7.8) / 9);
    }
    return const FoxSneakMotion(FoxSneakPhase.hidden, 1);
  }
}
