import 'dart:io';

import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/state.dart';

class FlClashHttpOverrides extends HttpOverrides {
  static String handleFindProxy(Uri url) {
    if ([localhost].contains(url.host)) {
      return "DIRECT";
    }
    if (globalState.appState.runTime == null) return "DIRECT";
    final port = system.isDesktop
        ? (globalState.appController.activeMixedPort ?? 0)
        : globalState.config.patchClashConfig.mixedPort;
    return port > 0 ? "PROXY $localhost:$port" : "DIRECT";
  }

  @override
  HttpClient createHttpClient(SecurityContext? context) {
    final client = super.createHttpClient(context);
    client.badCertificateCallback = (_, __, ___) => true;
    // Control-plane requests, including subscription lookup, start directly.
    client.findProxy = (_) => "DIRECT";
    return client;
  }
}
