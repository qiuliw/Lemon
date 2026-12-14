import 'dart:io';

Future<int> availableMixedPort(int preferredPort) async {
  ServerSocket socket;
  try {
    socket = await ServerSocket.bind(InternetAddress.anyIPv4, preferredPort);
  } on SocketException {
    socket = await ServerSocket.bind(InternetAddress.anyIPv4, 0);
  }
  try {
    return socket.port;
  } finally {
    await socket.close();
  }
}
