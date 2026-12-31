/* Fox Beacon, built with Apache-2.0 HTCommander radio transport. */
import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/foundation.dart'
    show LicenseRegistry, LicenseEntryWithLineBreaks;
import 'package:flutter/services.dart' show rootBundle;
import 'package:package_info_plus/package_info_plus.dart';
import 'dialogs/fox_tx_dialog.dart';
import 'dialogs/fox_experimental_screen.dart';
import 'radio/radio_transport.dart';
import 'radio/fox_release_policy.dart';
import 'services/bluetooth_service.dart';
import 'services/data_broker.dart';
import 'services/data_broker_client.dart';
import 'widgets/fox_license_notice.dart';
import 'widgets/fox_privacy_policy.dart';

Future<void> main() async {
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    final license = await rootBundle.loadString(
      'assets/licenses/HTCommander.txt',
    );
    yield LicenseEntryWithLineBreaks([
      'HTCommander radio transport',
    ], 'Copyright 2026 Ylian Saint-Hilaire\n\n$license');
  });
  await DataBroker.initialize();
  DataBrokerClient().dispatch(
    deviceId: 0,
    name: "AllowTransmit",
    data: 1,
    store: true,
  );
  runApp(const FoxBeaconApp());
}

class FoxBeaconApp extends StatelessWidget {
  const FoxBeaconApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Fox Beacon',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      useMaterial3: true,
      colorScheme: ColorScheme.fromSeed(
        seedColor: const Color(0xFFE67E39),
        brightness: Brightness.dark,
      ),
      scaffoldBackgroundColor: const Color(0xFF151A20),
      inputDecorationTheme: const InputDecorationTheme(
        filled: true,
        border: OutlineInputBorder(),
      ),
    ),
    home: const RadioHome(),
  );
}

class RadioHome extends StatefulWidget {
  const RadioHome({super.key});
  @override
  State<RadioHome> createState() => _RadioHomeState();
}

class _RadioHomeState extends State<RadioHome> {
  final _bluetooth = BluetoothService();
  final _broker = DataBrokerClient();
  final _devices = <DiscoveredDevice>[];
  final _settingsKey = GlobalKey<FoxTxDialogState>();
  int? _id;
  String _radioName = '';
  String _status = 'Pair your radio in Android Bluetooth settings first.';
  bool _busy = false;
  bool _demo = false;
  bool? _noticeAccepted;
  bool _savingNotice = false;
  Timer? _poll;
  @override
  void initState() {
    super.initState();
    unawaited(_loadLicenseNotice());
    _poll = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (mounted) setState(() {});
    });
  }

  Future<void> _loadLicenseNotice() async {
    var accepted = false;
    try {
      accepted = await FoxLicenseAcknowledgment.isAccepted();
    } catch (_) {
      // If preferences are unavailable, present the notice again.
    }
    if (mounted) setState(() => _noticeAccepted = accepted);
  }

  Future<void> _acceptLicenseNotice() async {
    if (_savingNotice || _noticeAccepted != false) return;
    setState(() => _savingNotice = true);
    var saved = false;
    try {
      saved = await FoxLicenseAcknowledgment.accept();
    } catch (_) {
      // The acknowledgment still applies to this session.
    }
    if (!mounted) return;
    setState(() {
      _noticeAccepted = true;
      _savingNotice = false;
    });
    if (!saved) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text(
            'Acknowledged for this session. The notice could not be saved.',
          ),
        ),
      );
    }
  }

  bool get _connected =>
      _id != null && DataBroker.getValue<String>(_id!, 'State') == 'Connected';
  bool get _audio =>
      _connected && DataBroker.getValue<bool>(_id!, 'AudioState') == true;
  bool get _ready {
    if (!_audio) return false;
    final id = _id!;
    final lock = DataBroker.getValueDynamic(id, 'LockState');
    if (lock is Map && lock['isLocked'] == true) return false;
    final settings = DataBroker.getValueDynamic(id, 'Settings');
    final channels = DataBroker.getValueDynamic(id, 'Channels');
    if (settings is Map && channels is List) {
      for (final c in channels) {
        if (c is Map &&
            c['channelId'] == settings['channelA'] &&
            c['name'] == 'APRS')
          return false;
      }
    }
    return (DataBroker.getValue<int>(0, 'AllowTransmit', 1) ?? 1) != 0;
  }

  Future<void> _scan() async {
    setState(() {
      _busy = true;
      _devices.clear();
      _status = 'Looking for paired radios…';
    });
    try {
      final devices = await _bluetooth.findCompatibleDevices(
        timeout: const Duration(seconds: 5),
      );
      if (!mounted) return;
      setState(() {
        _devices.addAll(
          devices.where(
            (d) => foxDeveloperTools || isFoxReleaseRadioName(d.name),
          ),
        );
        _status = _devices.isEmpty
            ? 'No supported paired radios found. Pair a UV-PRO or VR-N76 (using its factory Bluetooth name), then scan again.'
            : 'Choose your radio.';
      });
    } catch (e) {
      if (mounted) setState(() => _status = 'Bluetooth scan failed: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _connect(DiscoveredDevice device) async {
    if (!foxDeveloperTools && !isFoxReleaseRadioName(device.name)) return;
    setState(() {
      _busy = true;
      _status = 'Connecting to ${device.name}…';
    });
    try {
      final id = await _bluetooth.connectToRadio(device.id, device.name);
      if (!mounted) {
        if (id != null) await _bluetooth.disconnectRadio(id);
        return;
      }
      if (id == null) throw StateError('Radio connection failed.');
      setState(() {
        _id = id;
        _radioName = device.name;
        _status = 'Connected. Enable audio if needed.';
      });
      _enableAudio();
    } catch (e) {
      if (mounted) setState(() => _status = '$e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _enableAudio() {
    if (!_connected) return;
    _broker.dispatch(
      deviceId: _id!,
      name: 'SetAudio',
      data: true,
      store: false,
    );
  }

  Future<void> _disconnect() async {
    final id = _id;
    if (id == null) return;
    setState(() => _busy = true);
    _broker.dispatch(
      deviceId: id,
      name: 'CancelVoiceTransmit',
      data: true,
      store: false,
    );
    try {
      await _bluetooth.disconnectRadio(id);
    } finally {
      if (mounted)
        setState(() {
          _id = null;
          _busy = false;
          _status = 'Radio disconnected.';
        });
    }
  }

  @override
  void dispose() {
    _poll?.cancel();
    _broker.dispose();
    super.dispose();
  }

  Future<void> _showAbout() async {
    final info = await PackageInfo.fromPlatform();
    if (!mounted) return;
    showAboutDialog(
      context: context,
      applicationName: 'Fox Beacon',
      applicationVersion:
          '${info.version} (build ${info.buildNumber})${foxDeveloperTools ? ' - In-house test' : ''}',
      applicationIcon: Image.asset(
        'assets/images/fox_beacon_icon.png',
        width: 52,
        height: 52,
      ),
      children: [
        Image.asset(
          'assets/images/fox_beacon_mascot.png',
          height: 180,
          fit: BoxFit.contain,
          semanticLabel: 'Fox hiding behind a tree with a handheld radio',
        ),
        const SizedBox(height: 12),
        const Text(
          'Project creator: John Bowerman (W0CES)',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
        const SizedBox(height: 8),
        const FoxPrivacyPolicyButton(),
        const SizedBox(height: 12),
        const Text(
          'Supported radios: BTECH UV-PRO and VGC/VERO VR-N76. Both have passed operator RF tests. Demo Mode works without a radio.',
        ),
        const SizedBox(height: 12),
        const Text(
          'Future radio support: VR-N7600, Radioddity DB50-B, TIDRADIO TD-H3 Plus and TD-H9, Kenwood TH-D75A, and analog audio interfaces. These are not supported in this release.',
        ),
        const SizedBox(height: 12),
        Text('Radio direction finding and amateur radio transmitter hunting.'),
        SizedBox(height: 12),
        Text(
          'Connect a compatible Bluetooth radio to cycle a selected beacon sound and voice or CW station ID.',
        ),
        SizedBox(height: 12),
        Text(
          'Use the radio’s own transmit timeout as an independent safeguard. Screen-off hunts require the active notification.',
        ),
        const SizedBox(height: 20),
        const FoxLicenseNotice(),
        SizedBox(height: 12),
        Text(
          'Built with radio transport adapted from HTCommander by Ylian Saint-Hilaire, licensed under Apache 2.0.',
        ),
      ],
    );
  }

  Future<void> _showExperimental() async {
    if (!foxDeveloperTools || _busy || _demo) return;
    if (_id != null) {
      await _settingsKey.currentState?.openDiagnostics();
      return;
    }
    await Navigator.of(context).push(
      MaterialPageRoute<void>(builder: (_) => const FoxExperimentalScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_noticeAccepted != true) {
      return Scaffold(
        appBar: AppBar(title: const Text('Fox Beacon')),
        body: _noticeAccepted == null
            ? const Center(child: CircularProgressIndicator())
            : FoxLicenseGate(
                onAccept: _acceptLicenseNotice,
                saving: _savingNotice,
              ),
      );
    }
    final connection = _connected
        ? (_audio
              ? (_ready ? 'Radio ready' : 'Transmit locked')
              : 'Audio not ready')
        : 'Not connected';
    return Scaffold(
      appBar: AppBar(
        title: Row(
          children: [
            Image.asset(
              'assets/images/fox_beacon_icon.png',
              width: 32,
              height: 32,
              excludeFromSemantics: true,
            ),
            const SizedBox(width: 10),
            const Text('Fox Beacon'),
          ],
        ),
        actions: [
          if (foxDeveloperTools)
            IconButton(
              tooltip: 'Experimental tools',
              icon: const Icon(Icons.science_outlined),
              onPressed:
                  !_busy &&
                      !_demo &&
                      (_id == null ||
                          _settingsKey.currentState?.canOpenDiagnostics == true)
                  ? _showExperimental
                  : null,
            ),
          IconButton(
            tooltip: 'About',
            icon: const Icon(Icons.info_outline),
            onPressed: _showAbout,
          ),
        ],
      ),
      body: SafeArea(
        child: _demo
            ? Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Card(
                      child: ListTile(
                        leading: const Icon(Icons.smartphone),
                        title: const Text('Demo Mode'),
                        subtitle: const Text('Simulation - no radio TX'),
                        trailing: TextButton(
                          onPressed:
                              _settingsKey.currentState?.canExitDemo == true
                              ? () {
                                  if (_settingsKey.currentState?.canExitDemo ==
                                      true) {
                                    setState(() => _demo = false);
                                  }
                                }
                              : null,
                          child: const Text('Exit demo'),
                        ),
                      ),
                    ),
                  ),
                  Expanded(child: FoxTxDialog.demo(key: _settingsKey)),
                ],
              )
            : _id != null
            ? Column(
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                    child: Card(
                      child: ListTile(
                        leading: Icon(
                          _ready
                              ? Icons.bluetooth_connected
                              : Icons.bluetooth_disabled,
                          color: _ready
                              ? Colors.greenAccent
                              : Colors.orangeAccent,
                        ),
                        title: Text(_radioName),
                        subtitle: Text(connection),
                        trailing: !_audio && _connected
                            ? TextButton(
                                onPressed: _enableAudio,
                                child: const Text('Audio'),
                              )
                            : TextButton(
                                onPressed: _busy ? null : _disconnect,
                                child: const Text('Disconnect'),
                              ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: FoxTxDialog(
                      key: _settingsKey,
                      deviceId: _id!,
                      ready: () => _ready && !_busy,
                      standalone: true,
                    ),
                  ),
                ],
              )
            : ListView(
                padding: const EdgeInsets.all(20),
                children: [
                  const SizedBox(height: 18),
                  FittedBox(
                    fit: BoxFit.scaleDown,
                    child: Text(
                      'FOX BEACON',
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.displaySmall?.copyWith(
                        fontWeight: FontWeight.w900,
                        letterSpacing: 2,
                        color: const Color(0xFFFF923F),
                      ),
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    'The fox is on the air.',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.titleMedium?.copyWith(
                      color: const Color(0xFFFFDFC0),
                      fontStyle: FontStyle.italic,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    'Amateur Radio Transmitter Hunt Controller',
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium,
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Image.asset(
                      'assets/images/fox_beacon_big_ht_still.png',
                      height: 190,
                      fit: BoxFit.contain,
                      semanticLabel: 'Fox sneaking with a handheld radio',
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'By W0CES',
                    style: Theme.of(context).textTheme.titleMedium,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'Choose your interface',
                    style: Theme.of(context).textTheme.headlineSmall,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 10),
                  Text(_status, textAlign: TextAlign.center),
                  const SizedBox(height: 8),
                  const Text(
                    'Supported radios: BTECH UV-PRO and VGC/VERO VR-N76',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  FilledButton.icon(
                    onPressed: _busy ? null : _scan,
                    icon: const Icon(Icons.bluetooth_searching),
                    label: Text(_busy ? 'Please wait…' : 'Find paired radios'),
                  ),
                  if (_busy)
                    const Padding(
                      padding: EdgeInsets.all(16),
                      child: LinearProgressIndicator(),
                    ),
                  for (final d in _devices)
                    Card(
                      child: ListTile(
                        leading: const Icon(Icons.radio),
                        title: Text(d.name),
                        subtitle: Text(d.id),
                        trailing: const Icon(Icons.chevron_right),
                        onTap: _busy ? null : () => _connect(d),
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _busy
                        ? null
                        : () => setState(() => _demo = true),
                    icon: const Icon(Icons.smartphone),
                    label: const Text('Demo Mode (no radio required)'),
                  ),
                  const Text(
                    'Explore a simulated hunt using device audio. Disconnect radio audio cables, Bluetooth radio audio and VOX equipment before playing.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'More radios and analog audio interfaces are planned.',
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 24),
                  Card(
                    margin: EdgeInsets.zero,
                    child: Padding(
                      padding: const EdgeInsets.all(14),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Before starting a hunt',
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          const Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(Icons.gavel, color: Colors.orangeAccent),
                              SizedBox(width: 8),
                              Expanded(
                                child: Text(FoxLicenseNotice.shortNotice),
                              ),
                            ],
                          ),
                          const SizedBox(height: 12),
                          const Text(
                            'Select the hunt frequency and TX power level on your radio. Set the radio TX timeout as a backup. Fox Beacon does not change your frequency or power settings.',
                          ),
                          const SizedBox(height: 12),
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Icon(
                                Icons.location_off_outlined,
                                color: Theme.of(context).colorScheme.tertiary,
                              ),
                              const SizedBox(width: 8),
                              const Expanded(
                                child: Text(
                                  'APRS reminder: If your radio supports APRS, consider turning off automatic position beacons to avoid revealing the fox’s location.',
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
      ),
    );
  }
}
