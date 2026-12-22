import 'package:fl_clash/common/app_localizations.dart';
import 'dart:async';

import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/xboard/features/auth/models/auth_state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:fl_clash/xboard/features/initialization/initialization.dart';
import 'package:fl_clash/xboard/router/app_router.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';

class _TestAuthNotifier extends XBoardUserAuthNotifier {
  int quickAuthCalls = 0;

  @override
  UserAuthState build() =>
      const UserAuthState(isAuthenticated: true, isInitialized: true);

  void beginStartup() {
    state = const UserAuthState();
  }

  void finishCachedLogin() {
    state = const UserAuthState(isInitialized: true, isAuthenticated: true);
  }

  @override
  Future<bool> quickAuth() async {
    quickAuthCalls++;
    finishCachedLogin();
    return true;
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

class _TestInitializationNotifier extends XBoardInitializationNotifier {
  _TestInitializationNotifier(super.ref, this.request);

  final Future<void> Function() request;

  @override
  Future<void> initialize({Duration? startupTimeout}) async {
    state = state.copyWith(status: InitializationStatus.checkingDomain);
    try {
      await request().timeout(startupTimeout!);
      state = state.copyWith(status: InitializationStatus.ready);
    } catch (_) {
      state = state.copyWith(status: InitializationStatus.failed);
      rethrow;
    }
  }
}

void main() {
  for (final timeout in [false, true]) {
    testWidgets(
      'shows loading, then ${timeout ? 'timeout' : 'failure'}, then retries',
      (tester) async {
        final auth = _TestAuthNotifier();
        final stalled = Completer<void>();
        var requests = 0;
        final container = ProviderContainer(
          overrides: [
            initializationProvider.overrideWith((ref) {
              return _TestInitializationNotifier(ref, () async {
                if (++requests > 1) return;
                if (timeout) return stalled.future;
                throw StateError('Connection failed');
              });
            }),
            xboardUserProvider.overrideWith(() => auth),
          ],
        );
        addTearDown(container.dispose);
        container.read(xboardUserProvider);
        auth.beginStartup();
        final router = GoRouter(
          initialLocation: '/loading',
          routes: [
            routes.whereType<GoRoute>().singleWhere(
              (r) => r.path == '/loading',
            ),
          ],
        );
        addTearDown(router.dispose);

        await tester.pumpWidget(
          UncontrolledProviderScope(
            container: container,
            child: MaterialApp.router(
              localizationsDelegates: const [AppLocalizations.delegate],
              routerConfig: router,
            ),
          ),
        );
        expect(find.byType(CircularProgressIndicator), findsOneWidget);
        expect(requests, 0);

        unawaited(
          container.read(initializationProvider.notifier).initializeStartup(),
        );
        await tester.pump();
        if (timeout) {
          await tester.pump(const Duration(seconds: 29));
          expect(find.byType(CircularProgressIndicator), findsOneWidget);
          await tester.pump(const Duration(seconds: 1));
        }
        await tester.pump();

        final labels = currentAppLocalizations;
        expect(find.text(labels.xboardLoadingFailed), findsOneWidget);
        expect(auth.quickAuthCalls, 0);

        await tester.tap(find.text(labels.xboardRetry));
        await tester.pump();
        await tester.pump();
        expect(find.text(labels.xboardLoadingFailed), findsNothing);
        expect(requests, 2);
        expect(auth.quickAuthCalls, 1);

        stalled.complete();
        await tester.pump();
        expect(auth.quickAuthCalls, 1);
      },
    );
  }

  testWidgets(
    'restores a cached login from the startup loading page',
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
    }),
  );

  testWidgets(
    'account refresh preserves sidebar navigation and sign-out refreshes the router',
    (tester) async {
      final auth = _TestAuthNotifier();
      final container = ProviderContainer(
        overrides: [xboardUserProvider.overrideWith(() => auth)],
      );
      addTearDown(container.dispose);
      final routerSubscription = container.listen(
        appRouterProvider,
        (_, __) {},
      );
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
    },
  );
}
