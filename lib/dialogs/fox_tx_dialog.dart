/* FoxTX bench prototype; uses the Apache-2.0 HTCommander audio transport. */
import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:audioplayers/audioplayers.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../widgets/fox_hunt_screen.dart';
import '../widgets/fox_settings_section.dart';
import 'fox_experimental_screen.dart';
import '../radio/fox_waveform.dart';
import '../radio/fox_voice_profiles.dart';
import '../radio/fox_timing_input.dart';
import '../radio/fox_cycle_confirmation.dart';
import '../radio/fox_dtmf_decoder.dart';
import '../radio/fox_remote_parser.dart';
import '../radio/fox_remote_ack.dart';
import '../services/bluetooth_service.dart';
import '../services/data_broker_client.dart';
import '../services/tts_service.dart';

enum _FoxIdMode { voice, cw, both }

enum _FoxSettingsGroup {
  station('Station ID & beacon sound'),
  timers('Timers'),
  message('Message'),
  voice('Voice'),
  dtmf('DTMF remote control'),
  setup('Hunt setup');

  const _FoxSettingsGroup(this.title);
  final String title;
}

class FoxTxDialog extends StatefulWidget {
  const FoxTxDialog({
    super.key,
    required this.deviceId,
    required this.ready,
    this.standalone = false,
  }) : demo = false;
  const FoxTxDialog.demo({super.key})
    : deviceId = -1,
      standalone = true,
      demo = true,
      ready = _demoReady;
  static bool _demoReady() => true;
  final bool demo;
  final int deviceId;
  final bool standalone;

  /// Re-checks selected physical radio, connectivity, audio and transmit locks.
  final bool Function() ready;
  @override
  State<FoxTxDialog> createState() => FoxTxDialogState();
}

class FoxTxDialogState extends State<FoxTxDialog> with WidgetsBindingObserver {
  static const _hunt = MethodChannel('org.foxbeacon.app/hunt');
  final _previewPlayer = AudioPlayer();
  AudioPlayer? _demoPlayer;
  StreamSubscription<void>? _demoDone;
  bool _demoReleasing = false;
  bool get _confirmed => widget.demo || _armed;
  String _pref(String name) => widget.demo ? 'fox.demo.$name' : 'fox.$name';
  final _collapsedSections = <_FoxSettingsGroup>{};
  final _sectionKeys = {
    for (final group in _FoxSettingsGroup.values) group: GlobalKey(),
  };
  SharedPreferences? _layoutPrefs;

  Iterable<_FoxSettingsGroup> get _visibleSections sync* {
    yield _FoxSettingsGroup.station;
    yield _FoxSettingsGroup.timers;
    if (_idMode != _FoxIdMode.cw) yield _FoxSettingsGroup.message;
    if (_voiceControls) yield _FoxSettingsGroup.voice;
    yield _FoxSettingsGroup.dtmf;
    yield _FoxSettingsGroup.setup;
  }

  bool get _allCollapsed => _visibleSections.every(_collapsedSections.contains);

  Future<void> _saveSectionLayout() async {
    try {
      await _layoutPrefs?.setStringList(
        _pref('collapsedSections'),
        _collapsedSections.map((group) => group.name).toList(),
      );
    } catch (_) {
      // A preference write failure must not block settings or a hunt.
    }
  }

  void _setSectionExpanded(_FoxSettingsGroup group, bool expanded) {
    if (!expanded) {
      FocusScope.of(context).unfocus();
      if (_previewing &&
          (group == _FoxSettingsGroup.station ||
              group == _FoxSettingsGroup.voice)) {
        unawaited(_stopPreview());
      }
    }
    setState(() {
      if (expanded) {
        _collapsedSections.remove(group);
      } else {
        _collapsedSections.add(group);
      }
    });
    unawaited(_saveSectionLayout());
  }

  void _toggleAllSections() {
    final expand = _allCollapsed;
    FocusScope.of(context).unfocus();
    if (!expand && _previewing) unawaited(_stopPreview());
    setState(() {
      if (expand) {
        _collapsedSections.removeAll(_visibleSections);
      } else {
        _collapsedSections.addAll(_visibleSections);
      }
    });
    unawaited(_saveSectionLayout());
  }

  Widget _section(
    _FoxSettingsGroup group, {
    required String summary,
    required List<Widget> children,
  }) => FoxSettingsSection(
    key: _sectionKeys[group],
    title: group.title,
    expanded: !_collapsedSections.contains(group),
    summary: summary,
    onExpandedChanged: (expanded) => _setSectionExpanded(group, expanded),
    children: children,
  );

  void _showSectionError(_FoxSettingsGroup group, String message) {
    if (!mounted) return;
    setState(() {
      _status = message;
      _collapsedSections.remove(group);
    });
    unawaited(_saveSectionLayout());
    final messenger = ScaffoldMessenger.maybeOf(context);
    messenger?.hideCurrentSnackBar();
    messenger?.showSnackBar(SnackBar(content: Text(message)));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _sectionKeys[group]?.currentContext;
      if (mounted && target != null && !_running && !_starting) {
        Scrollable.ensureVisible(
          target,
          duration: const Duration(milliseconds: 200),
        );
      }
    });
  }

  bool _screenOff = true, _backgroundActive = false, _starting = false;
  bool _heartbeatBusy = false, _submitting = false, _previewing = false;
  DateTime? _lastHeartbeat;
  StreamSubscription<void>? _previewDone;
  final _broker = DataBrokerClient();
  bool _monitorMuted = false;

  void _setMonitorMute(bool muted) {
    if (widget.demo) return;
    if (_monitorMuted == muted) return;
    _monitorMuted = muted;
    _broker.dispatch(
      deviceId: widget.deviceId,
      name: 'SetFoxMonitorMute',
      data: muted,
      store: false,
    );
  }

  final _call = TextEditingController();
  final _tx = TextEditingController(text: '30');
  final _rx = TextEditingController(text: '30');
  final _delay = TextEditingController(text: '0');
  final _duration = TextEditingController(text: '0');
  final _remoteCode = TextEditingController();
  final _demoCommand = TextEditingController();
  bool _remoteEnabled = false, _remoteActive = false, _remotePaused = false;
  bool _remoteVoiceAck = true;
  final _ackPcm = <FoxRemoteCommand, Uint8List>{};
  FoxRemoteAck? _ackQueued, _ackSending;
  int _jobSeconds = 30;
  bool get _shutdownAcknowledgment =>
      _ackQueued?.shutdown == true || _ackSending?.shutdown == true;
  bool get _voiceControls =>
      _idMode != _FoxIdMode.cw || (_remoteEnabled && _remoteVoiceAck);
  bool _remoteWaiting = false, _remoteRxBurst = false;
  int _remoteStartDelay = 0;
  DateTime? _remoteLastRx, _remoteLastStatus;
  final _remoteDecoder = FoxDtmfDecoder();
  FoxRemoteParser? _remoteParser;
  String? _remoteNotice;
  DateTime? _started, _ends, _txEnd;
  bool _loading = true;
  final _message = TextEditingController();
  _FoxIdMode _idMode = _FoxIdMode.voice;
  Uint8List? _voicePcm;
  String _selectedVoice = '';

  List<FoxVoiceChoice> _installedVoices = const [];
  bool _voicesLoading = false, _voicesLoaded = false;
  int _previewGeneration = 0;
  double _speechRate = 0.5;
  double _speechPitch = 1.0;
  int _generation = 0;
  bool _synthesizing = false;
  FoxSound _sound = FoxSound.hiLo;
  int _wpm = 15;
  bool _armed = false, _running = false, _pending = false;
  FoxCycleConfirmation? _cycle;
  DateTime? _lastRadioPoll;
  bool _single = false;
  int _count = 0;
  String _status = 'Ready to configure hunt';
  DateTime? _next;
  Timer? _ticker;
  int _txSeconds = 30, _rxSeconds = 30;
  DateTime? _watchdog;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _load();
    if (!widget.demo) {
      _hunt.setMethodCallHandler((call) async {
        if (call.method == 'stopRequested' && mounted) {
          _stop(call.arguments as String? ?? 'Stopped from notification');
        }
      });
    }
    _previewDone = _previewPlayer.onPlayerComplete.listen((_) {
      if (mounted) setState(() => _previewing = false);
    });
    if (!widget.demo) {
      _broker.subscribe(
        deviceId: widget.deviceId,
        name: 'VoiceTransmitStateChanged',
        callback: _txState,
      );
      _broker.subscribe(
        deviceId: widget.deviceId,
        name: 'HtStatus',
        callback: _radioTxStatus,
      );
      _broker.subscribe(
        deviceId: widget.deviceId,
        name: 'AudioDataAvailable',
        callback: _remoteAudio,
      );
      for (final event in ['AudioDataStart', 'AudioDataEnd']) {
        _broker.subscribe(
          deviceId: widget.deviceId,
          name: event,
          callback: _remoteBoundary,
        );
      }
    }
    _ticker = Timer.periodic(const Duration(milliseconds: 250), (_) => _tick());
  }

  Future<void> _load() async {
    try {
      final p = await SharedPreferences.getInstance();
      if (!mounted) return;
      _layoutPrefs = p;
      final collapsed =
          p.getStringList(_pref('collapsedSections')) ?? const <String>[];
      _collapsedSections.addAll(
        _FoxSettingsGroup.values.where(
          (group) => collapsed.contains(group.name),
        ),
      );
      _call.text =
          p.getString(_pref('call')) ?? (widget.demo ? 'N0CALL' : _call.text);
      _tx.text = p.getString(_pref('tx')) ?? '30';
      _rx.text = p.getString(_pref('rx')) ?? '30';
      _delay.text = p.getString(_pref('delay')) ?? '0';
      _duration.text = p.getString(_pref('duration')) ?? '0';
      _screenOff = p.getBool(_pref('screenOff')) ?? true;
      _remoteEnabled = p.getBool(_pref('remoteEnabled')) ?? false;
      _remoteVoiceAck = p.getBool(_pref('remoteVoiceAck')) ?? true;
      _remoteCode.text = p.getString(_pref('remoteCode')) ?? '';
      _message.text = p.getString(_pref('message')) ?? _message.text;
      _sound = FoxSound.values.firstWhere(
        (e) => e.name == p.getString(_pref('sound')),
        orElse: () => FoxSound.hiLo,
      );
      _idMode = _FoxIdMode.values.firstWhere(
        (e) => e.name == p.getString(_pref('id')),
        orElse: () => _FoxIdMode.voice,
      );
      _selectedVoice = FoxVoiceChoice.migrateSelection(
        selected: p.getString(_pref('selectedVoice')),
        oldProfile: p.getString(_pref('voiceProfile')),
        oldMale: p.getString(_pref('maleVoice')),
        oldFemale: p.getString(_pref('femaleVoice')),
      );
      unawaited(_refreshVoices());
      _speechRate = (p.getDouble(_pref('rate')) ?? 0.5)
          .clamp(0.3, 0.7)
          .toDouble();
      _speechPitch = (p.getDouble(_pref('pitch')) ?? 1.0)
          .clamp(0.7, 1.3)
          .toDouble();
      _wpm = (p.getInt(_pref('wpm')) ?? 15).clamp(10, 20).toInt();
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  FoxTimingInput? _readTiming() {
    try {
      return FoxTimingInput.parse(
        tx: _tx.text,
        rx: _rx.text,
        delay: _delay.text,
        minutes: _duration.text,
      );
    } on FoxTimingInputException catch (e) {
      _showSectionError(_FoxSettingsGroup.timers, e.message);
      return null;
    }
  }

  Future<void> _save({bool notify = false}) async {
    if (_readTiming() == null || !_validateRemote()) return;
    final strings = {
      _pref('call'): _call.text,
      _pref('tx'): _tx.text,
      _pref('rx'): _rx.text,
      _pref('delay'): _delay.text,
      _pref('duration'): _duration.text,
      _pref('remoteCode'): _remoteCode.text,
      _pref('message'): _message.text,
      _pref('sound'): _sound.name,
      _pref('id'): _idMode.name,
      _pref('selectedVoice'): _selectedVoice,
    };
    final bools = {
      _pref('screenOff'): _screenOff,
      _pref('remoteEnabled'): _remoteEnabled,
      _pref('remoteVoiceAck'): _remoteVoiceAck,
    };
    final rate = _speechRate, pitch = _speechPitch, wpm = _wpm;
    final rateKey = _pref('rate'),
        pitchKey = _pref('pitch'),
        wpmKey = _pref('wpm');
    final p = await SharedPreferences.getInstance();
    for (final entry in strings.entries) {
      await p.setString(entry.key, entry.value);
    }
    for (final entry in bools.entries) {
      await p.setBool(entry.key, entry.value);
    }
    await p.setDouble(rateKey, rate);
    await p.setDouble(pitchKey, pitch);
    await p.setInt(wpmKey, wpm);
    await _saveSectionLayout();
    if (notify && mounted) {
      setState(() => _status = 'Settings saved');
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(const SnackBar(content: Text('Settings saved')));
    }
  }

  // Keep running only when the native connected-device service is confirmed.
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if ((_running || (widget.demo && _starting)) &&
        (state == AppLifecycleState.detached ||
            (!_backgroundActive && state != AppLifecycleState.resumed))) {
      _stop('Stopped - app lost foreground');
    }
    if (state != AppLifecycleState.resumed && _previewing) {
      unawaited(_stopPreview());
    }
  }

  Future<void> _refreshVoices() async {
    if (_voicesLoading) return;
    setState(() => _voicesLoading = true);
    try {
      final voices = await TtsService.instance.getVoices();
      if (!mounted) return;
      setState(() {
        _installedVoices = FoxVoiceChoice.fromInstalled(voices);
        _voicesLoaded = true;
      });
    } catch (_) {
      if (mounted)
        setState(() {
          _installedVoices = const [];
          _voicesLoaded = true;
        });
    } finally {
      if (mounted) setState(() => _voicesLoading = false);
    }
  }

  String? _voiceForSynthesis() {
    if (_selectedVoice.isEmpty) return null;
    if (!_installedVoices.any((v) => v.key == _selectedVoice)) {
      throw StateError(
        'The saved voice is not available. Choose another installed voice or System default.',
      );
    }
    return _selectedVoice;
  }

  Future<void> _previewVoice() async {
    if (_running ||
        _starting ||
        _demoReleasing ||
        _synthesizing ||
        _voicesLoading)
      return;
    if (_previewing) {
      await _stopPreview();
      return;
    }
    final generation = ++_previewGeneration;
    setState(() {
      _previewing = true;
      _synthesizing = true;
    });
    try {
      final voice = _voiceForSynthesis();
      final message = _call.text.trim().isEmpty
          ? 'This is Fox Beacon. Amateur radio transmitter hunt.'
          : _voiceText();
      final pcm = await TtsService.instance.synthesizeToPcm(
        message,
        voiceJson: voice,
        rate: _speechRate,
        pitch: _speechPitch,
      );
      if (!mounted || generation != _previewGeneration || _running || _starting)
        return;
      if (pcm == null || pcm.isEmpty)
        throw StateError(
          'Voice preview failed. Check Android text-to-speech settings.',
        );
      await _previewPlayer.play(
        BytesSource(FoxVoiceChoice.previewWav(FoxWaveform.levelVoice(pcm))),
        volume: 0.8,
      );
    } catch (e) {
      if (mounted && generation == _previewGeneration)
        setState(() {
          _previewing = false;
          _status = e is StateError
              ? e.message.toString()
              : 'Voice preview failed: $e';
        });
    } finally {
      if (mounted) setState(() => _synthesizing = false);
    }
  }

  Future<void> _stopPreview() async {
    _previewGeneration++;
    await _previewPlayer.stop();
    if (mounted) setState(() => _previewing = false);
  }

  Future<void> _preview() async {
    if (_running || _starting || _demoReleasing || _synthesizing) return;
    if (_previewing) {
      await _stopPreview();
      return;
    }
    setState(() => _previewing = true);
    try {
      await _previewPlayer.play(
        BytesSource(FoxWaveform.previewWav(_sound)),
        volume: 0.65,
      );
    } catch (e) {
      if (mounted)
        setState(() {
          _previewing = false;
          _status = 'Audio preview failed: $e';
        });
    }
  }

  String _notificationStatus() {
    final deadline = _txEnd ?? _next;
    final remaining = deadline == null
        ? null
        : (deadline.difference(DateTime.now()).inMilliseconds / 1000)
              .ceil()
              .clamp(0, 600);
    return '${_call.text.toUpperCase()} | $_status${remaining == null ? '' : ' - ${remaining}s'} | Cycles: $_count';
  }

  Future<bool> _checkService() async {
    if (!_backgroundActive) return false;
    try {
      return await _hunt
              .invokeMethod<bool>('heartbeat', _notificationStatus())
              .timeout(const Duration(seconds: 3)) ==
          true;
    } catch (_) {
      return false;
    }
  }

  Future<void> _heartbeat() async {
    if (!_backgroundActive || _heartbeatBusy) return;
    _heartbeatBusy = true;
    final generation = _generation;
    try {
      final alive = await _checkService();
      if (!alive && mounted && _running && generation == _generation) {
        _stop('Stopped - background service unavailable');
      }
    } finally {
      _heartbeatBusy = false;
    }
  }

  Future<void> _endService() async {
    try {
      await _hunt.invokeMethod<void>('stop');
    } catch (_) {
      /* watchdog is the fallback */
    }
  }

  void _requestRadioStatus() {
    if (widget.demo) return;
    _lastRadioPoll = DateTime.now();
    BluetoothService().radioInstance(widget.deviceId)?.requestFoxHtStatus();
  }

  void _txState(int id, String name, Object? data) {
    if (!_running || !_pending || !mounted) return;
    if (data is Map && data['isDataFrame'] == true) return;
    final active = data is bool
        ? data
        : data is Map && data['transmitting'] == true;
    final cycle = _cycle;
    if (cycle == null) return;
    cycle.engineState(active);
    if (active && !cycle.radioKeyed) {
      setState(
        () => _status = _ackSending == null
            ? 'Sending audio'
            : 'Sending voice acknowledgment',
      );
    } else if (cycle.engineFinished) {
      setState(() {
        _txEnd = null;
        _status = 'Waiting for radio to unkey';
      });
      _requestRadioStatus();
    }
  }

  void _radioTxStatus(int id, String name, Object? data) {
    if (_remoteActive &&
        data is Map &&
        data['isInTx'] is bool &&
        data['isInRx'] is bool) {
      _remoteLastStatus = DateTime.now();
    }
    if (!_running ||
        !_pending ||
        !mounted ||
        data is! Map ||
        data['isInTx'] is! bool)
      return;
    final cycle = _cycle;
    if (cycle == null) return;
    final active = data['isInTx'] == true;
    cycle.radioState(active);
    if (active) {
      setState(() {
        if (!cycle.engineFinished) {
          _txEnd ??= DateTime.now().add(Duration(seconds: _jobSeconds));
          _status = _ackSending == null
              ? 'Transmitting'
              : 'Acknowledging command';
        } else {
          _status = 'Waiting for radio to unkey';
        }
      });
    }
    if (!cycle.complete) return;
    _completeJob();
  }

  void _completeJob() {
    _pending = false;
    _cycle = null;
    _watchdog = null;
    _txEnd = null;
    final ack = _ackSending;
    _ackSending = null;
    if (ack != null) {
      if (ack.shutdown) {
        _stop('Stopped by DTMF');
        return;
      }
      setState(() {
        _remoteNotice = 'Voice acknowledgment sent';
        // Acknowledgments are not beacon cycles. Preserve the scheduled
        // start/standby time, with a short clear-channel gap after the reply.
        final earliest = DateTime.now().add(const Duration(seconds: 1));
        if (!_remotePaused && _next != null && _next!.isBefore(earliest)) {
          _next = earliest;
        }
        _restoreRemoteStatus();
      });
      return;
    }
    _count++;
    if (_single) {
      _stop('Test complete');
    } else {
      setState(() {
        // This timestamp is from radio status, not the buffered PCM sender.
        _next = DateTime.now().add(Duration(seconds: _rxSeconds));
        _status = 'Standby';
      });
    }
  }

  bool _validateRemote() {
    if (!_remoteEnabled || FoxRemoteParser.validCode(_remoteCode.text)) {
      return true;
    }
    _showSectionError(
      _FoxSettingsGroup.dtmf,
      'DTMF access code: enter 4-8 digits.',
    );
    return false;
  }

  bool get _remoteListening =>
      _remoteActive && _running && !_starting && !_pending && widget.ready();

  void _resetRemoteReceive() {
    _remoteDecoder.reset();
    _remoteParser?.reset();
    _remoteRxBurst = false;
    _remoteLastRx = null;
  }

  void _remoteBoundary(int id, String name, Object? data) {
    if (!_remoteListening) return;
    _remoteDecoder.reset();
    if (data is! Map || data['transmit'] != false) {
      _resetRemoteReceive();
      return;
    }
    _remoteRxBurst = name == 'AudioDataStart';
    _remoteLastRx = DateTime.now();
  }

  void _remoteAudio(int id, String name, Object? data) {
    if (!_remoteListening || data is! Map) return;
    if (data['transmit'] != false) {
      _resetRemoteReceive();
      return;
    }
    final bytes = data['data'];
    if (bytes is! Uint8List) return;
    final offset = data['offset'] is int ? data['offset'] as int : 0;
    final length = data['length'] is int
        ? data['length'] as int
        : bytes.length - offset;
    if (offset < 0 || length <= 0 || offset + length > bytes.length) {
      _resetRemoteReceive();
      return;
    }
    // A burst can already be in progress when listening begins.
    _remoteLastRx = DateTime.now();
    // Shutdown is already latched; track RX but reject any further commands.
    if (_shutdownAcknowledgment) return;
    final digits = _remoteDecoder.addPcm(bytes, offset: offset, length: length);
    for (final digit in digits) {
      if (!_remoteListening || _shutdownAcknowledgment) break;
      final command = _remoteParser?.add(digit);
      if (command != null) _remoteCommand(command);
    }
  }

  void _remoteCommand(FoxRemoteCommand command) {
    if (!_remoteListening || _shutdownAcknowledgment) return;
    final now = DateTime.now();
    // A command cannot extend the scheduled shutdown or restart a stopped hunt.
    if (_ends != null && !now.isBefore(_ends!)) {
      _stop('Scheduled shutdown');
      return;
    }
    switch (command) {
      case FoxRemoteCommand.shutdown:
        if (!_remoteVoiceAck || !_ackPcm.containsKey(command)) {
          _stop('Stopped by DTMF');
          return;
        }
        setState(() {
          _remotePaused = true;
          _next = null;
          _remoteNotice = 'Shutdown accepted; no more beacon cycles';
        });
        break;
      case FoxRemoteCommand.pause:
        setState(() {
          _remotePaused = true;
          _next = null;
          _status = _remoteWaiting
              ? 'Waiting for remote start'
              : 'Paused by DTMF';
          _remoteNotice = 'Pause command accepted';
        });
        break;
      case FoxRemoteCommand.resume:
        if (!_remotePaused) return;
        setState(() {
          final delay = _remoteWaiting ? _remoteStartDelay : 0;
          _remoteWaiting = false;
          _remotePaused = false;
          _next = now.add(Duration(seconds: delay));
          _status = delay == 0 ? 'Standby' : 'Delayed start';
          _remoteNotice = 'Start / resume command accepted';
        });
        break;
    }
    if (_remoteVoiceAck && _ackPcm.containsKey(command)) {
      setState(() {
        _ackQueued = FoxRemoteAck(command, now);
        _status = 'Waiting to acknowledge command';
      });
    }
  }

  void _restoreRemoteStatus() {
    _status = _remoteWaiting
        ? 'Waiting for remote start'
        : _remotePaused
        ? 'Paused by DTMF'
        : _next != null && DateTime.now().isBefore(_next!)
        ? 'Delayed start'
        : 'Standby';
  }

  void _skipAck(FoxRemoteAck ack) {
    if (ack.shutdown) {
      _stop('Stopped by DTMF - voice acknowledgment skipped');
      return;
    }
    setState(() {
      _ackQueued = null;
      _remoteNotice = 'Command accepted; voice acknowledgment skipped';
      _restoreRemoteStatus();
    });
  }

  bool get _remoteChannelBusy {
    if (!_remoteActive) return false;
    if (widget.demo) return false;
    if (_remoteParser?.hasPendingFrame == true) return true;
    if (_remoteLastStatus == null ||
        DateTime.now().difference(_remoteLastStatus!) >
            const Duration(seconds: 4)) {
      return true;
    }
    // Wait for radio RX and decoded audio to clear; lost receive boundaries
    // fail closed rather than triggering an unexpected transmission.
    final state = BluetoothService().radioInstance(widget.deviceId)?.htStatus;
    if (state == null || state.isInRx || state.isInTx) return true;
    if (_remoteLastRx != null &&
        DateTime.now().difference(_remoteLastRx!) <
            const Duration(seconds: 1)) {
      return true;
    }
    // Don't key over a receive burst whose end marker hasn't arrived.
    if (_remoteRxBurst) return true;
    return false;
  }

  void _tick() {
    if (!mounted || !_running) return;
    // During our own transmission the normal UI readiness guard may report
    // "transmitting", so the caller excludes its own TX indicator.
    if (!widget.ready()) {
      _stop('Stopped — radio unavailable or locked');
      return;
    }
    final now = DateTime.now();
    if (_backgroundActive &&
        (_lastHeartbeat == null ||
            now.difference(_lastHeartbeat!) >= const Duration(seconds: 1))) {
      _lastHeartbeat = now;
      unawaited(_heartbeat());
    }
    if (_ends != null && !now.isBefore(_ends!)) {
      _stop("Scheduled shutdown");
      return;
    }
    if ((_pending || _remoteActive) &&
        (_lastRadioPoll == null ||
            now.difference(_lastRadioPoll!) >= const Duration(seconds: 1))) {
      _requestRadioStatus();
    }
    if (_pending && _watchdog != null && now.isAfter(_watchdog!)) {
      _stop('Stopped — audio engine timeout');
      return;
    }
    final ack = _ackQueued;
    if (ack != null && !_pending && !_starting) {
      final pcm = _ackPcm[ack.command];
      if (pcm == null || !ack.fits(now, _ends, pcm)) {
        _skipAck(ack);
      } else if (!_remoteChannelBusy && !_submitting) {
        unawaited(_send());
      } else {
        setState(() {});
      }
      return;
    }
    if (!_pending &&
        !_starting &&
        !_remotePaused &&
        _next != null &&
        !now.isBefore(_next!) &&
        !_remoteChannelBusy) {
      unawaited(_send());
    } else {
      setState(() {});
    }
  }

  String _spokenCallsign() {
    const digits = [
      'zero',
      'one',
      'two',
      'three',
      'four',
      'five',
      'six',
      'seven',
      'eight',
      'nine',
    ];
    final call = _call.text.trim().toUpperCase();
    if (!RegExp(r'^[A-Z0-9]{3,7}$').hasMatch(call) ||
        !RegExp(r'[0-9]').hasMatch(call)) {
      throw ArgumentError(
        'Enter a valid station callsign (letters and digits).',
      );
    }
    return call
        .split('')
        .map((c) => int.tryParse(c) == null ? c : digits[int.parse(c)])
        .join(' ');
  }

  String _voiceText() =>
      'This is ${_spokenCallsign()}. ${_message.text.trim()}';

  Future<void> _start(bool once, {bool remoteWait = false}) async {
    if (_loading ||
        !_confirmed ||
        _demoReleasing ||
        !widget.ready() ||
        _synthesizing ||
        _starting ||
        _running ||
        (_voicesLoading &&
            (_idMode != _FoxIdMode.cw ||
                (!once && _remoteEnabled && _remoteVoiceAck))))
      return;
    final timing = _readTiming();
    if (timing == null || !_validateRemote()) return;
    if (remoteWait && !_remoteEnabled) return;
    try {
      _spokenCallsign();
    } on ArgumentError catch (e) {
      _showSectionError(_FoxSettingsGroup.station, e.message.toString());
      return;
    }
    final generation = ++_generation;
    FocusScope.of(context).unfocus();
    setState(() {
      if (widget.demo) _armed = true;
      _starting = true;
      _single = once;
      _remoteActive = !once && _remoteEnabled;
      _ackPcm.clear();
      _ackQueued = null;
      _ackSending = null;
      _remotePaused = remoteWait;
      _remoteWaiting = remoteWait;
      _remoteParser = _remoteActive ? FoxRemoteParser(_remoteCode.text) : null;
      _resetRemoteReceive();
      _remoteNotice = null;
      _remoteLastStatus = null;
      _remoteStartDelay = timing.delay;
      _count = 0;
      _started = null;
      _status = 'Preparing';
    });
    try {
      final spokenMessage = _voiceText();
      final useAck = _remoteActive && _remoteVoiceAck;
      final voiceJson = _idMode != _FoxIdMode.cw || useAck
          ? _voiceForSynthesis()
          : null;
      final tx = timing.tx;
      final rx = timing.rx;
      final delay = timing.delay;
      final minutes = timing.minutes;
      await _stopPreview();
      if (!mounted || generation != _generation || !widget.ready()) return;
      _setMonitorMute(true);
      if (_screenOff && !widget.demo) {
        // Notification permission is requested before the hunt is armed/running.
        final permission = await Permission.notification.request();
        if (!mounted || generation != _generation) return;
        if (!permission.isGranted) {
          throw StateError(
            'Allow notifications for screen-off hunts, or turn off screen-off operation.',
          );
        }
        if (!widget.ready()) throw StateError('Radio unavailable');
        final started = await _hunt
            .invokeMethod<bool>('start')
            .timeout(const Duration(seconds: 10));
        if (!mounted || generation != _generation) {
          await _endService();
          return;
        }
        if (started != true)
          throw StateError('Unable to start background hunt service');
        _backgroundActive = true;
        _lastHeartbeat = null;
      }
      if (!mounted || generation != _generation || !widget.ready()) {
        _stop('Radio unavailable');
        return;
      }
      _txSeconds = tx;
      _rxSeconds = rx;
      _voicePcm = null;
      _started = null;
      setState(() {
        _running = true;
        _single = once;
        _count = 0;
        _next = null;
        _status = _idMode == _FoxIdMode.cw
            ? 'Preparing'
            : 'Generating voice ID';
      });
      if (_idMode != _FoxIdMode.cw) {
        final message = spokenMessage;
        if (_message.text.length > 240)
          throw ArgumentError('Announcement must be 240 characters or less.');
        _synthesizing = true;
        Uint8List? pcm;
        try {
          pcm = await TtsService.instance.synthesizeToPcm(
            message,
            voiceJson: voiceJson,
            rate: _speechRate,
            pitch: _speechPitch,
          );
        } finally {
          _synthesizing = false;
          if (mounted) setState(() {});
        }
        if (!mounted || !_running || generation != _generation) return;
        if (pcm == null || pcm.isEmpty)
          throw StateError(
            'Voice generation failed. Check Android text-to-speech settings or select CW.',
          );
        _voicePcm = pcm;
      }
      if (useAck) {
        setState(() => _status = 'Preparing voice acknowledgments');
        _synthesizing = true;
        try {
          final spoken = _spokenCallsign();
          for (final command in FoxRemoteCommand.values) {
            final pcm = await TtsService.instance.synthesizeToPcm(
              FoxRemoteAck.message(command, spoken),
              voiceJson: voiceJson,
              rate: _speechRate,
              pitch: _speechPitch,
            );
            if (!mounted || !_running || generation != _generation) return;
            if (pcm == null || pcm.isEmpty) {
              throw StateError(
                'Voice acknowledgment generation failed. Check text-to-speech or disable voice acknowledgments.',
              );
            }
            _ackPcm[command] = FoxRemoteAck.preparePcm(pcm);
          }
        } finally {
          _synthesizing = false;
          if (mounted) setState(() {});
        }
      }
      if (!mounted || !_running || generation != _generation) return;
      if (!widget.ready()) {
        _stop('Stopped - radio unavailable');
        return;
      }
      await _save();
      if (!mounted || !_running || generation != _generation) return;
      if (!widget.ready()) {
        _stop("Radio unavailable");
        return;
      }
      // Validate the waveform before scheduling anything.
      FoxWaveform.generate(
        callsign: _call.text,
        seconds: tx,
        sound: _sound,
        wpm: _wpm,
        voicePcm: _voicePcm,
        includeCw: _idMode != _FoxIdMode.voice,
      );
      setState(() {
        _running = true;
        _single = once;
        _count = 0;
        final now = DateTime.now();
        _next = remoteWait
            ? null
            : now.add(Duration(seconds: once ? 0 : delay));
        // An armed remote wait is bounded by shutdown just like an active hunt.
        _started = _next ?? now;
        _ends = once || minutes == 0
            ? null
            : _started!.add(Duration(minutes: minutes));
        _status = remoteWait
            ? 'Waiting for remote start'
            : once || delay == 0
            ? 'Preparing'
            : 'Delayed start';
      });
    } catch (e) {
      if (mounted && generation == _generation) {
        final message = e is StateError
            ? e.message.toString()
            : e is ArgumentError
            ? e.message.toString()
            : '$e';
        _stop(message);
      }
    } finally {
      if (mounted) setState(() => _starting = false);
    }
  }

  Future<void> _send() async {
    if (!_running ||
        _starting ||
        _demoReleasing ||
        !widget.ready() ||
        _pending ||
        _submitting ||
        (_remotePaused && _ackQueued == null) ||
        _remoteChannelBusy)
      return;
    final generation = _generation;
    if (_backgroundActive) {
      _submitting = true;
      final alive = await _checkService();
      _submitting = false;
      if (!mounted || !_running || generation != _generation) return;
      if (!alive || !widget.ready()) {
        _stop('Stopped - background service unavailable');
        return;
      }
    }
    // Remote pause or RX activity may have happened during the service check.
    if (_remoteChannelBusy || !_running || !_confirmed || _pending) return;
    final ack = _ackQueued;
    final now = DateTime.now();
    if (_ends != null && !now.isBefore(_ends!)) {
      _stop('Scheduled shutdown');
      return;
    }
    if (ack == null && (_remotePaused || _next == null || now.isBefore(_next!)))
      return;
    final reply = ack == null ? null : _ackPcm[ack.command];
    if (ack != null && (reply == null || !ack.fits(now, _ends, reply))) {
      _skipAck(ack);
      return;
    }
    // Leave time for the complete station ID and transport overhead.
    if (ack == null &&
        _ends != null &&
        DateTime.now()
            .add(Duration(seconds: _txSeconds + 25))
            .isAfter(_ends!)) {
      _stop('Scheduled shutdown - no time for another full transmission');
      return;
    }
    try {
      if (!widget.demo) {
        final radioState = BluetoothService()
            .radioInstance(widget.deviceId)
            ?.htStatus;
        if (radioState == null || radioState.isInTx) {
          _stop('Stopped - radio TX state unavailable or already transmitting');
          return;
        }
      }
      final pcm =
          reply ??
          FoxWaveform.generate(
            callsign: _call.text,
            seconds: _txSeconds,
            sound: _sound,
            wpm: _wpm,
            voicePcm: _voicePcm,
            includeCw: _idMode != _FoxIdMode.voice,
          );
      _resetRemoteReceive();
      setState(() {
        _ackSending = ack;
        _ackQueued = null;
        _jobSeconds = ack == null ? _txSeconds : FoxRemoteAck.seconds(pcm);
        _pending = true;
        _cycle = FoxCycleConfirmation();
        _lastRadioPoll = null;
        if (ack == null) _next = null;
        _status = ack == null
            ? 'Preparing audio'
            : 'Preparing voice acknowledgment';
        _watchdog = DateTime.now().add(Duration(seconds: _jobSeconds + 25));
      });
      if (widget.demo) {
        await _playDemo(pcm, generation);
        return;
      }
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'TransmitVoicePCM',
        data: {'data': pcm, 'playLocally': false, 'isBulkData': true},
        store: false,
      );
    } catch (e) {
      if (mounted && generation == _generation) _stop('Stopped - $e');
    }
  }

  Future<void> _playDemo(Uint8List pcm, int generation) async {
    final player = AudioPlayer();
    _demoPlayer = player;
    _demoDone = player.onPlayerComplete.listen((_) {
      if (!mounted ||
          generation != _generation ||
          _demoPlayer != player ||
          !_pending) {
        return;
      }
      _releaseDemo();
      _completeJob();
    });
    await player.play(
      BytesSource(FoxVoiceChoice.previewWav(pcm)),
      volume: 0.65,
    );
    if (!mounted || generation != _generation || _demoPlayer != player) return;
    setState(() {
      _cycle?.engineState(true);
      _cycle?.radioState(true);
      _txEnd = DateTime.now().add(
        Duration(
          milliseconds: (pcm.length * 1000 / (FoxWaveform.sampleRate * 2))
              .ceil(),
        ),
      );
      _status = _ackSending == null
          ? 'Simulated transmission'
          : 'Simulated acknowledgment';
    });
  }

  void _releaseDemo() {
    final player = _demoPlayer;
    if (player == null) return;
    _demoPlayer = null;
    _demoReleasing = true;
    final subscription = _demoDone;
    _demoDone = null;
    unawaited(() async {
      try {
        // Stop changes the requested player state before any pending play
        // can resume. Disposal also releases the native player.
        await player.stop();
      } catch (_) {
        /* attempt disposal even if stop failed */
      }
      try {
        await subscription?.cancel();
        await player.dispose();
      } catch (_) {
        /* local audio already released */
      } finally {
        _demoReleasing = false;
        if (mounted) setState(() {});
      }
    }());
  }

  void _simulateCommand(String input) {
    if (!widget.demo ||
        !_remoteListening ||
        _shutdownAcknowledgment ||
        _ackQueued != null) {
      return;
    }
    final parser = _remoteParser;
    if (parser == null) return;
    parser.reset();
    FoxRemoteCommand? command;
    for (final digit in input.trim().split('')) {
      final result = parser.add(digit);
      if (result != null) command = result;
    }
    parser.reset();
    _demoCommand.clear();
    if (command != null) {
      _remoteCommand(command);
    } else {
      setState(() => _remoteNotice = 'No valid command decoded');
    }
  }

  void _stop(String reason, {bool refresh = true}) {
    _generation++;
    final cancel = _pending;
    final endService = _backgroundActive || _starting;
    _backgroundActive = false;
    _running = false;
    _remoteActive = false;
    _remotePaused = false;
    _remoteWaiting = false;
    _ackQueued = null;
    _ackSending = null;
    _ackPcm.clear();
    _resetRemoteReceive();
    _remoteParser = null;
    _remoteNotice = null;
    _remoteLastStatus = null;
    _pending = false;
    _cycle = null;
    _lastRadioPoll = null;
    _next = null;
    _watchdog = null;
    _txEnd = null;
    _ends = null;
    _voicePcm = null;
    _armed = false;
    _status = reason;
    if (widget.demo) {
      if (refresh && mounted) _demoCommand.clear();
      _releaseDemo();
    } else if (cancel) {
      _broker.dispatch(
        deviceId: widget.deviceId,
        name: 'CancelVoiceTransmit',
        data: true,
        store: false,
      );
    }
    _setMonitorMute(false);
    if (endService && !widget.demo) unawaited(_endService());
    if (refresh && mounted) setState(() {});
  }

  @override
  void dispose() {
    _stop('Closed', refresh: false);
    WidgetsBinding.instance.removeObserver(this);
    _ticker?.cancel();
    _previewGeneration++;
    if (!widget.demo) _hunt.setMethodCallHandler(null);
    unawaited(_previewDone?.cancel() ?? Future<void>.value());
    unawaited(_previewPlayer.dispose());
    _broker.dispose();
    for (final c in [
      _call,
      _tx,
      _rx,
      _delay,
      _duration,
      _message,
      _remoteCode,
      _demoCommand,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool numeric = true,
  }) => TextField(
    enabled: !_running && !_starting,
    controller: controller,
    keyboardType: numeric ? TextInputType.number : TextInputType.text,
    textCapitalization: TextCapitalization.characters,
    decoration: InputDecoration(
      labelText: label,
      border: const OutlineInputBorder(),
    ),
  );

  bool get canOpenDiagnostics =>
      !widget.demo &&
      !_loading &&
      !_running &&
      !_starting &&
      !_synthesizing &&
      !_previewing &&
      !_pending &&
      !_submitting;

  bool get canExitDemo =>
      widget.demo &&
      !_loading &&
      !_running &&
      !_starting &&
      !_demoReleasing &&
      !_synthesizing &&
      !_previewing &&
      !_pending &&
      !_submitting;

  Future<void> openDiagnostics() async {
    // Check again at tap time, even if the parent app bar has not rebuilt yet.
    if (!mounted || !canOpenDiagnostics) return;
    setState(() => _armed = false);
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => FoxExperimentalScreen(
          deviceId: widget.ready() ? widget.deviceId : null,
          radioConnected: true,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_running || (_starting && _armed)) {
      return PopScope(
        canPop: false,
        child: FoxHuntScreen(
          callsign: _call.text.trim().toUpperCase(),
          status: _status,
          isTest: _single,
          radioKeyed: _cycle?.radioKeyed == true && _pending,
          count: _count,
          now: DateTime.now(),
          started: _started,
          shutdown: _ends,
          phaseDeadline:
              _txEnd ??
              (_ackQueued != null || _ackSending != null ? null : _next),
          phaseLabel: _txEnd != null
              ? (widget.demo ? 'Audio remaining' : 'TX timer (planned)')
              : _status == 'Delayed start'
              ? 'Starts in'
              : _status == 'Standby'
              ? 'Next transmission in'
              : 'Starts in',
          remoteStatus: _remoteActive
              ? _shutdownAcknowledgment
                    ? 'Shutdown accepted - final reply only'
                    : _ackQueued != null
                    ? 'DTMF reply waiting for clear channel'
                    : _remoteListening
                    ? (_next != null &&
                              !DateTime.now().isBefore(_next!) &&
                              _remoteChannelBusy
                          ? 'DTMF listening - waiting for clear channel'
                          : (widget.demo
                                ? 'Simulated DTMF input ready'
                                : 'DTMF listening'))
                    : 'DTMF waiting — not listening during TX/preparation'
              : null,
          remoteNotice: _remoteNotice,
          paused: _remotePaused,
          demo: widget.demo,
          demoControls: widget.demo && _remoteActive
              ? Column(
                  children: [
                    TextField(
                      controller: _demoCommand,
                      enabled:
                          _remoteListening &&
                          !_shutdownAcknowledgment &&
                          _ackQueued == null,
                      keyboardType: TextInputType.visiblePassword,
                      inputFormatters: [
                        FilteringTextInputFormatter.allow(RegExp(r'[0-9*#]')),
                      ],
                      maxLength: 12,
                      decoration: const InputDecoration(
                        labelText: 'Simulated DTMF command',
                        hintText: '*code*1#',
                      ),
                    ),
                    OutlinedButton(
                      onPressed:
                          _remoteListening &&
                              !_shutdownAcknowledgment &&
                              _ackQueued == null
                          ? () => _simulateCommand(_demoCommand.text)
                          : null,
                      child: const Text('Send simulated command'),
                    ),
                  ],
                )
              : null,
          onStop: () => _stop('Stopped by operator'),
        ),
      );
    }
    final launchControls = Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!widget.demo)
          Material(
            color: _armed
                ? Theme.of(context).colorScheme.primaryContainer
                : Theme.of(context).colorScheme.surfaceContainerHighest,
            shape: RoundedRectangleBorder(
              borderRadius: BorderRadius.circular(12),
              side: BorderSide(
                color: _armed
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outline,
                width: 2,
              ),
            ),
            clipBehavior: Clip.antiAlias,
            child: CheckboxListTile(
              contentPadding: const EdgeInsets.symmetric(
                horizontal: 12,
                vertical: 10,
              ),
              controlAffinity: ListTileControlAffinity.leading,
              checkboxScaleFactor: 1.6,
              title: const Text(
                'Radio setup confirmed - authorized and ready to transmit',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
              subtitle: const Text(
                'I confirm that the station is authorized to operate and the frequency, power and station ID are appropriate.',
              ),
              value: _armed,
              onChanged: _running || _starting
                  ? null
                  : (v) => setState(() => _armed = v ?? false),
            ),
          ),
        if (_remoteEnabled) ...[
          const SizedBox(height: 8),
          OutlinedButton.icon(
            onPressed:
                !_starting &&
                    !_demoReleasing &&
                    _confirmed &&
                    widget.ready() &&
                    !_synthesizing &&
                    !_previewing &&
                    (!_voicesLoading || !_voiceControls)
                ? () => _start(false, remoteWait: true)
                : null,
            icon: const Icon(Icons.hearing),
            label: Text(
              widget.demo
                  ? 'Simulate remote start'
                  : 'Arm and wait for remote start',
            ),
          ),
        ],
      ],
    );
    Widget content({required bool pinLaunch}) => SizedBox(
      width: double.infinity,
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Card(
              child: Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  children: [
                    Text(
                      _status,
                      textAlign: TextAlign.center,
                      style: Theme.of(context).textTheme.titleMedium,
                    ),
                    if (_count > 0) Text('Completed cycles: $_count'),
                  ],
                ),
              ),
            ),
            Align(
              alignment: Alignment.centerRight,
              child: TextButton.icon(
                onPressed: _toggleAllSections,
                icon: Icon(
                  _allCollapsed ? Icons.unfold_more : Icons.unfold_less,
                ),
                label: Text(_allCollapsed ? 'Expand all' : 'Collapse all'),
              ),
            ),
            _section(
              _FoxSettingsGroup.station,
              summary:
                  '${_call.text.trim().isEmpty ? 'No callsign entered' : _call.text.trim().toUpperCase()} • ${_sound.label}',
              children: [
                FoxSettingsPair(
                  firstFlex: 2,
                  secondFlex: 3,
                  first: _field('Callsign', _call, numeric: false),
                  second: DropdownButtonFormField<FoxSound>(
                    initialValue: _sound,
                    isExpanded: true,
                    decoration: const InputDecoration(
                      labelText: 'Sound pattern',
                      border: OutlineInputBorder(),
                    ),
                    items: FoxSound.values
                        .map(
                          (s) => DropdownMenuItem(
                            value: s,
                            child: Text(
                              s.label,
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    selectedItemBuilder: (context) => FoxSound.values
                        .map(
                          (s) => Align(
                            alignment: Alignment.centerLeft,
                            child: Text(
                              s == FoxSound.random ? 'Random / TX' : s.label,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: _running || _starting
                        ? null
                        : (s) => setState(() => _sound = s!),
                  ),
                ),
                const SizedBox(height: 8),
                OutlinedButton.icon(
                  onPressed: _running || _starting ? null : _preview,
                  icon: Icon(_previewing ? Icons.stop : Icons.volume_up),
                  label: Text(
                    _previewing ? 'Stop preview' : 'Preview siren (no TX)',
                  ),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<_FoxIdMode>(
                  initialValue: _idMode,
                  decoration: const InputDecoration(
                    labelText: 'ID mode',
                    border: OutlineInputBorder(),
                  ),
                  items: const [
                    DropdownMenuItem(
                      value: _FoxIdMode.voice,
                      child: Text('Voice'),
                    ),
                    DropdownMenuItem(value: _FoxIdMode.cw, child: Text('CW')),
                    DropdownMenuItem(
                      value: _FoxIdMode.both,
                      child: Text('Voice + CW'),
                    ),
                  ],
                  onChanged: _running || _starting || _synthesizing
                      ? null
                      : (mode) => setState(() => _idMode = mode!),
                ),
                if (_idMode != _FoxIdMode.voice)
                  Row(
                    children: [
                      Text('CW ID: $_wpm WPM'),
                      Expanded(
                        child: Slider(
                          value: _wpm.toDouble(),
                          min: 10,
                          max: 20,
                          divisions: 10,
                          onChanged: _running || _starting
                              ? null
                              : (v) => setState(() => _wpm = v.round()),
                        ),
                      ),
                    ],
                  ),
              ],
            ),
            _section(
              _FoxSettingsGroup.timers,
              summary:
                  '${_tx.text}s TX / ${_rx.text}s standby • ${_delay.text}s delay • ${_duration.text == '0' ? 'Continuous' : '${_duration.text} min shutdown'}',
              children: [
                FoxSettingsPair(
                  first: _field('TX (s)', _tx),
                  second: _field('Standby (s)', _rx),
                ),
                const SizedBox(height: 12),
                FoxSettingsPair(
                  first: _field('Start delay (s)', _delay),
                  second: _field('Shutdown (min)', _duration),
                ),
                const Padding(
                  padding: EdgeInsets.only(top: 4),
                  child: Text(
                    'Whole minutes; 0 = continuous',
                    textAlign: TextAlign.end,
                    style: TextStyle(fontSize: 12),
                  ),
                ),
              ],
            ),
            if (_idMode != _FoxIdMode.cw)
              _section(
                _FoxSettingsGroup.message,
                summary: _message.text.trim().isEmpty
                    ? 'Station ID only'
                    : _message.text.trim(),
                children: [
                  TextField(
                    controller: _message,
                    enabled: !_running && !_starting && !_synthesizing,
                    maxLength: 240,
                    minLines: 2,
                    maxLines: 5,
                    decoration: const InputDecoration(
                      labelText: 'Optional voice announcement',
                      hintText:
                          'Example: Amateur radio transmitter hunt. Good luck!',
                      helperText:
                          'Callsign added automatically. Blank = ID only.',
                      helperMaxLines: 2,
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
            if (_voiceControls)
              _section(
                _FoxSettingsGroup.voice,
                summary: _selectedVoice.isEmpty
                    ? 'System default'
                    : 'Custom installed voice',
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: DropdownButtonFormField<String>(
                          key: ValueKey(
                            'voice:$_selectedVoice:${_installedVoices.length}:$_voicesLoading',
                          ),
                          initialValue: _selectedVoice,
                          isExpanded: true,
                          decoration: const InputDecoration(
                            labelText: 'Installed voice',
                            border: OutlineInputBorder(),
                          ),
                          items: [
                            const DropdownMenuItem(
                              value: '',
                              child: Text('System default'),
                            ),
                            if (_selectedVoice.isNotEmpty &&
                                !_installedVoices.any(
                                  (v) => v.key == _selectedVoice,
                                ))
                              DropdownMenuItem(
                                value: _selectedVoice,
                                enabled: false,
                                child: Text(
                                  _voicesLoading
                                      ? 'Loading saved voice...'
                                      : 'Saved voice unavailable',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ..._installedVoices.map(
                              (v) => DropdownMenuItem(
                                value: v.key,
                                child: Text(
                                  v.label,
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ),
                          ],
                          onChanged:
                              _running ||
                                  _starting ||
                                  _synthesizing ||
                                  _previewing ||
                                  _voicesLoading
                              ? null
                              : (v) {
                                  if (v != null)
                                    setState(() => _selectedVoice = v);
                                },
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh installed voices',
                        onPressed:
                            _running ||
                                _starting ||
                                _synthesizing ||
                                _previewing ||
                                _voicesLoading
                            ? null
                            : _refreshVoices,
                        icon: const Icon(Icons.refresh),
                      ),
                    ],
                  ),
                  if (_voicesLoading)
                    const Padding(
                      padding: EdgeInsets.only(top: 3),
                      child: LinearProgressIndicator(),
                    ),
                  if (_voicesLoaded && _installedVoices.isEmpty)
                    const Text(
                      'No offline voices found. Download a voice in Android text-to-speech settings.',
                      style: TextStyle(fontSize: 12),
                    ),
                  const SizedBox(height: 8),
                  OutlinedButton.icon(
                    onPressed:
                        _running || _starting || _synthesizing || _voicesLoading
                        ? null
                        : _previewVoice,
                    icon: Icon(
                      _previewing ? Icons.stop : Icons.record_voice_over,
                    ),
                    label: Text(
                      _previewing ? 'Stop preview' : 'Preview voice (no TX)',
                    ),
                  ),
                  Row(
                    children: [
                      const Text('Speech rate'),
                      Expanded(
                        child: Slider(
                          value: _speechRate,
                          min: 0.3,
                          max: 0.7,
                          divisions: 8,
                          label: _speechRate.toStringAsFixed(2),
                          onChanged: _running || _starting
                              ? null
                              : (v) => setState(() => _speechRate = v),
                        ),
                      ),
                    ],
                  ),
                  Row(
                    children: [
                      const Text('Voice pitch'),
                      Expanded(
                        child: Slider(
                          value: _speechPitch,
                          min: 0.7,
                          max: 1.3,
                          divisions: 6,
                          label: _speechPitch.toStringAsFixed(2),
                          onChanged: _running || _starting
                              ? null
                              : (v) => setState(() => _speechPitch = v),
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            _section(
              _FoxSettingsGroup.dtmf,
              summary: !_remoteEnabled
                  ? 'Disabled'
                  : _remoteVoiceAck
                  ? 'Enabled • Voice acknowledgments on'
                  : 'Enabled • Voice acknowledgments off',
              children: [
                SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title: const Text('Enable remote commands'),
                  subtitle: const Text(
                    'Listen during standby or remote pause. Local STOP always disarms.',
                  ),
                  value: _remoteEnabled,
                  onChanged: _starting || _running
                      ? null
                      : (value) {
                          setState(() => _remoteEnabled = value);
                        },
                ),
                if (_remoteEnabled) ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Voice command acknowledgments'),
                    subtitle: const Text(
                      'Speak the callsign and command result after the channel clears. Local STOP never replies.',
                    ),
                    value: _remoteVoiceAck,
                    onChanged: _starting || _running
                        ? null
                        : (value) => setState(() => _remoteVoiceAck = value),
                  ),
                  TextField(
                    controller: _remoteCode,
                    keyboardType: TextInputType.number,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly],
                    maxLength: 8,
                    obscureText: true,
                    decoration: const InputDecoration(
                      labelText: 'DTMF access code (4–8 digits)',
                      helperText:
                          'Set your own code. DTMF can be heard and replayed.',
                      helperMaxLines: 2,
                    ),
                  ),
                  const Text(
                    'Start / resume: *code*1#\nPause: *code*2#\nShutdown: *code*0#',
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Shutdown timer continues while paused.',
                    style: TextStyle(fontSize: 12),
                  ),
                ],
              ],
            ),
            _section(
              _FoxSettingsGroup.setup,
              summary: widget.demo
                  ? 'Simulation - no radio TX'
                  : (_screenOff
                        ? 'Screen-off operation enabled'
                        : 'Keep screen on'),
              children: [
                if (widget.demo)
                  const Text(
                    'Demo plays audio on your device without radio control. Disconnect external radio audio cables or VOX equipment. Keep the screen on. Demo settings are saved separately.',
                  )
                else ...[
                  SwitchListTile(
                    contentPadding: EdgeInsets.zero,
                    title: const Text('Continue with screen off'),
                    subtitle: const Text(
                      'Requires an active hunt notification.',
                    ),
                    value: _screenOff,
                    onChanged: _running || _starting
                        ? null
                        : (v) => setState(() => _screenOff = v),
                  ),
                  const SizedBox(height: 8),
                  const Text(
                    'Set the radio TX timeout as a backup. Fox Beacon stops on radio disconnect.',
                  ),
                ],
              ],
            ),
            if (!widget.standalone)
              TextButton.icon(
                onPressed: canOpenDiagnostics ? openDiagnostics : null,
                icon: const Icon(Icons.science_outlined),
                label: const Text('Experimental tools'),
              ),
            if (!pinLaunch) launchControls,
          ],
        ),
      ),
    );
    final actions = <Widget>[
      TextButton(
        onPressed: _running || _starting ? null : () => _save(notify: true),
        child: const Text('Save'),
      ),
      OutlinedButton(
        onPressed:
            !_starting &&
                !_demoReleasing &&
                _confirmed &&
                widget.ready() &&
                !_synthesizing &&
                !_previewing &&
                (!_voicesLoading || _idMode == _FoxIdMode.cw)
            ? () => _start(true)
            : null,
        child: const Text('Test'),
      ),
      FilledButton(
        onPressed:
            !_starting &&
                !_demoReleasing &&
                _confirmed &&
                widget.ready() &&
                !_synthesizing &&
                !_previewing &&
                (!_voicesLoading || !_voiceControls)
            ? () => _start(false)
            : null,
        child: const Text('Start'),
      ),
    ];
    return PopScope(
      canPop: !_running && !_starting,
      child: LayoutBuilder(
        builder: (context, constraints) {
          // On short screens or with the keyboard open, keep the confirmation
          // reachable in the scroll view rather than crowding the editor.
          final pinLaunch =
              MediaQuery.viewInsetsOf(context).bottom == 0 &&
              constraints.maxHeight >= 460 &&
              constraints.maxWidth >= 320 &&
              MediaQuery.textScalerOf(context).scale(14) <= 19;
          return Column(
            children: [
              Expanded(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 16),
                  child: content(pinLaunch: pinLaunch),
                ),
              ),
              if (pinLaunch && (!widget.demo || _remoteEnabled))
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 4),
                  child: launchControls,
                ),
              Material(
                color: Theme.of(context).colorScheme.surfaceContainerHigh,
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                    children: actions,
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}
