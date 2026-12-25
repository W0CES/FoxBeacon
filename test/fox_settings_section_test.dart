import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/dialogs/fox_experimental_screen.dart';
import 'package:htcommander/widgets/fox_settings_section.dart';

void main() {
  testWidgets('Settings sections collapse independently and show a summary', (
    tester,
  ) async {
    final timerController = TextEditingController(text: '30');
    addTearDown(timerController.dispose);
    var timersExpanded = true;
    var voiceExpanded = true;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) => ListView(
              children: [
                FoxSettingsSection(
                  title: 'Timers',
                  expanded: timersExpanded,
                  summary: 'TX ${timerController.text}s',
                  onExpandedChanged: (value) =>
                      setState(() => timersExpanded = value),
                  children: [
                    TextField(
                      controller: timerController,
                      decoration: const InputDecoration(labelText: 'TX (s)'),
                    ),
                  ],
                ),
                FoxSettingsSection(
                  title: 'Voice',
                  expanded: voiceExpanded,
                  summary: 'System default',
                  onExpandedChanged: (value) =>
                      setState(() => voiceExpanded = value),
                  children: const [Text('Speech rate')],
                ),
              ],
            ),
          ),
        ),
      ),
    );
    await tester.enterText(find.byType(TextField), '15');
    await tester.tap(find.text('Timers'));
    await tester.pumpAndSettle();
    expect(find.byType(TextField), findsNothing);
    expect(find.text('TX 15s'), findsOneWidget);
    expect(find.text('Speech rate'), findsOneWidget);
    await tester.tap(find.text('Voice'));
    await tester.pumpAndSettle();
    expect(find.text('System default'), findsOneWidget);
    expect(find.text('Speech rate'), findsNothing);
    await tester.tap(find.text('Timers'));
    await tester.pumpAndSettle();
    expect(find.text('15'), findsOneWidget);
    expect(find.text('System default'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('Settings pair stays compact and stacks at narrow widths', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    Widget page() => const MaterialApp(
      home: Scaffold(
        body: FoxSettingsSection(
          title: 'Timers',
          children: [
            FoxSettingsPair(
              first: TextField(
                key: Key('tx'),
                decoration: InputDecoration(labelText: 'TX (s)'),
              ),
              second: TextField(
                key: Key('rx'),
                decoration: InputDecoration(labelText: 'Standby (s)'),
              ),
            ),
          ],
        ),
      ),
    );
    tester.view.physicalSize = const Size(360, 600);
    await tester.pumpWidget(page());
    expect(find.text('Timers'), findsOneWidget);
    final tx = find.byKey(const Key('tx'));
    final rx = find.byKey(const Key('rx'));
    expect(tester.getTopLeft(tx).dy, tester.getTopLeft(rx).dy);
    expect(tester.getTopLeft(tx).dx, lessThan(tester.getTopLeft(rx).dx));
    tester.view.physicalSize = const Size(240, 600);
    await tester.pumpWidget(page());
    expect(tester.getTopLeft(tx).dy, lessThan(tester.getTopLeft(rx).dy));
    expect(tester.takeException(), isNull);
  });

  testWidgets('Diagnostics require the correct connection state', (
    tester,
  ) async {
    await tester.pumpWidget(const MaterialApp(home: FoxExperimentalScreen()));
    ListTile tile(String text) => tester.widget<ListTile>(
      find.ancestor(of: find.text(text), matching: find.byType(ListTile)),
    );
    expect(tile('TIDRADIO Bluetooth test').enabled, isTrue);
    expect(tile('Accessory discovery test').enabled, isTrue);
    expect(tile('DTMF receive diagnostic').enabled, isFalse);
    await tester.pumpWidget(
      const MaterialApp(
        home: FoxExperimentalScreen(radioConnected: true, deviceId: 1),
      ),
    );
    expect(tile('TIDRADIO Bluetooth test').enabled, isFalse);
    expect(tile('Accessory discovery test').enabled, isFalse);
    expect(tile('DTMF receive diagnostic').enabled, isTrue);
  });
}
