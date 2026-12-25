import 'package:flutter/material.dart';

import 'accessory_diagnostic_screen.dart';
import 'fox_dtmf_diagnostic.dart';
import 'radio_diagnostic_screen.dart';

/// Development-only tools, kept separate from normal beacon settings.
class FoxExperimentalScreen extends StatelessWidget {
  const FoxExperimentalScreen({
    super.key,
    this.deviceId,
    this.radioConnected = false,
  });

  final int? deviceId;
  final bool radioConnected;

  Widget _tool(
    BuildContext context, {
    required String title,
    required String description,
    required IconData icon,
    required bool enabled,
    required WidgetBuilder builder,
  }) => Card(
    margin: const EdgeInsets.only(bottom: 10),
    child: ListTile(
      leading: Icon(icon),
      title: Text(title),
      subtitle: Text(description),
      trailing: const Icon(Icons.chevron_right),
      enabled: enabled,
      onTap: enabled
          ? () => Navigator.of(
              context,
            ).push(MaterialPageRoute<void>(builder: builder))
          : null,
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Experimental tools')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Development and troubleshooting tools. Normal hunts do not need these tests.',
          ),
          const SizedBox(height: 16),
          _tool(
            context,
            title: 'TIDRADIO Bluetooth test',
            description: radioConnected
                ? 'Disconnect your hunt radio first.'
                : 'BLE discovery, notification capture and Bluetooth audio routing.',
            icon: Icons.bluetooth_searching,
            enabled: !radioConnected,
            builder: (_) => const RadioDiagnosticScreen(),
          ),
          _tool(
            context,
            title: 'Accessory discovery test',
            description: radioConnected
                ? 'Disconnect your hunt radio first.'
                : 'Test whether a radio can discover the phone as a Bluetooth accessory.',
            icon: Icons.bluetooth_connected,
            enabled: !radioConnected,
            builder: (_) => const AccessoryDiagnosticScreen(),
          ),
          _tool(
            context,
            title: 'DTMF receive diagnostic',
            description: deviceId == null
                ? 'Connect a radio and enable its audio first.'
                : 'Display decoded keypad tones without transmitting.',
            icon: Icons.dialpad,
            enabled: deviceId != null,
            builder: (_) => FoxDtmfDiagnostic(deviceId: deviceId!),
          ),
        ],
      ),
    ),
  );
}
