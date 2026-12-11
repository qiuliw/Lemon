import 'package:fl_clash/common/system.dart';
import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/real_name/pages/real_name_page.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_yboard_sdk/flutter_yboard_sdk.dart';
import 'package:qr_flutter/qr_flutter.dart';

class _RealNameApi implements RealNameApi {
  bool verified = false;
  int statusChecks = 0;

  @override
  Future<RealNameStatus> getStatus() async {
    statusChecks++;
    return RealNameStatus(required: true, verified: verified);
  }

  @override
  Future<RealNamePreconsultResult> preconsult({
    required String realName,
    required String certNo,
  }) async =>
      const RealNamePreconsultResult(
        authUrl: 'https://example.com/api/v1/guest/realName/certify?state=test',
      );
}

class _AuthNotifier extends XBoardUserAuthNotifier {
  int refreshes = 0;

  @override
  UserAuthState build() => const UserAuthState(isAuthenticated: true);

  @override
  Future<void> refreshSubscriptionInfo() async {
    refreshes++;
  }
}

Future<void> _startVerification(
  WidgetTester tester,
  _RealNameApi api,
  _AuthNotifier auth,
) async {
  await tester.pumpWidget(
    ProviderScope(
      overrides: [
        realNameApiProvider.overrideWithValue(api),
        xboardUserProvider.overrideWith(() => auth),
      ],
      child: const MaterialApp(home: RealNamePage()),
    ),
  );
  await tester.pumpAndSettle();
  await tester.enterText(find.byType(TextField).at(0), '测试用户');
  await tester.enterText(find.byType(TextField).at(1), '000000000000000000');
  await tester.tap(find.text('去支付宝认证'));
  await tester.pumpAndSettle();
}

void main() {
  testWidgets('desktop scans in-app and polls until verification succeeds', (
    tester,
  ) async {
    const launcher = MethodChannel('plugins.flutter.io/url_launcher');
    final messenger = tester.binding.defaultBinaryMessenger;
    final launcherCalls = <MethodCall>[];
    messenger.setMockMethodCallHandler(launcher, (call) async {
      launcherCalls.add(call);
      return true;
    });
    addTearDown(() => messenger.setMockMethodCallHandler(launcher, null));
    final api = _RealNameApi();
    final auth = _AuthNotifier();

    await _startVerification(tester, api, auth);
    expect(find.byType(QrImageView), findsOneWidget);
    expect(launcherCalls, isEmpty);

    await tester.pump(const Duration(seconds: 3));
    expect(api.statusChecks, 2);
    expect(find.byType(QrImageView), findsOneWidget);
    api.verified = true;
    await tester.pump(const Duration(seconds: 3));
    await tester.pumpAndSettle();

    expect(find.text('已完成实名认证'), findsOneWidget);
    expect(find.byType(QrImageView), findsNothing);
    expect(auth.refreshes, 1);
    await tester.pump(const Duration(seconds: 3));
    expect(api.statusChecks, 3);
  }, skip: !system.isDesktop);

  testWidgets('retry clears the previous QR code and stops polling', (
    tester,
  ) async {
    final api = _RealNameApi();
    await _startVerification(tester, api, _AuthNotifier());
    await tester.tap(find.text('重新发起认证'));
    await tester.pumpAndSettle();

    expect(find.byType(QrImageView), findsNothing);
    expect(find.text('去支付宝认证'), findsOneWidget);
    await tester.pump(const Duration(seconds: 3));
    expect(api.statusChecks, 1);
  }, skip: !system.isDesktop);
}
