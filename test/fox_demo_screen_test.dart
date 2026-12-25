import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/widgets/fox_hunt_screen.dart';

void main() {
  testWidgets('Demo dashboard is clearly labeled and STOP stays available', (
    tester,
  ) async {
    var stopped = false;
    final now = DateTime(2026, 12, 25);
    await tester.pumpWidget(
      MaterialApp(
        home: MediaQuery(
          data: const MediaQueryData(disableAnimations: true),
          child: Scaffold(
            body: FoxHuntScreen(
              callsign: 'N0CALL',
              status: 'Simulated transmission',
              isTest: false,
              radioKeyed: true,
              count: 0,
              now: now,
              started: now,
              shutdown: null,
              phaseDeadline: now.add(const Duration(seconds: 30)),
              phaseLabel: 'Audio remaining',
              demo: true,
              demoControls: const Text('Simulated DTMF command'),
              onStop: () => stopped = true,
            ),
          ),
        ),
      ),
    );
    expect(find.text('SIMULATION - NO RADIO TX'), findsOneWidget);
    expect(find.text('Simulated hunt'), findsOneWidget);
    expect(find.text('Phone RX monitor muted'), findsNothing);
    expect(find.text('00:30'), findsOneWidget);
    await tester.tap(find.text('STOP'));
    expect(stopped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
