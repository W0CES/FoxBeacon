import '../lib/radio/fox_release_policy.dart';

void main() {
  const accepted = [
    'UV-PRO',
    'BTECH UV-PRO',
    'UV-PRO-1234',
    'UV-P',
    'VR-N76',
    'VGC VR-N76',
    'vero vr-n76 (radio)',
  ];
  const rejected = [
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
  ];
  for (final name in accepted) {
    if (!isFoxReleaseRadioName(name)) throw StateError('Rejected $name');
  }
  for (final name in rejected) {
    if (isFoxReleaseRadioName(name)) throw StateError('Accepted $name');
  }
  print('Release radio policy passed; developer tools: $foxDeveloperTools');
}
