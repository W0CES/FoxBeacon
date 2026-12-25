import 'dart:typed_data';
import '../lib/radio/dtmf_engine.dart';
import '../lib/radio/fox_dtmf_decoder.dart';
import '../lib/radio/fox_remote_parser.dart';

void expect(bool condition, String label) {
  if (!condition) throw StateError(label);
  print('PASS: $label');
}

List<FoxRemoteCommand> feed(
  FoxRemoteParser parser,
  String digits, {
  int start = 0,
}) {
  final result = <FoxRemoteCommand>[];
  var time = start;
  for (final digit in digits.split('')) {
    final action = parser.add(digit, atMs: time);
    if (action != null) result.add(action);
    time += 150;
  }
  return result;
}

void main() {
  for (final code in ['', '123', '123456789', '12a4', '*1234']) {
    expect(!FoxRemoteParser.validCode(code), 'Reject invalid code $code');
  }
  expect(FoxRemoteParser.validCode('0089'), 'Leading zeros allowed');
  final p = FoxRemoteParser('4826');
  expect(feed(p, '*4826*1#').single == FoxRemoteCommand.resume, 'Start/resume');
  expect(feed(p, '*4826*2#').single == FoxRemoteCommand.pause, 'Pause');
  expect(feed(p, '*4826*0#').single == FoxRemoteCommand.shutdown, 'Shutdown');
  for (final input in [
    '4826*1#',
    '*1234*1#',
    '*4826*3#',
    '*4826*1',
    '*4826*1*',
    '123456789*0#',
  ]) {
    p.reset();
    expect(feed(p, input).isEmpty, 'Reject malformed or wrong command $input');
  }
  p.reset();
  expect(
    feed(p, '*482').isEmpty && feed(p, '6*1#', start: 10000).isEmpty,
    'Expired partial frame cannot trigger TX',
  );
  p.reset();
  feed(p, '*4826*');
  p.reset();
  expect(feed(p, '1#').isEmpty, 'Stop/TX reset clears partial command');
  expect(feed(p, '*4826*2#*4826*1#').length == 2, 'Separate complete frames');
  final decoder = FoxDtmfDecoder();
  final actualParser = FoxRemoteParser('4826');
  final wire = DtmfEngine.generateDtmfPcm('*4826*2#');
  final pcm = ByteData(wire.length * 2);
  for (var i = 0; i < wire.length; i++) {
    pcm.setInt16(i * 2, (wire[i] - 128) * 200, Endian.little);
  }
  final bytes = pcm.buffer.asUint8List();
  final received = <FoxRemoteCommand>[];
  for (var i = 0; i < bytes.length; i += 640) {
    final size = bytes.length - i < 640 ? bytes.length - i : 640;
    for (final digit in decoder.addPcm(bytes, offset: i, length: size)) {
      final command = actualParser.add(digit);
      if (command != null) received.add(command);
    }
  }
  expect(
    received.length == 1 && received.single == FoxRemoteCommand.pause,
    'Streamed audio to decoded remote command',
  );
  final actualClock = FoxRemoteParser('4826');
  expect(!actualClock.hasPendingFrame, 'Idle parser does not delay TX');
  actualClock.add('*');
  expect(actualClock.hasPendingFrame, 'Partial frame delays TX');
  actualClock.reset();
  expect(!actualClock.hasPendingFrame, 'Reset releases frame hold');
}
