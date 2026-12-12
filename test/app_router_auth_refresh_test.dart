import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/router/app_router.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestAuthNotifier extends XBoardUserAuthNotifier {
  @override
  UserAuthState build() =>
      const UserAuthState(isAuthenticated: true, isInitialized: true);

  void beginStartup() {
    state = const UserAuthState();
  }

  void finishCachedLogin() {
    state = const UserAuthState(isInitialized: true, isAuthenticated: true);
  }

  void setLoading(bool loading) {
    state = state.copyWith(isLoading: loading);
  }

  void signOut() {
    state = const UserAuthState(isInitialized: true);
  }

  void signIn() {
    state = state.copyWith(isAuthenticated: true);
  }
}

void main() {
  testWidgets('restores a cached login from the startup loading page',
      (tester) async {
    final auth = _TestAuthNotifier();
    final container = ProviderContainer(
      overrides: [xboardUserProvider.overrideWith(() => auth)],
    );
    addTearDown(container.dispose);
    final subscription = container.listen(appRouterProvider, (_, __) {});
    final router = subscription.read();

    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    Future<String> redirectFrom(String path) async {
      final result = await router.configuration.redirect(
        context,
        router.configuration.findMatch(Uri.parse(path)),
        redirectHistory: [],
      );
      return result.uri.path;
    }

    auth.beginStartup();
    expect(await redirectFrom('/'), '/loading');
    auth.finishCachedLogin();
    expect(await redirectFrom('/loading'), '/');
  },
      variant: TargetPlatformVariant({
        TargetPlatform.android,
        TargetPlatform.macOS,
        TargetPlatform.windows,
      }));

  testWidgets(
      'account refresh preserves sidebar navigation and sign-out refreshes the router',
      (tester) async {
    final auth = _TestAuthNotifier();
    final container = ProviderContainer(
      overrides: [xboardUserProvider.overrideWith(() => auth)],
    );
    addTearDown(container.dispose);
    final routerSubscription = container.listen(appRouterProvider, (_, __) {});
    final router = routerSubscription.read();
    var refreshes = 0;
    router.routeInformationProvider.addListener(() => refreshes++);

    auth.setLoading(true);
    router.go('/plans');
    final clicks = refreshes;
    expect(clicks, greaterThan(0));

    auth.setLoading(false);
    expect(routerSubscription.read(), same(router));
    expect(router.routeInformationProvider.value.uri.path, '/plans');
    expect(refreshes, clicks);

    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));

    auth.signOut();
    expect(routerSubscription.read(), same(router));
    expect(refreshes, clicks + 1);
    final signedOut = await router.configuration.redirect(
      context,
      router.configuration.findMatch(Uri.parse('/plans')),
      redirectHistory: [],
    );
    expect(signedOut.uri.path, '/login');

    auth.signIn();
    final signedIn = await router.configuration.redirect(
      context,
      router.configuration.findMatch(Uri.parse('/login')),
      redirectHistory: [],
    );
    expect(signedIn.uri.path, '/');
    expect(refreshes, clicks + 2);
  });
}
