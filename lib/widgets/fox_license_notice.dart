import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'fox_privacy_policy.dart';

/// The acknowledgment is informational, not a license verification. Use a
/// versioned key so future substantive notice changes can be shown again.
class FoxLicenseAcknowledgment {
  static const key = 'fox.licenseNotice.v1.accepted';

  static Future<bool> isAccepted() async =>
      (await SharedPreferences.getInstance()).getBool(key) ?? false;

  static Future<bool> accept() async =>
      (await SharedPreferences.getInstance()).setBool(key, true);
}

class FoxLicenseNotice extends StatelessWidget {
  const FoxLicenseNotice({super.key});

  static const title = 'License and responsible use';
  static const shortNotice =
      'Transmit only under an appropriate amateur radio license or other '
      'operating authorization recognized in the country where you operate.';

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: 12),
      const Text(
        'Fox Beacon is intended for amateur radio transmitter hunting and '
        'experimentation.',
      ),
      const SizedBox(height: 12),
      const Text(
        'Do not transmit unless the station is under the control of an '
        'appropriately licensed or otherwise legally authorized amateur radio '
        'operator. In the United States, comply with FCC Part 97. In other '
        'countries, follow the applicable licensing requirements and regulations.',
      ),
      const SizedBox(height: 12),
      const Text(
        'The operator is responsible for lawful operation, including frequency '
        'selection, power limits, station identification, avoiding interference '
        'and maintaining transmitter control. Fox Beacon does not verify '
        'licenses or ensure regulatory compliance.',
      ),
      const SizedBox(height: 12),
      const Text(
        'No amateur radio license is needed to explore Demo Mode when no RF '
        'transmission takes place. Disconnect external radio audio and VOX '
        'equipment before playing demo audio.',
      ),
    ],
  );
}

class FoxLicenseGate extends StatelessWidget {
  const FoxLicenseGate({
    super.key,
    required this.onAccept,
    this.saving = false,
  });

  final VoidCallback onAccept;
  final bool saving;

  @override
  Widget build(BuildContext context) => SafeArea(
    child: Padding(
      padding: const EdgeInsets.all(20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Expanded(
            child: ListView(
              children: [
                const Icon(Icons.gavel, size: 44, color: Colors.orangeAccent),
                const SizedBox(height: 16),
                const FoxLicenseNotice(),
                const SizedBox(height: 12),
                const FoxPrivacyPolicyButton(),
              ],
            ),
          ),
          const SizedBox(height: 12),
          FilledButton(
            onPressed: saving ? null : onAccept,
            child: Text(saving ? 'Saving...' : 'I understand'),
          ),
        ],
      ),
    ),
  );
}
