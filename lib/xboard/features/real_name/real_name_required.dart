import 'package:flutter_yboard_sdk/flutter_yboard_sdk.dart';

class RealNameRequiredException implements Exception {
  const RealNameRequiredException();

  static bool matches(Object error) =>
      error is ApiException &&
      error.code == 403 &&
      error.message == '购买独享 IP 前请先实名认证';
}
