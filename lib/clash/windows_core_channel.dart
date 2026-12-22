import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:fl_clash/common/common.dart';

class WindowsCoreChannel {
  WindowsCoreChannel._(this.address, this._bridge)
    : _lines = StreamIterator(
        _bridge.stdout.transform(utf8.decoder).transform(const LineSplitter()),
      ) {
    _bridge.stderr.transform(utf8.decoder).listen(commonPrint.log);
  }

  final String address;
  final Process _bridge;
  final StreamIterator<String> _lines;
  bool isOpen = true;

  static Future<WindowsCoreChannel> open() async {
    final random = Random.secure();
    final suffix = List.generate(
      16,
      (_) => random.nextInt(256),
    ).map((byte) => byte.toRadixString(16).padLeft(2, '0')).join();
    final address = '${r'\\.\pipe\MiliCore_'}$suffix';
    final bridge = await Process.start(appPath.helperPath, [
      '--pipe-bridge',
      address,
    ]);
    final channel = WindowsCoreChannel._(address, bridge);
    try {
      await channel._expect('READY');
      return channel;
    } catch (_) {
      await channel.close();
      rethrow;
    }
  }

  Future<void> _expect(String marker) async {
    if (!await _lines.moveNext().timeout(const Duration(seconds: 10)) ||
        _lines.current != marker) {
      throw StateError('Windows core channel could not reach $marker');
    }
  }

  Future<void> attach(int pid, void Function(String) onMessage) async {
    _bridge.stdin.writeln(pid);
    await _bridge.stdin.flush();
    await _expect('CONNECTED');
    unawaited(_read(onMessage));
  }

  Future<void> _read(void Function(String) onMessage) async {
    try {
      while (await _lines.moveNext()) {
        onMessage(_lines.current);
      }
    } catch (error) {
      commonPrint.log('Windows core channel: $error');
    } finally {
      isOpen = false;
    }
  }

  void send(String message) {
    if (!isOpen) throw StateError('Windows core channel disconnected');
    _bridge.stdin.writeln(message);
  }

  Future<void> close() async {
    isOpen = false;
    _bridge.kill();
    await _lines.cancel();
  }
}
