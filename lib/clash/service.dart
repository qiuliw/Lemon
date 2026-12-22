import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:fl_clash/clash/interface.dart';
import 'package:fl_clash/clash/windows_core_channel.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/models/core.dart';
import 'package:fl_clash/state.dart';

class ClashService extends ClashHandlerInterface {
  static ClashService? _instance;

  Completer<ServerSocket> serverCompleter = Completer();

  Completer<Socket> socketCompleter = Completer();

  bool isStarting = false;

  Process? process;
  WindowsCoreChannel? _windowsChannel;
  Future<void>? _windowsStarting;
  bool _helperOwnsWindowsCore = false;

  factory ClashService() {
    _instance ??= ClashService._internal();
    return _instance!;
  }

  ClashService._internal() {
    if (!Platform.isWindows) {
      _initServer();
      reStart();
    }
  }

  _initServer() async {
    runZonedGuarded(
      () async {
        final address = InternetAddress(
          unixSocketPath,
          type: InternetAddressType.unix,
        );
        await _deleteSocketFile();
        final server = await ServerSocket.bind(address, 0, shared: true);
        serverCompleter.complete(server);
        await for (final socket in server) {
          await _destroySocket();
          socketCompleter.complete(socket);
          socket
              .transform(uint8ListToListIntConverter)
              .transform(utf8.decoder)
              .transform(LineSplitter())
              .listen((data) {
            handleResult(ActionResult.fromJson(json.decode(data.trim())));
          });
        }
      },
      (error, stack) {
        commonPrint.log(error.toString());
        if (error is SocketException) {
          globalState.showNotifier(error.toString());
          // globalState.appController.restartCore();
        }
      },
    );
  }

  @override
  reStart() async {
    if (Platform.isWindows) return _ensureWindowsCore(restart: true);
    if (isStarting == true) {
      return;
    }
    isStarting = true;
    socketCompleter = Completer();
    if (process != null) {
      await shutdown();
    }
    final serverSocket = await serverCompleter.future;
    final arg = serverSocket.address.address;
    process = await Process.start(appPath.corePath, [arg]);
    process?.stdout.listen((_) {});
    process?.stderr.listen((e) {
      final error = utf8.decode(e);
      if (error.isNotEmpty) {
        commonPrint.log(error);
      }
    });
    isStarting = false;
  }

  Future<void> _ensureWindowsCore({bool restart = false}) {
    final starting = _windowsStarting;
    if (starting != null) return starting;
    if (!restart && _windowsChannel?.isOpen == true) return Future.value();
    return _windowsStarting = _openWindowsCore().whenComplete(() {
      _windowsStarting = null;
    });
  }

  Future<void> _openWindowsCore() async {
    await _closeWindowsCore();
    final channel = await WindowsCoreChannel.open();
    try {
      int? pid;
      if (await system.checkIsAdmin()) {
        pid = await request.startCoreByHelper(channel.address);
        _helperOwnsWindowsCore = true;
        if (pid == null) {
          // A timed-out start may still have spawned a process. Only retry
          // directly after the helper confirms that it has stopped it.
          if (!await request.stopCoreByHelper()) {
            throw StateError('Windows helper could not confirm core shutdown');
          }
          _helperOwnsWindowsCore = false;
        }
      }
      if (pid == null) {
        process = await Process.start(appPath.corePath, [channel.address]);
        process!.stdout.drain<void>();
        process!.stderr.transform(utf8.decoder).listen(commonPrint.log);
        pid = process!.pid;
      }
      await channel.attach(pid, (line) {
        handleResult(ActionResult.fromJson(json.decode(line)));
      });
      _windowsChannel = channel;
    } catch (_) {
      await channel.close();
      await _closeWindowsCore();
      rethrow;
    }
  }

  Future<void> _closeWindowsCore() async {
    final channel = _windowsChannel;
    _windowsChannel = null;
    await channel?.close();
    process?.kill();
    process = null;
    if (_helperOwnsWindowsCore) {
      if (!await request.stopCoreByHelper()) {
        throw StateError('Windows helper could not stop the core');
      }
      _helperOwnsWindowsCore = false;
    }
  }

  @override
  destroy() async {
    if (Platform.isWindows) return shutdown();
    final server = await serverCompleter.future;
    await server.close();
    await _deleteSocketFile();
    return true;
  }

  @override
  sendMessage(String message) async {
    if (Platform.isWindows) {
      await _ensureWindowsCore();
      _windowsChannel!.send(message);
      return;
    }
    final socket = await socketCompleter.future;
    socket.writeln(message);
  }

  _deleteSocketFile() async {
    if (!Platform.isWindows) {
      final file = File(unixSocketPath);
      if (await file.exists()) {
        await file.delete();
      }
    }
  }

  _destroySocket() async {
    if (socketCompleter.isCompleted) {
      final lastSocket = await socketCompleter.future;
      await lastSocket.close();
      socketCompleter = Completer();
    }
  }

  @override
  shutdown() async {
    if (Platform.isWindows) {
      try {
        await _windowsStarting;
      } finally {
        await _closeWindowsCore();
      }
      return true;
    }
    await _destroySocket();
    process?.kill();
    process = null;
    return true;
  }

  @override
  Future<bool> preload() async {
    if (Platform.isWindows) return true;
    await serverCompleter.future;
    return true;
  }
}

final clashService = system.isDesktop ? ClashService() : null;
