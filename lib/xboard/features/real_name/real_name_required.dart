import 'package:flutter_yboard_sdk/flutter_yboard_sdk.dart';

class RealNameRequiredException implements Exception {
  const RealNameRequiredException();

  static bool matches(Object error) =>
      error is ApiException &&
      error.code == 403 &&
      error.message == '请先完成实名认证再购买套餐';
}
