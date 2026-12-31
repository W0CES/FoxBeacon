import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/widgets/fox_license_notice.dart';
import 'package:htcommander/widgets/fox_privacy_policy.dart';

void main() {
  testWidgets('Privacy policy is reachable before accepting license notice', (
    tester,
  ) async {
    var accepted = false;
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(body: FoxLicenseGate(onAccept: () => accepted = true)),
      ),
    );
    await tester.scrollUntilVisible(find.byType(FoxPrivacyPolicyButton), 150);
    await tester.tap(find.byType(FoxPrivacyPolicyButton));
    await tester.pumpAndSettle();
    expect(find.byType(FoxPrivacyPolicyPage), findsOneWidget);
    expect(find.text('Fox Beacon Privacy Policy'), findsOneWidget);
    expect(find.textContaining('foxbeacon@mackayz.com'), findsWidgets);
    expect(accepted, isFalse);
  });
}
