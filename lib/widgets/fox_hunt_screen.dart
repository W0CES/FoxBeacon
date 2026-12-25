import 'package:flutter/material.dart';
import 'fox_sneak_animation.dart';

/// Read-only hunt dashboard. The existing controller owns all radio operations.
class FoxHuntScreen extends StatelessWidget {
  const FoxHuntScreen({
    super.key,
    required this.callsign,
    required this.status,
    required this.isTest,
    required this.radioKeyed,
    required this.count,
    required this.now,
    required this.started,
    required this.shutdown,
    required this.phaseDeadline,
    required this.phaseLabel,
    required this.onStop,
    this.remoteStatus,
    this.remoteNotice,
    this.paused = false,
    this.demo = false,
    this.demoControls,
  });

  final String callsign, status, phaseLabel;
  final bool isTest, radioKeyed, paused;
  final bool demo;
  final Widget? demoControls;
  final String? remoteStatus, remoteNotice;
  final int count;
  final DateTime now;
  final DateTime? started, shutdown, phaseDeadline;
  final VoidCallback onStop;

  static String clock(int seconds) {
    final value = seconds < 0 ? 0 : seconds;
    final minutes = (value ~/ 60 % 60).toString().padLeft(2, '0');
    final remainder = (value % 60).toString().padLeft(2, '0');
    return value >= 3600
        ? '${value ~/ 3600}:$minutes:$remainder'
        : '$minutes:$remainder';
  }

  String remaining(DateTime deadline) =>
      clock((deadline.difference(now).inMilliseconds / 1000).ceil());

  Widget _metric(BuildContext context, String label, String value) => Card(
    margin: EdgeInsets.zero,
    child: Padding(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 14),
      child: Column(
        children: [
          Text(label, textAlign: TextAlign.center),
          const SizedBox(height: 6),
          FittedBox(
            fit: BoxFit.scaleDown,
            child: Text(
              value,
              style: Theme.of(context).textTheme.headlineSmall,
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final color = radioKeyed
        ? Colors.redAccent.shade100
        : status == 'Standby'
        ? Colors.greenAccent.shade400
        : theme.colorScheme.primary;
    final elapsed = started == null ? 0 : now.difference(started!).inSeconds;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Expanded(
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(
                  demo
                      ? (isTest ? 'Simulated test' : 'Simulated hunt')
                      : isTest
                      ? 'Test transmission'
                      : 'Hunt active',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.titleMedium,
                ),
                const SizedBox(height: 4),
                FittedBox(
                  fit: BoxFit.scaleDown,
                  child: Text(
                    callsign,
                    style: theme.textTheme.displaySmall?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  demo ? 'SIMULATION - NO RADIO TX' : 'Phone RX monitor muted',
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall,
                ),
                const SizedBox(height: 8),
                Card(
                  margin: EdgeInsets.zero,
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 22,
                    ),
                    child: Column(
                      children: [
                        FoxSneakAnimation(
                          radioKeyed: radioKeyed,
                          accent: color,
                        ),
                        const SizedBox(height: 6),
                        Text(
                          status,
                          textAlign: TextAlign.center,
                          style: theme.textTheme.headlineSmall?.copyWith(
                            color: color,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        if (remoteStatus != null) ...[
                          const SizedBox(height: 8),
                          Text(remoteStatus!, textAlign: TextAlign.center),
                          if (remoteNotice != null)
                            Text(remoteNotice!, textAlign: TextAlign.center),
                        ],
                        const SizedBox(height: 12),
                        if (phaseDeadline != null) ...[
                          Text(phaseLabel, textAlign: TextAlign.center),
                          const SizedBox(height: 4),
                          FittedBox(
                            fit: BoxFit.scaleDown,
                            child: Text(
                              remaining(phaseDeadline!),
                              style: theme.textTheme.displayLarge?.copyWith(
                                fontWeight: FontWeight.bold,
                                color: color,
                              ),
                            ),
                          ),
                        ] else
                          Text(
                            radioKeyed
                                ? (demo
                                      ? 'Playing local audio'
                                      : 'Awaiting radio confirmation')
                                : paused
                                ? 'Waiting for DTMF command'
                                : 'Please wait',
                            textAlign: TextAlign.center,
                          ),
                      ],
                    ),
                  ),
                ),
                if (demoControls != null) ...[
                  const SizedBox(height: 12),
                  demoControls!,
                ],
                const SizedBox(height: 12),
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(
                      child: _metric(context, 'Elapsed', clock(elapsed)),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _metric(context, 'Completed cycles', '$count'),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                _metric(
                  context,
                  'Shutdown',
                  isTest
                      ? 'After test'
                      : shutdown != null
                      ? remaining(shutdown!)
                      : started == null
                      ? 'Preparing'
                      : 'Continuous',
                ),
              ],
            ),
          ),
        ),
        Material(
          color: theme.colorScheme.surfaceContainerHigh,
          child: Padding(
            padding: const EdgeInsets.all(12),
            child: FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: Colors.red.shade800,
                foregroundColor: Colors.white,
                minimumSize: const Size.fromHeight(60),
              ),
              onPressed: onStop,
              icon: const Icon(Icons.stop, size: 28),
              label: const Text(
                'STOP',
                style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ],
    );
  }
}
