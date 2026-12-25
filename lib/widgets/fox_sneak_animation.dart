import 'package:flutter/material.dart';
import 'fox_sneak_motion.dart';

/// A self-contained, silent animation. Never touches the radio or hunt timers.
class FoxSneakAnimation extends StatefulWidget {
  const FoxSneakAnimation({
    super.key,
    required this.radioKeyed,
    required this.accent,
  });

  final bool radioKeyed;
  final Color accent;

  @override
  State<FoxSneakAnimation> createState() => _FoxSneakAnimationState();
}

class _FoxSneakAnimationState extends State<FoxSneakAnimation>
    with SingleTickerProviderStateMixin {
  late final AnimationController _walk;
  bool _reducedMotion = false;

  @override
  void initState() {
    super.initState();
    _walk = AnimationController(vsync: this, duration: FoxSneakMotion.duration);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _reducedMotion = MediaQuery.disableAnimationsOf(context);
    if (_reducedMotion) {
      _walk.stop();
    } else if (!_walk.isAnimating) {
      _walk.repeat();
    }
  }

  @override
  void dispose() {
    _walk.dispose();
    super.dispose();
  }

  Icon get _statusIcon => Icon(
    widget.radioKeyed ? Icons.sensors : Icons.timer_outlined,
    color: widget.accent,
    size: 32,
  );

  @override
  Widget build(BuildContext context) {
    if (_reducedMotion) return _statusIcon;
    final size = MediaQuery.sizeOf(context).height < 600 ? 70.0 : 95.0;
    return ExcludeSemantics(
      child: IgnorePointer(
        child: RepaintBoundary(
          child: SizedBox(
            height: size,
            child: LayoutBuilder(
              builder: (context, constraints) => ClipRect(
                child: AnimatedBuilder(
                  animation: _walk,
                  builder: (context, child) {
                    final motion = FoxSneakMotion.at(_walk.value);
                    if (motion.phase == FoxSneakPhase.hidden) {
                      return const SizedBox.expand();
                    }
                    final x =
                        -size + (constraints.maxWidth + size) * motion.progress;
                    final asset = switch (motion.phase) {
                      FoxSneakPhase.look =>
                        'assets/images/fox_beacon_big_ht_look.gif',
                      FoxSneakPhase.checkRadio =>
                        'assets/images/fox_beacon_big_ht_check.gif',
                      _ => 'assets/images/fox_beacon_big_ht_walk.gif',
                    };
                    return Stack(
                      clipBehavior: Clip.hardEdge,
                      children: [
                        Positioned(
                          left: x,
                          top: 0,
                          child: Image.asset(
                            asset,
                            width: size,
                            height: size,
                            cacheWidth: 288,
                            fit: BoxFit.contain,
                            gaplessPlayback: true,
                            filterQuality: FilterQuality.medium,
                            errorBuilder: (context, error, stackTrace) =>
                                _statusIcon,
                          ),
                        ),
                      ],
                    );
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
