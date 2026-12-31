import 'dart:async';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../radio/fox_dtmf_decoder.dart';
import '../services/data_broker_client.dart';

/// A receive-only diagnostic. No audio commands or PTT are dispatched here.
class FoxDtmfDiagnostic extends StatefulWidget {
  const FoxDtmfDiagnostic({super.key, required this.deviceId});
  final int deviceId;

  @override
  State<FoxDtmfDiagnostic> createState() => _FoxDtmfDiagnosticState();
}

class _FoxDtmfDiagnosticState extends State<FoxDtmfDiagnostic>
    with WidgetsBindingObserver {
  final _broker = DataBrokerClient();
  final _decoder = FoxDtmfDecoder();
  Timer? _refresh;
  bool _listening = false;
  int _bytes = 0, _packets = 0, _bursts = 0;
  String _digits = '';
  String _status = 'Ready to listen. No transmission will be started.';

  bool get _available =>
      _broker.getValue<String>(widget.deviceId, 'State') == 'Connected' &&
      _broker.getValue<bool>(widget.deviceId, 'AudioState') == true;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _broker.subscribe(
      deviceId: widget.deviceId,
      name: 'AudioDataAvailable',
      callback: _audio,
    );
    _broker.subscribe(
      deviceId: widget.deviceId,
      name: 'AudioDataStart',
      callback: _boundary,
    );
    _broker.subscribe(
      deviceId: widget.deviceId,
      name: 'AudioDataEnd',
      callback: _boundary,
    );
    _refresh = Timer.periodic(const Duration(milliseconds: 500), (_) {
      if (!mounted) return;
      if (_listening && !_available) {
        _stop('Stopped — radio or receive audio disconnected.');
      } else {
        setState(() {});
      }
    });
  }

  void _boundary(int id, String name, Object? data) {
    if (!_listening) return;
    _decoder.reset();
    if (name == 'AudioDataStart' && data is Map && data['transmit'] == false) {
      _bursts++;
    }
  }

  void _audio(int id, String name, Object? data) {
    if (!_listening || !_available || data is! Map) return;
    // Ignore TX audio/echo (or any packet not explicitly marked RX).
    if (data['transmit'] != false) {
      _decoder.reset();
      return;
    }
    final bytes = data['data'];
    if (bytes is! Uint8List) return;
    final offset = data['offset'] is int ? data['offset'] as int : 0;
    final length = data['length'] is int
        ? data['length'] as int
        : bytes.length - offset;
    if (offset < 0 || length <= 0 || offset + length > bytes.length) {
      _decoder.reset();
      return;
    }
    _bytes += length;
    _packets++;
    final found = _decoder.addPcm(bytes, offset: offset, length: length);
    if (found.isNotEmpty && mounted) {
      setState(() {
        _digits += found.join();
        if (_digits.length > 256)
          _digits = _digits.substring(_digits.length - 256);
      });
    }
  }

  void _start() {
    if (!_available) return;
    _decoder.reset();
    _setMonitorMute(true);
    setState(() {
      _listening = true;
      _status = 'Listening for DTMF. Phone RX monitor muted.';
    });
  }

  void _setMonitorMute(bool muted) {
    _broker.dispatch(
      deviceId: widget.deviceId,
      name: 'SetFoxMonitorMute',
      data: muted,
      store: false,
    );
  }

  void _stop([String status = 'Listening stopped.']) {
    _decoder.reset();
    if (_listening) _setMonitorMute(false);
    if (!mounted) return;
    setState(() {
      _listening = false;
      _status = status;
    });
  }

  void _clear() {
    _decoder.reset();
    setState(() {
      _digits = '';
      _bytes = 0;
      _packets = 0;
      _bursts = 0;
    });
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (_listening && state != AppLifecycleState.resumed) {
      _stop('Listening stopped — app moved to background.');
    }
  }

  @override
  void dispose() {
    _refresh?.cancel();
    if (_listening) _setMonitorMute(false);
    _broker.dispose();
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  String get _report =>
      'Fox Beacon 1.0.0 in-house — DTMF receive diagnostic\n'
      '32 kHz PCM16 (radio audio only)\n'
      'Received packets: $_packets\n'
      'Received audio: ${(_bytes / 64000).toStringAsFixed(1)} seconds\n'
      'Receive bursts: $_bursts\n'
      'Decoded keys (last 256): ${_digits.isEmpty ? "(none)" : _digits}\n'
      'No transmit commands sent.';

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('DTMF receive test')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Connect your receiving radio, then transmit keypad tones from another radio on the same test frequency. This diagnostic only displays received digits; it does not control PTT or start a hunt.',
          ),
          const SizedBox(height: 16),
          FilledButton.icon(
            onPressed: _listening
                ? () => _stop()
                : _available
                ? _start
                : null,
            icon: Icon(_listening ? Icons.stop : Icons.hearing),
            label: Text(
              _listening ? 'Stop listening' : 'Start listening (no TX)',
            ),
          ),
          const SizedBox(height: 8),
          Text(
            _available
                ? _status
                : 'Radio audio unavailable. Return to settings and reconnect.',
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: 16),
          Card(
            child: Padding(
              padding: const EdgeInsets.all(18),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  const Text('Decoded keypad digits'),
                  const SizedBox(height: 12),
                  SelectableText(
                    _digits.isEmpty ? 'Waiting for digits' : _digits,
                    style: Theme.of(context).textTheme.headlineSmall?.copyWith(
                      fontFamily: 'monospace',
                    ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    'RX packets: $_packets • Audio: ${(_bytes / 64000).toStringAsFixed(1)} s • Bursts: $_bursts',
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _clear,
            icon: const Icon(Icons.delete_sweep),
            label: const Text('Clear results'),
          ),
          OutlinedButton.icon(
            onPressed: () async {
              await Clipboard.setData(ClipboardData(text: _report));
              if (context.mounted)
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Diagnostic report copied')),
                );
            },
            icon: const Icon(Icons.copy),
            label: const Text('Copy diagnostic report'),
          ),
          const SizedBox(height: 12),
          const Text(
            'Try 123456789*0#, and then try repeated digits such as 112233. Leave a short gap between presses. Use only test digits, not an actual access code.',
          ),
        ],
      ),
    ),
  );
}
