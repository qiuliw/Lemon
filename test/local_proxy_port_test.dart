import 'dart:io';

import 'package:fl_clash/common/local_proxy_port.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('leaves an occupied proxy listener in place and chooses another port',
      () async {
    final existing = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
    addTearDown(existing.close);

    final port = await availableMixedPort(existing.port);
    expect(port, isNot(existing.port));

    final next = await ServerSocket.bind(InternetAddress.anyIPv4, port);
    addTearDown(next.close);
    final client =
        await Socket.connect(InternetAddress.loopbackIPv4, existing.port);
    client.destroy();
  });
}
