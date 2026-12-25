import 'dart:async';
import 'accessory_diagnostic_screen.dart';

import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/services.dart';
import 'package:flutter_blue_plus/flutter_blue_plus.dart' as ble;

import '../services/bluetooth_service.dart';
import 'package:permission_handler/permission_handler.dart';

/// Discovery only. Never uses the normal Fox Beacon radio/TX transport.
class RadioDiagnosticScreen extends StatefulWidget {
  const RadioDiagnosticScreen({super.key});

  @override
  State<RadioDiagnosticScreen> createState() => _RadioDiagnosticScreenState();
}

class _RadioDiagnosticScreenState extends State<RadioDiagnosticScreen> {
  final _devices = <String, ble.ScanResult>{};
  final _report = <String>[];
  bool _busy = false;
  int _monitorRemaining = 0;
  String? _audioPath;
  static const _audioChannel = MethodChannel(
    'org.foxbeacon.app/radio_diagnostic',
  );
  String _status = 'Scan with the TIDRADIO powered on and Bluetooth enabled.';

  String _name(ble.ScanResult r) {
    final advertised = r.advertisementData.advName;
    final known = r.device.platformName;
    return advertised.isNotEmpty
        ? advertised
        : known.isNotEmpty
        ? known
        : 'Unnamed BLE device';
  }

  void _log(String line) {
    if (mounted) setState(() => _report.add(line));
  }

  Future<void> _scan() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _devices.clear();
      _report.clear();
      _status = 'Scanning nearby BLE devices...';
    });
    StreamSubscription<List<ble.ScanResult>>? subscription;
    bool started = false;
    try {
      await [Permission.bluetoothScan, Permission.bluetoothConnect].request();
      final availability = await BluetoothService.getBluetoothAvailability();
      if (availability.name != "available") {
        throw StateError(
          'Bluetooth unavailable: ${availability.name}. Check Android Bluetooth and permissions.',
        );
      }
      subscription = ble.FlutterBluePlus.onScanResults.listen((results) {
        if (!mounted) return;
        setState(() {
          for (final r in results) {
            _devices[r.device.remoteId.str] = r;
          }
        });
      });
      await ble.FlutterBluePlus.startScan(timeout: const Duration(seconds: 8));
      started = true;
      await ble.FlutterBluePlus.isScanning
          .where((v) => !v)
          .first
          .timeout(const Duration(seconds: 12));
      _status = _devices.isEmpty
          ? 'No BLE devices found. Enable radio Bluetooth, close other radio apps and retry.'
          : 'Select your TIDRADIO to automatically start notification monitoring.';
      _log('BLE scan found ${_devices.length} devices.');
    } catch (e) {
      _status = 'Scan failed: $e';
      _log(_status);
    } finally {
      if (started) {
        try {
          await ble.FlutterBluePlus.stopScan();
        } catch (_) {}
      }
      await subscription?.cancel();
      if (mounted) setState(() => _busy = false);
    }
  }

  bool _uuidIs(ble.Guid uuid, String short) {
    final s = uuid.str.toLowerCase();
    return s == short || s == '0000$short-0000-1000-8000-00805f9b34fb';
  }

  Future<void> _inspect(ble.ScanResult result) async {
    if (_busy) return;
    final device = result.device;
    setState(() {
      _busy = true;
      _report.clear();
      _status = 'Connecting and discovering services (no TX)...';
    });
    _log('Fox Beacon 0.7.3 - BLE diagnostic (automatic monitor)');
    _log('Device: ${_name(result)} (${device.remoteId.str})');
    _log('RSSI: ${result.rssi} dBm');
    _log(
      'Advertised services: ${result.advertisementData.serviceUuids.map((v) => v.str).join(", ")}',
    );
    final subscriptions = <StreamSubscription<List<int>>>[];
    try {
      await device.connect(
        license: ble.License.nonprofit,
        timeout: const Duration(seconds: 12),
        autoConnect: false,
      );
      _log('Connected.');
      final services = await device.discoverServices(
        subscribeToServicesChanged: false,
        timeout: 15,
      );
      var h9 = false;
      for (final service in services) {
        final serviceMatch = _uuidIs(service.uuid, 'af00');
        _log(
          'Service ${service.uuid.str}${serviceMatch ? " (TD-H9 candidate)" : ""}',
        );
        var hasWrite = false;
        var hasNotify = false;
        for (final c in service.characteristics) {
          final p = c.properties;
          final flags = [
            if (p.read) 'read',
            if (p.write) 'write',
            if (p.writeWithoutResponse) 'write-no-response',
            if (p.notify) 'notify',
            if (p.indicate) 'indicate',
          ].join(', ');
          _log('  ${c.uuid.str} [$flags]');
          if (_uuidIs(c.uuid, 'af01') && (p.write || p.writeWithoutResponse))
            hasWrite = true;
          if (_uuidIs(c.uuid, 'af02') && (p.notify || p.indicate))
            hasNotify = true;
        }
        h9 = h9 || (serviceMatch && hasWrite && hasNotify);
      }
      _log(
        h9
            ? 'Matching TD-H9 GATT layout found; actual KISS support unverified.'
            : 'Documented TD-H9 KISS GATT interface not confirmed.',
      );
      _log('This does not verify PTT or transmit audio. No payloads sent.');
      {
        _log('Preparing notification monitor (automatic).');
        if (mounted)
          setState(() => _status = 'Subscribing to notifications...');
        int count = 0;
        for (final service in services) {
          for (final c in service.characteristics) {
            if (!c.properties.notify && !c.properties.indicate) continue;
            final label = '${service.uuid.str}/${c.uuid.str}';
            try {
              final sub = c.onValueReceived.listen((value) {
                if (count++ >= 100) return;
                final hex = value
                    .take(64)
                    .map((b) => b.toRadixString(16).padLeft(2, '0'))
                    .join(' ');
                _log(
                  '${DateTime.now().toIso8601String()} $label: $hex${value.length > 64 ? " ..." : ""}',
                );
              });
              subscriptions.add(sub);
              final enabled = await c.setNotifyValue(true, timeout: 5);
              _log(
                enabled
                    ? 'Subscribed $label'
                    : 'Subscription not enabled: $label',
              );
            } catch (e) {
              _log('Subscribe $label failed: $e');
            }
          }
        }
        _log('MONITOR START (30 seconds)');
        for (var remaining = 30; remaining > 0; remaining--) {
          if (mounted) {
            setState(() {
              _monitorRemaining = remaining;
              _status =
                  'Monitoring: $remaining seconds. Use the dummy load; press and release PTT, then PF1 separately.';
            });
          }
          await Future<void>.delayed(const Duration(seconds: 1));
        }
        if (mounted) setState(() => _monitorRemaining = 0);
        _log('MONITOR END: $count notifications (max 100 logged).');
      }
      _status = 'Monitoring complete. Copy the report to share.';
    } catch (e) {
      _status = 'Connection/discovery failed: $e';
      _log(_status);
    } finally {
      for (final sub in subscriptions) {
        await sub.cancel();
      }
      try {
        await device.disconnect(timeout: 8);
        _log('Disconnected.');
      } catch (e) {
        _log('Disconnect reported: $e. Turn radio Bluetooth off if needed.');
      }
      if (mounted)
        setState(() {
          _busy = false;
          _monitorRemaining = 0;
        });
    }
  }

  Future<void> _selectAudio() async {
    if (_busy) return;
    try {
      final file = await FilePicker.pickFiles(type: FileType.audio);
      if (!mounted || file == null) return;
      setState(() => _audioPath = file.files.single.path);
      _log('Local audio selected: ${file.files.single.name}');
    } catch (e) {
      _log('Audio selection failed: $e');
    }
  }

  Future<void> _testAudio(bool handsFree) async {
    final path = _audioPath;
    if (_busy || path == null) return;
    setState(() {
      _busy = true;
      _status =
          'Audio test: ${handsFree ? "hands-free" : "media"} (up to 15 seconds). Manually key PTT only on a dummy load.';
    });
    try {
      await Permission.bluetoothConnect.request();
      final report = await _audioChannel.invokeMethod<String>('play', {
        'path': path,
        'handsFree': handsFree,
      });
      if (report != null) _log(report);
      _status = 'Audio test finished. Copy the report.';
    } catch (e) {
      _log('Audio test failed: $e');
      _status = 'Audio test failed.';
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final devices = _devices.values.toList()
      ..sort((a, b) => b.rssi.compareTo(a.rssi));
    return PopScope(
      canPop: !_busy,
      child: Scaffold(
        appBar: AppBar(title: const Text('TIDRADIO Bluetooth test')),
        body: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Experimental. No automatic PTT or radio programming. Use a dummy load for manual PTT. Close Odmaster before scanning.',
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _busy
                  ? null
                  : () => Navigator.of(context).push(
                      MaterialPageRoute<void>(
                        builder: (_) => const AccessoryDiagnosticScreen(),
                      ),
                    ),
              icon: const Icon(Icons.bluetooth_connected),
              label: const Text('Accessory discovery test'),
            ),
            const SizedBox(height: 12),
            Text(_status),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _busy ? null : _scan,
              icon: const Icon(Icons.bluetooth_searching),
              label: const Text('Scan nearby BLE devices'),
            ),
            const SizedBox(height: 12),
            OutlinedButton(
              onPressed: _busy ? null : _selectAudio,
              child: Text(
                _audioPath == null
                    ? 'Choose a local spoken audio file'
                    : 'Change audio file',
              ),
            ),
            Row(
              children: [
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy || _audioPath == null
                        ? null
                        : () => _testAudio(false),
                    child: const Text('Media audio'),
                  ),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: OutlinedButton(
                    onPressed: _busy || _audioPath == null
                        ? null
                        : () => _testAudio(true),
                    child: const Text('Hands-free audio'),
                  ),
                ),
              ],
            ),
            const Text(
              'Selecting a radio starts a 30-second BLE notification capture automatically.',
            ),
            if (_monitorRemaining > 0)
              Card(
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    children: [
                      Text(
                        'MONITORING: $_monitorRemaining s',
                        style: Theme.of(context).textTheme.headlineSmall,
                      ),
                      const Text(
                        'Press and release one radio button at a time. Tap a marker before each test.',
                      ),
                      Wrap(
                        spacing: 8,
                        children: [
                          OutlinedButton(
                            onPressed: () => _log('USER MARK: PTT1 test'),
                            child: const Text('Mark PTT1'),
                          ),
                          OutlinedButton(
                            onPressed: () => _log('USER MARK: PTT2 test'),
                            child: const Text('Mark PTT2'),
                          ),
                          OutlinedButton(
                            onPressed: () => _log('USER MARK: PF1 test'),
                            child: const Text('Mark PF1'),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            if (_busy) const LinearProgressIndicator(),
            for (final r in devices)
              Card(
                child: ListTile(
                  title: Text(_name(r)),
                  subtitle: Text('${r.device.remoteId.str} • ${r.rssi} dBm'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _busy ? null : () => _inspect(r),
                ),
              ),
            if (_report.isNotEmpty) ...[
              const SizedBox(height: 16),
              OutlinedButton.icon(
                onPressed: _busy
                    ? null
                    : () async {
                        await Clipboard.setData(
                          ClipboardData(text: _report.join('\n')),
                        );
                        if (context.mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                              content: Text(
                                'Report copied. Paste it into our chat.',
                              ),
                            ),
                          );
                        }
                      },
                icon: const Icon(Icons.copy),
                label: const Text('Copy diagnostic report'),
              ),
              SelectableText(
                _report.join('\n'),
                style: const TextStyle(fontFamily: 'monospace', fontSize: 12),
              ),
            ],
          ],
        ),
      ),
    );
  }
}
