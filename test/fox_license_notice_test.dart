import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/widgets/fox_license_notice.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test(
    'Acknowledgment is opt-in and persists independently of hunt settings',
    () async {
      SharedPreferences.setMockInitialValues({'fox.call': 'TEST'});
      expect(await FoxLicenseAcknowledgment.isAccepted(), isFalse);
      expect(await FoxLicenseAcknowledgment.accept(), isTrue);
      final prefs = await SharedPreferences.getInstance();
      await prefs.reload();
      expect(await FoxLicenseAcknowledgment.isAccepted(), isTrue);
      expect(prefs.getString('fox.call'), 'TEST');
    },
  );

  testWidgets('Notice is scrollable and acceptance stays available', (
    tester,
  ) async {
    addTearDown(tester.view.reset);
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 480);
    var accepted = false;
    Widget page(bool saving) => MaterialApp(
      home: Scaffold(
        body: FoxLicenseGate(saving: saving, onAccept: () => accepted = true),
      ),
    );
    await tester.pumpWidget(page(false));
    expect(find.text(FoxLicenseNotice.title), findsOneWidget);
    expect(find.byType(ListView), findsOneWidget);
    await tester.tap(find.text('I understand'));
    expect(accepted, isTrue);
    await tester.pumpWidget(page(true));
    expect(
      tester.widget<FilledButton>(find.byType(FilledButton)).onPressed,
      isNull,
    );
    expect(tester.takeException(), isNull);
  });
}
