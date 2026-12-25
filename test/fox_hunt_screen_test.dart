import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/widgets/fox_hunt_screen.dart';

void main() {
  test('Clock supports long runs and expired deadlines', () {
    expect(FoxHuntScreen.clock(-1), '00:00');
    expect(FoxHuntScreen.clock(15), '00:15');
    expect(FoxHuntScreen.clock(600), '10:00');
    expect(FoxHuntScreen.clock(3661), '1:01:01');
    expect(FoxHuntScreen.clock(86400), '24:00:00');
  });

  testWidgets('Small display keeps STOP visible and displays hunt countdown', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.physicalSize = const Size(320, 480);
    tester.view.devicePixelRatio = 1;
    final now = DateTime(2026, 12, 23, 12);
    var stopped = false;
    await tester.pumpWidget(
      MaterialApp(
        theme: ThemeData.dark(useMaterial3: true),
        home: Scaffold(
          body: Column(
            children: [
              const SizedBox(height: 140),
              Expanded(
                child: FoxHuntScreen(
                  callsign: 'W0TEST',
                  status: 'Standby',
                  isTest: false,
                  radioKeyed: false,
                  count: 3,
                  now: now,
                  started: now.subtract(const Duration(seconds: 61)),
                  shutdown: now.add(const Duration(minutes: 1)),
                  phaseDeadline: now.add(const Duration(seconds: 15)),
                  phaseLabel: 'Next transmission in',
                  onStop: () => stopped = true,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    expect(find.text('W0TEST'), findsOneWidget);
    expect(find.text('Standby'), findsOneWidget);
    expect(find.text('00:15'), findsOneWidget);
    final stop = find.text('STOP');
    expect(stop, findsOneWidget);
    await tester.tap(stop);
    expect(stopped, isTrue);
    expect(tester.takeException(), isNull);
  });
}
