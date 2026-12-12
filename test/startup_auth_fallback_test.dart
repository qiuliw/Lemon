import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/initialization/initialization.dart';
import 'package:fl_clash/xboard/router/app_router.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _PanelUnavailable extends XBoardInitializationNotifier {
  _PanelUnavailable(super.ref);

  @override
  Future<void> initialize() async {
    state = state.copyWith(status: InitializationStatus.failed);
    throw StateError('Panel unavailable');
  }
}

class _StartupAuth extends XBoardUserAuthNotifier {
  int checks = 0;

  @override
  UserAuthState build() => const UserAuthState();

  @override
  Future<bool> quickAuth() async {
    checks++;
    return false;
  }
}

void main() {
  testWidgets('failed panel initialization leaves loading and reaches login',
      (tester) async {
    final auth = _StartupAuth();
    final container = ProviderContainer(
      overrides: [
        xboardUserProvider.overrideWith(() => auth),
        initializationProvider.overrideWith(_PanelUnavailable.new),
      ],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(appRouterProvider, (_, __) {});
    final router = subscription.read();
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));

    Future<String> destination(String path) async {
      final matches = router.configuration.findMatch(Uri.parse(path));
      final result = await router.configuration.redirect(
        context,
        matches,
        redirectHistory: [],
      );
      return result.uri.path;
    }

    expect(await destination('/'), '/loading');
    await auth.initializeForStartup();
    expect(container.read(xboardUserProvider).isInitialized, isTrue);
    expect(auth.checks, 0);
    expect(await destination('/loading'), '/login');
  });
}
