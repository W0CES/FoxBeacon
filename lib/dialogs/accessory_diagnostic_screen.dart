import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

class AccessoryDiagnosticScreen extends StatefulWidget {
  const AccessoryDiagnosticScreen({super.key});

  @override
  State<AccessoryDiagnosticScreen> createState() =>
      _AccessoryDiagnosticScreenState();
}

class _AccessoryDiagnosticScreenState extends State<AccessoryDiagnosticScreen> {
  static const _channel = MethodChannel(
    'org.foxbeacon.app/accessory_diagnostic',
  );
  Timer? _timer;
  bool _active = false;
  bool _busy = false;
  bool _polling = false;
  String _report = '';

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 1), (_) => _poll());
  }

  void _apply(Map<dynamic, dynamic>? data) {
    if (!mounted || data == null) return;
    setState(() {
      _active = data['active'] == true;
      _report = data['report']?.toString() ?? '';
    });
  }

  Future<void> _poll() async {
    if (_busy || _polling || !_active) return;
    _polling = true;
    try {
      _apply(await _channel.invokeMapMethod('status'));
    } catch (_) {
      // Allow the next poll or explicit stop to retry.
    } finally {
      _polling = false;
    }
  }

  Future<void> _action(String method) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      if (method == 'start') {
        await [
          Permission.bluetoothConnect,
          Permission.bluetoothAdvertise,
        ].request();
        if (!mounted) return;
      }
      _apply(await _channel.invokeMapMethod(method));
    } catch (e) {
      if (mounted) {
        setState(() => _report = '$_report\nTest error: $e');
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    unawaited(_channel.invokeMethod<void>('stop').catchError((Object _) {}));
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('Accessory discovery test')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Tests whether the radio can discover this phone as a generic '
              'Bluetooth endpoint. It does not emulate a verified microphone '
              'or PTT protocol and sends no radio commands or audio.',
            ),
            const SizedBox(height: 12),
            const Text(
              'Close other radio apps and disconnect existing radio audio '
              'connections. Set the radio to Bluetooth Emitter mode. '
              'Keep the radio on a dummy load during bench tests.',
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              onPressed: _busy || _active ? null : () => _action('start'),
              icon: const Icon(Icons.bluetooth),
              label: const Text('Start accessory test (120 s)'),
            ),
            OutlinedButton(
              onPressed: _busy || !_active
                  ? null
                  : () => _action('discoverable'),
              child: const Text('Make phone discoverable (60 s)'),
            ),
            const Text(
              'Approve the Android discoverability prompt, then scan for '
              'devices on your radio. Look for the phone Bluetooth name.',
            ),
            if (_active) ...[
              const SizedBox(height: 12),
              const LinearProgressIndicator(),
              const Text('Listening for connections...'),
            ],
            OutlinedButton(
              onPressed: _busy || !_active ? null : () => _action('stop'),
              child: const Text('Stop test'),
            ),
            if (_report.isNotEmpty) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: () async {
                  await Clipboard.setData(ClipboardData(text: _report));
                  if (context.mounted) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      const SnackBar(content: Text('Report copied.')),
                    );
                  }
                },
                icon: const Icon(Icons.copy),
                label: const Text('Copy diagnostic report'),
              ),
              SelectableText(
                _report,
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
