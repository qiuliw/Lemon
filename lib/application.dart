import 'dart:async';
import 'dart:io';

import 'package:fl_clash/bootstrap.dart';
import 'package:fl_clash/common/common.dart';
import 'package:fl_clash/common/window.dart';
import 'package:fl_clash/enum/enum.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/manager/hotkey_manager.dart';
import 'package:fl_clash/manager/manager.dart';
import 'package:fl_clash/plugins/app.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/state.dart';
import 'package:fl_clash/ui/ui.dart';
import 'package:fl_clash/xboard/features/initialization/providers/initialization_provider.dart';
import 'package:fl_clash/xboard/features/online_support/providers/websocket_auto_connector.dart';
import 'package:fl_clash/xboard/features/update_check/update_check.dart';
import 'package:fl_clash/xboard/router/app_router.dart' as mili;
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:flutter/material.dart' as material;
import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:native/native.dart' show NetworkState;

Widget buildManagerStack({
  required bool isDesktop,
  required Future<void> Function(NetworkState state) onConnectivityChanged,
  Stream<ProcessSignal>? terminateSignals,
  required Widget child,
}) {
  final platformApp = isDesktop
      ? WindowHeaderContainer(child: child)
      : VpnManager(child: child);
  final state = AppStateManager(
    child: CoreManager(
      child: ConnectivityManager(
        onConnectivityChanged: onConnectivityChanged,
        child: platformApp,
      ),
    ),
  );
  final platformState = isDesktop
      ? WindowManager(
          terminateSignals: terminateSignals,
          child: TrayManager(
            child: HotKeyManager(child: ProxyManager(child: state)),
          ),
        )
      : AndroidManager(child: state);
  return AppEnvManager(
    child: LocaleManager(child: ThemeManager(child: platformState)),
  );
}

class Application extends ConsumerStatefulWidget {
  const Application({super.key});

  @override
  ConsumerState<Application> createState() => ApplicationState();
}

class ApplicationState extends ConsumerState<Application> {
  Timer? _autoUpdateProfilesTaskTimer;
  bool _preHasVpn = false;
  // Windows can only watch SIGINT and SIGHUP.
  final _terminateSignals = system.isDesktop && !system.isWindows
      ? ProcessSignal.sigterm.watch()
      : null;

  @override
  void initState() {
    super.initState();
    SystemNavigator.setFrameworkHandlesBack(true);
    ref.listenManual(isInitializedProvider, (_, ready) {
      if (ready) unawaited(_checkMiliUpdate());
    });
    WidgetsBinding.instance.addPostFrameCallback((timeStamp) async {
      if (globalState.navigatorKey.currentContext != null) {
        await bootstrap.attach();
      } else {
        exit(0);
      }
      _autoUpdateProfilesTask();
      _initLink();
      if (!developerBuild) {
        unawaited(app?.initShortcuts());
      }
      if (mounted) {
        unawaited(
          ref.read(initializationProvider.notifier).initializeStartup(),
        );
      }
    });
  }

  Future<void> _checkMiliUpdate() async {
    await Future<void>.delayed(const Duration(seconds: 5));
    if (!mounted) return;
    await ref.read(updateCheckProvider.notifier).checkForUpdates();
    if (!mounted) return;
    final update = ref.read(updateCheckProvider);
    final navigatorContext = globalState.navigatorKey.currentContext;
    if (update.hasUpdate && navigatorContext != null) {
      await material.showDialog<void>(
        context: navigatorContext,
        barrierDismissible: !update.forceUpdate,
        builder: (_) => UpdateDialog(state: update),
      );
    }
  }

  void _initLink() {
    linkManager.initAppLinksListen((url) async {
      unawaited(window?.show());
      final message = currentAppLocalizations.createProfileFromUrlTip(url);
      final parts = message.split(url);
      final res = await dialogs.showMessage(
        title: currentAppLocalizations.addProfile,
        message: TextSpan(
          children: [
            TextSpan(text: parts.first),
            TextSpan(
              text: url,
              style: TextStyle(
                color: context.colorScheme.primary,
                decoration: TextDecoration.underline,
                decorationColor: context.colorScheme.primary,
              ),
            ),
            if (parts.length > 1) TextSpan(text: parts.last),
          ],
        ),
      );
      if (res != true) return;
      unawaited(
        ref.read(profilesActionProvider.notifier).addProfileFromLink(url),
      );
    });
  }

  void _autoUpdateProfilesTask() {
    _autoUpdateProfilesTaskTimer = Timer(const Duration(minutes: 20), () async {
      await ref.read(resourcesActionProvider.notifier).autoUpdate();
      if (!mounted) {
        return;
      }
      _autoUpdateProfilesTask();
    });
  }

  Future<void> _handleConnectivityChanged(NetworkState state) async {
    commonPrint.log(
      'connectivityChanged wifi: ${state.wifi} vpn: ${state.vpn}',
    );
    unawaited(ref.read(systemActionProvider.notifier).updateLocalIp());
    if (_preHasVpn == state.vpn) {
      ref.read(routeTrackerProvider.notifier).bumpHostEpoch();
    }
    _preHasVpn = state.vpn;
    // Android's NetworkObserver tells the Core about a new network itself.
    if (system.isDesktop) {
      debouncer.call(
        FunctionTag.networkChange,
        ref.read(coreActionProvider.notifier).reportNetworkChange,
        args: [state.uplink],
        duration: const Duration(milliseconds: 200),
      );
    }
  }

  @override
  Widget build(context) {
    return Consumer(
      builder: (_, ref, child) {
        if (ref.watch(isInitializedProvider)) {
          ref.watch(webSocketAutoConnectorProvider);
        }
        final locale = ref.watch(
          appSettingProvider.select((state) => state.locale),
        );
        final themeProps = ref.watch(themeSettingProvider);
        material.ThemeData theme(Brightness brightness) {
          final base = material.ColorScheme.fromSeed(
            seedColor: ref.watch(genColorSchemeProvider(brightness)).primary,
            brightness: brightness,
          );
          return lemonMaterialTheme(
            lemonColorScheme(
              base,
              useDefaultAccent: usesDefaultLemonAccent(themeProps.primaryColor),
            ),
            const material.PageTransitionsTheme(),
          );
        }

        final appView = material.MaterialApp.router(
          debugShowCheckedModeBanner: false,
          routerConfig: ref.watch(mili.appRouterProvider),
          localizationsDelegates: const [
            appLocalizationsDelegate,
            AppUiLocalizations.delegate,
            ...AppLocalizations.localizationsDelegates,
          ],
          builder: (context, child) {
            return LemonPrismScope(
              child: buildManagerStack(
                isDesktop: system.isDesktop,
                onConnectivityChanged: _handleConnectivityChanged,
                terminateSignals: _terminateSignals,
                child: child!,
              ),
            );
          },
          title: '米粒AI加速器',
          locale: getLocaleForString(locale),
          supportedLocales: AppLocalizations.supportedLocales,
          themeMode: material.ThemeMode.values.byName(
            themeProps.themeMode.name,
          ),
          theme: theme(Brightness.light),
          darkTheme: theme(Brightness.dark),
        );
        final desktopWindow = window;
        return desktopWindow == null
            ? appView
            : HiddenWindowFocusGuard(
                shown: desktopWindow.shown,
                child: appView,
              );
      },
    );
  }

  @override
  void dispose() {
    linkManager.destroy();
    _autoUpdateProfilesTaskTimer?.cancel();
    super.dispose();
  }
}
