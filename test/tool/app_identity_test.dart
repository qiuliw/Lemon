import 'dart:io';

import 'package:fl_clash/common/constant.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:yaml/yaml.dart';

String _read(String path) => File(path).readAsStringSync();

YamlMap _yaml(String path) => loadYaml(_read(path)) as YamlMap;

void main() {
  const miliName = 'Mili';
  const miliLabel = '米粒AI加速器';
  const miliBundleId = 'com.wafvpn.mili';

  test('the upstream Core keeps its protocol names', () {
    expect(appName, 'FlClash');
    expect(packageName, 'com.follow.clash');
  });

  test('macOS keeps the installed Mili app identity', () {
    expect(appDisplayName, miliLabel);
    final appInfo = _read('macos/Runner/Configs/AppInfo.xcconfig');
    expect(appInfo, contains('PRODUCT_NAME = $miliName\n'));
    expect(appInfo, contains('PRODUCT_BUNDLE_IDENTIFIER = $miliBundleId\n'));

    final project = _read('macos/Runner.xcodeproj/project.pbxproj');
    expect(
      'INFOPLIST_KEY_CFBundleDisplayName = "$miliLabel";'
          .allMatches(project)
          .length,
      3,
    );
    expect(
      project,
      contains('PRODUCT_BUNDLE_IDENTIFIER = $miliBundleId.debug;'),
    );
    expect(project, contains('path = $miliName.app;'));
    expect(
      _read('macos/Runner/Info.plist'),
      contains(
        '<key>CFBundleName</key>\n'
        '\t<string>\$(INFOPLIST_KEY_CFBundleDisplayName)</string>',
      ),
    );
    expect(
      _read('macos/Runner/Base.lproj/MainMenu.xib'),
      contains('<window title="$miliLabel"'),
    );
    expect(
      _read('macos/Runner.xcodeproj/xcshareddata/xcschemes/Runner.xcscheme'),
      isNot(contains('BuildableName = "FlClash.app"')),
    );

    expect(_yaml('build_config.yaml')['core_bundle_id'], '$miliBundleId.core');
    final dmg = _yaml('macos/packaging/dmg/make_config.yaml');
    expect(dmg['title'], miliLabel);
    expect(
      (dmg['contents'] as YamlList).map((item) => item['path']),
      contains('$miliLabel.app'),
    );
  });

  test(
    'Windows keeps the Mili installer and uses its own data directories',
    () {
      expect(
        _read('windows/CMakeLists.txt'),
        contains('set(BINARY_NAME "$miliName")'),
      );
      final runner = _read('windows/runner/Runner.rc');
      expect(runner, contains('"CompanyName", "com.wafvpn"'));
      expect(runner, contains('"FileDescription", "$miliLabel"'));
      expect(runner, contains('"ProductName", "$miliLabel"'));
      expect(runner, contains('"OriginalFilename", "$miliName.exe"'));
      expect(runner, contains('"InternalName", "$miliName"'));

      final installer = _yaml('windows/packaging/exe/make_config.yaml');
      expect(installer['app_name'], miliName);
      expect(installer['display_name'], miliLabel);
      expect(installer['executable_name'], '$miliName.exe');
      expect(installer['app_id'], '{{A641D6DD-72EB-4944-A061-F227C232570E}');
      final script = _read('windows/packaging/exe/inno_setup.iss');
      expect(script, contains('PrivilegesRequired=admin'));
      for (final appData in ['userappdata', 'localappdata']) {
        expect(
          script,
          contains(
            '{$appData}'
            r'\com.wafvpn\{{DISPLAY_NAME}}',
          ),
        );
      }
      expect(script, isNot(contains(r'\com.follow\clash')));
    },
  );

  test('Linux installs under the app binary and package names', () {
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(BINARY_NAME "$appName")'),
    );
    expect(
      _read('linux/CMakeLists.txt'),
      contains('set(APPLICATION_ID "$packageName")'),
    );
    expect(
      '"$appName"'.allMatches(_read('linux/runner/my_application.cc')).length,
      2,
    );
    for (final format in ['deb', 'rpm', 'appimage']) {
      final config = _yaml('linux/packaging/$format/make_config.yaml');
      expect(config['display_name'], appName, reason: format);
      expect(config['generic_name'], appName, reason: format);
    }
    expect(
      _yaml('linux/packaging/deb/make_config.yaml')['package_name'],
      appName,
    );
    expect(
      _yaml('linux/packaging/rpm/make_config.yaml')['package_name'],
      isNull,
    );
  });

  test('Android keeps the installed Mili app identity', () {
    expect(
      _read('android/common/src/main/res/values/strings.xml'),
      contains('<string name="app_name">$miliLabel</string>'),
    );
    expect(
      _read('android/app/build.gradle.kts'),
      contains('applicationId = "$miliBundleId"'),
    );
  });
}
