import 'package:fl_clash/state.dart';
import 'package:fl_clash/xboard/features/auth/providers/xboard_user_provider.dart';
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
      final isLoadingPage = state.uri.path == '/loading';

      if (!auth.isInitialized) return '/loading';
      if (!auth.isAuthenticated && !isLoginPage) return '/login';
      if (auth.isAuthenticated && (isLoginPage || isLoadingPage)) {
        return '/';
      }
      return null;
    },
  );

  ref.listen(
    xboardUserProvider.select(
      (auth) => (auth.isInitialized, auth.isAuthenticated),
    ),
    (previous, next) => router.refresh(),
  );
  ref.onDispose(router.dispose);
  return router;
});
