import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import 'routes.dart';

export 'routes.dart';
export 'shell_layout.dart';

final appRouterProvider = Provider.autoDispose<GoRouter>((ref) {
  final router = GoRouter(
    navigatorKey: globalState.navigatorKey,
    initialLocation: '/',
    routes: routes,
    redirect: (context, state) {
      final auth = ref.read(xboardUserProvider);
      final isLoginPage = state.uri.path == '/login';

      if (!auth.isInitialized) return '/loading';
      if (!auth.isAuthenticated && !isLoginPage) return '/login';
      final isWindowsStartupLoader =
          defaultTargetPlatform == TargetPlatform.windows &&
              state.uri.path == '/loading';
      if (auth.isAuthenticated && (isLoginPage || isWindowsStartupLoader)) {
        return '/';
      }
      return null;
    },
  );

  ref.listen(
    xboardUserProvider
        .select((auth) => (auth.isInitialized, auth.isAuthenticated)),
    (previous, next) => router.refresh(),
  );
  ref.onDispose(router.dispose);
  return router;
});
