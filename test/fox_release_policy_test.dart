import 'package:flutter_test/flutter_test.dart';
import 'package:htcommander/radio/fox_release_policy.dart';

void main() {
  test('public picker accepts the two supported model names', () {
    for (final name in [
      'UV-PRO',
      'BTECH UV-PRO',
      'UV-PRO-1234',
      'UV-P',
      'VR-N76',
      'VGC VR-N76',
      'vero vr-n76 (radio)',
    ]) {
      expect(isFoxReleaseRadioName(name), isTrue, reason: name);
    }
  });

  test('other models and ambiguous aliases are not listed as supported', () {
    for (final name in [
      '',
      'My radio',
      'VR-N7600',
      'VR-N7500',
      'UV-50PRO',
      'Radioddity DB50-B',
      'GA-5WB',
      'TD-H3 Plus',
      'TD-H9',
      'TH-D75A',
      'UV-PRO2',
      'VR-N76X',
    ]) {
      expect(isFoxReleaseRadioName(name), isFalse, reason: name);
    }
  });
}
