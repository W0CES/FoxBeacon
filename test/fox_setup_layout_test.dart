import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/dialogs/fox_tx_dialog.dart';
import 'package:htcommander/widgets/fox_settings_section.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('Layout persists and radio confirmation remains outside groups', (
    tester,
  ) async {
    SharedPreferences.setMockInitialValues({
      'fox.id': 'cw',
      'fox.remoteEnabled': true,
      'fox.remoteVoiceAck': false,
      'fox.remoteCode': '1234',
      'fox.demo.collapsedSections': <String>['station'],
    });
    final messenger = tester.binding.defaultBinaryMessenger;
    final channels = <MethodChannel>[];
    void mock(String name, Future<Object?> Function(MethodCall) handler) {
      final channel = MethodChannel(name);
      channels.add(channel);
      messenger.setMockMethodCallHandler(channel, handler);
    }

    mock('xyz.luan/audioplayers.global', (_) async => null);
    mock('xyz.luan/audioplayers.global/events', (_) async => null);
    mock('xyz.luan/audioplayers', (call) async {
      if (call.method == 'create') {
        mock(
          'xyz.luan/audioplayers/events/${call.arguments['playerId']}',
          (_) async => null,
        );
      }
      return null;
    });
    mock('com.htcommander/tts', (_) async => <Object>[]);
    mock('flutter_tts', (_) async => null);
    addTearDown(() {
      for (final channel in channels) {
        messenger.setMockMethodCallHandler(channel, null);
      }
    });
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(360, 640);
    Widget page() => MaterialApp(
      home: Scaffold(
        body: FoxTxDialog(deviceId: 1, ready: () => true, standalone: true),
      ),
    );
    final confirm = find.widgetWithText(
      CheckboxListTile,
      'Radio setup confirmed',
    );
    final start = find.widgetWithText(FilledButton, 'Start');
    final remote = find.ancestor(
      of: find.text('Arm and wait for remote start'),
      matching: find.byWidgetPredicate((w) => w is OutlinedButton),
    );
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(tester.widget<CheckboxListTile>(confirm).value, isFalse);
    expect(confirm.hitTestable(), findsNothing);
    expect(
      find.ancestor(of: confirm, matching: find.byType(SingleChildScrollView)),
      findsOneWidget,
    );
    expect(start.hitTestable(), findsOneWidget);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    await tester.tap(find.text('Collapse all'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(remote);
    await tester.pumpAndSettle();
    expect(confirm.hitTestable(), findsOneWidget);
    expect(tester.getSize(confirm).height, lessThanOrEqualTo(100));
    expect(find.text('Continue with screen off'), findsNothing);
    expect(remote.hitTestable(), findsOneWidget);
    expect(start.hitTestable(), findsOneWidget);
    await tester.tap(confirm);
    await tester.pumpAndSettle();
    expect(tester.widget<FilledButton>(start).onPressed, isNotNull);
    expect(tester.widget<OutlinedButton>(remote).onPressed, isNotNull);
    // Open only Timers and verify that the mixed layout was saved without Save.
    await tester.ensureVisible(find.text('Timers'));
    await tester.tap(find.text('Timers'));
    await tester.pumpAndSettle();
    final prefs = await SharedPreferences.getInstance();
    await prefs.reload();
    expect(
      prefs.getStringList('fox.collapsedSections'),
      unorderedEquals(['station', 'dtmf', 'setup']),
    );
    expect(prefs.getStringList('fox.demo.collapsedSections'), ['station']);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    await tester.pumpWidget(page());
    await tester.pumpAndSettle();
    expect(find.text('Continue with screen off'), findsNothing);
    expect(find.text('Collapse all'), findsOneWidget);
    final restored = {
      for (final section in tester.widgetList<FoxSettingsSection>(
        find.byType(FoxSettingsSection),
      ))
        section.title: section.expanded,
    };
    expect(restored, {
      'Station ID & beacon sound': false,
      'Timers': true,
      'DTMF remote control': false,
      'Hunt setup': false,
    });
    expect(tester.widget<CheckboxListTile>(confirm).value, isFalse);
    expect(tester.widget<FilledButton>(start).onPressed, isNull);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
  });
}
