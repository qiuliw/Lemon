import 'package:fl_clash/common/app_localizations.dart';
import 'package:fl_clash/l10n/l10n.dart';
import 'package:fl_clash/models/models.dart';
import 'package:fl_clash/providers/providers.dart';
import 'package:fl_clash/xboard/features/shared/widgets/xboard_outbound_mode.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/clash_settings_card.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/home_layout.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/home_summary_card.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/subscription_usage_card.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/supported_apps_card.dart';
import 'package:fl_clash/xboard/features/subscription/widgets/xboard_connect_button.dart';
import 'package:fl_clash/xboard/ui/ink_card.dart';
import 'package:fl_clash/xboard/ui/lemon_theme.dart';
import 'package:flutter/material.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  for (final (width, textScale, brightness, desktop) in [
    (1024.0, 1.0, Brightness.light, true),
    (620.0, 1.0, Brightness.dark, true),
    (390.0, 1.0, Brightness.light, false),
    (320.0, 1.8, Brightness.dark, false),
  ]) {
    testWidgets(
      'dashboard at ${width.toInt()} px, scale $textScale, $brightness',
      (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = Size(width, 800);
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final colors = lemonColorScheme(
          ColorScheme.fromSeed(seedColor: Colors.blue, brightness: brightness),
          useDefaultAccent: true,
        );
        await tester.pumpWidget(
          ProviderScope(
            overrides: [
              initProvider.overrideWithBuild((_, _) => true),
              currentProfileProvider.overrideWith((_) => Profile.normal()),
            ],
            child: MaterialApp(
              theme: ThemeData(
                colorScheme: colors,
                platform: desktop
                    ? TargetPlatform.macOS
                    : TargetPlatform.android,
              ),
              localizationsDelegates: const [
                appLocalizationsDelegate,
                GlobalMaterialLocalizations.delegate,
                GlobalCupertinoLocalizations.delegate,
                GlobalWidgetsLocalizations.delegate,
              ],
              supportedLocales: AppLocalizations.supportedLocales,
              locale: const Locale('zh', 'CN'),
              builder: (context, child) => MediaQuery(
                data: MediaQuery.of(
                  context,
                ).copyWith(textScaler: TextScaler.linear(textScale)),
                child: child!,
              ),
              home: Scaffold(
                body: SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: HomeLayout(
                    usage: const SubscriptionUsageCard(
                      profileSubscriptionInfo: SubscriptionInfo(
                        download: 56 * 1024 * 1024,
                        total: 1024 * 1024 * 1024,
                      ),
                    ),
                    connection: const HomeSummaryCard(
                      title: '代理连接',
                      trailing: Align(
                        alignment: Alignment.centerRight,
                        child: Text('已断开'),
                      ),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [Text('日本'), XBoardConnectButton()],
                      ),
                    ),
                    mode: const XBoardOutboundMode(),
                    tun: InkCard(
                      key: const ValueKey('tun'),
                      padding: EdgeInsets.zero,
                      child: SwitchListTile(
                        minTileHeight: InkCard.controlMinHeight,
                        title: const Text('虚拟网卡'),
                        value: false,
                        onChanged: (_) {},
                      ),
                    ),
                    overrideEntry: const InkCard(
                      key: ValueKey('override'),
                      padding: EdgeInsets.zero,
                      child: SizedBox(
                        height: 68,
                        child: Center(child: Text('订阅覆写')),
                      ),
                    ),
                    apps: SupportedAppsCard(desktop: desktop),
                    clashSettings: const ClashSettingsCard(),
                    pairClashSettings: desktop,
                  ),
                ),
              ),
            ),
          ),
        );
        await tester.pumpAndSettle();
        final labels = currentAppLocalizations;
        final mode = find.byType(XBoardOutboundMode);
        final modeLabel = find.descendant(
          of: mode,
          matching: find.text(labels.xboardProxyMode),
        );
        expect(modeLabel, findsOneWidget);
        for (final label in [labels.rule, labels.direct]) {
          final option = find.descendant(of: mode, matching: find.text(label));
          expect(
            tester.getCenter(option).dx,
            greaterThan(tester.getCenter(modeLabel).dx),
          );
          expect(
            tester.getCenter(option).dy,
            closeTo(tester.getCenter(modeLabel).dy, 0.5),
          );
        }
        final globalOption = find.descendant(
          of: mode,
          matching: find.text(labels.global),
        );
        expect(globalOption, findsNothing);
        final container = ProviderScope.containerOf(
          tester.element(mode),
          listen: false,
        );
        final settings = container.read(appSettingProvider.notifier);
        settings.update((state) => state.copyWith(developerMode: true));
        await tester.pumpAndSettle();
        expect(globalOption, findsOneWidget);
        expect(
          tester.getCenter(globalOption).dy,
          closeTo(tester.getCenter(modeLabel).dy, 0.5),
        );
        settings.update((state) => state.copyWith(developerMode: false));
        await tester.pumpAndSettle();
        expect(globalOption, findsNothing);
        final connectButton = find.byType(XBoardConnectButton);
        expect(
          find.descendant(
            of: connectButton,
            matching: find.text(labels.xboardStartProxy),
          ),
          findsOneWidget,
        );
        final icon = tester.widget<AnimatedIcon>(
          find.descendant(
            of: connectButton,
            matching: find.byType(AnimatedIcon),
          ),
        );
        expect(icon.icon, AnimatedIcons.play_pause);
        expect(icon.progress.value, 0);

        final usageCard = find.descendant(
          of: find.byType(SubscriptionUsageCard),
          matching: find.byType(InkCard),
        );
        for (final icon in [Icons.cloud_download, Icons.schedule]) {
          expect(
            find.descendant(of: usageCard, matching: find.byIcon(icon)),
            findsOneWidget,
          );
        }
        final progress = find.byType(LinearProgressIndicator);
        expect(
          tester.getBottomLeft(usageCard).dy -
              tester.getBottomLeft(progress).dy,
          22,
        );
        final usage = tester.getTopLeft(find.text('套餐用量'));
        final connection = tester.getTopLeft(find.text('代理连接'));
        if (width == 1024) {
          expect(connection.dx, lessThan(usage.dx));
          expect(usage.dy, connection.dy);
          final usageCenter = tester.getCenter(usageCard).dy;
          final trafficLabel = find.text(labels.xboardUsedTraffic);
          expect(tester.getCenter(trafficLabel).dy, closeTo(usageCenter, 15));
        } else {
          expect(usage.dy, lessThan(connection.dy));
          expect(usage.dx, connection.dx);
        }

        final tunCard = find.byKey(const ValueKey('tun'));
        final overrideCard = find.byKey(const ValueKey('override'));
        if (textScale == 1) {
          expect(
            tester.getTopLeft(tunCard).dy,
            tester.getTopLeft(overrideCard).dy,
          );
          expect(
            tester.getSize(tunCard).height,
            tester.getSize(overrideCard).height,
          );
        } else {
          expect(
            tester.getBottomLeft(tunCard).dy,
            lessThan(tester.getTopLeft(overrideCard).dy),
          );
        }

        final logos = tester
            .widgetList<SvgPicture>(
              find.descendant(
                of: find.byType(SupportedAppsCard),
                matching: find.byType(SvgPicture),
              ),
            )
            .where((icon) => icon.width == 22 && icon.height == 22);
        expect(logos.length, 8);
        final appsCard = find.descendant(
          of: find.byType(SupportedAppsCard),
          matching: find.byType(InkCard),
        );
        expect(appsCard, findsOneWidget);
        expect(
          find.descendant(
            of: appsCard,
            matching: find.text(currentAppLocalizations.lemonSupportedApps),
          ),
          findsOneWidget,
        );
        final appsTitle = find.text(currentAppLocalizations.lemonSupportedApps);
        Offset titleInset(Finder title) {
          final surface = find.ancestor(
            of: title,
            matching: find.byType(InkCard),
          );
          return tester.getTopLeft(title) - tester.getTopLeft(surface);
        }

        final connectionInset = titleInset(find.text('代理连接'));
        expect(connectionInset.dx, 22);
        expect(titleInset(find.text('套餐用量')), connectionInset);
        expect(titleInset(appsTitle), connectionInset);
        final clashSettings = find.byType(ClashSettingsCard);
        expect(clashSettings, findsOneWidget);
        final settingsSurface = find.descendant(
          of: clashSettings,
          matching: find.byType(InkCard),
        );
        final appsBounds = tester.getRect(appsCard);
        final settingsBounds = tester.getRect(settingsSurface);
        expect(settingsBounds.width, appsBounds.width);
        if (desktop && width == 1024) {
          expect(settingsBounds.top, appsBounds.top);
          expect(settingsBounds.bottom, appsBounds.bottom);
          expect(settingsBounds.left, appsBounds.right + HomeLayout.gap);
        } else {
          expect(settingsBounds.top, appsBounds.bottom + HomeLayout.gap);
        }
        final lan = find.widgetWithText(
          SwitchListTile,
          labels.lemonLanConnection,
        );
        final launch = find.widgetWithText(
          SwitchListTile,
          labels.lemonLaunchAtStartup,
        );
        await tester.ensureVisible(lan);
        await tester.tap(lan);
        await tester.pumpAndSettle();
        expect(container.read(patchClashConfigProvider).allowLan, isTrue);
        if (desktop) {
          await tester.ensureVisible(launch);
          await tester.tap(launch);
          await tester.pumpAndSettle();
          expect(container.read(appSettingProvider).autoLaunch, isTrue);
        } else {
          expect(launch, findsNothing);
        }
        container
            .read(patchClashConfigProvider.notifier)
            .update((state) => state.copyWith(mixedPort: 7891));
        await tester.pumpAndSettle();
        expect(
          find.descendant(of: clashSettings, matching: find.text('7891')),
          findsOneWidget,
        );
        expect(
          find.descendant(of: clashSettings, matching: find.byType(SvgPicture)),
          findsNothing,
        );
        if (width == 390) {
          final lastBadge = find.text('Disney+');
          expect(
            tester.getBottomLeft(appsCard).dy -
                tester.getBottomLeft(lastBadge).dy,
            22,
          );
          await tester.ensureVisible(lastBadge);
          await tester.tap(lastBadge);
          await tester.pumpAndSettle();
          expect(find.byType(AlertDialog), findsOneWidget);
        }

        expect(tester.takeException(), isNull);
      },
    );
  }
}
