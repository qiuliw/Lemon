import 'dart:io';

import 'package:flutter_app_packager/src/makers/exe/app_package_maker_exe.dart';

Future<void> main(List<String> args) async {
  if (args.length != 4) {
    stderr
        .writeln('Usage: package.dart <arch> <bundle> <output-dir> <exe-name>');
    exitCode = 64;
    return;
  }

  final [arch, bundle, output, name] = args;
  final maker = AppPackageMakerExe();
  final config = maker.configLoader.load(
    {'arch': arch, 'build_mode': 'release', 'artifact_name': '$name.exe'},
    Directory(output),
    buildOutputDirectory: Directory(bundle),
    buildOutputFiles: const [],
  );
  await maker.make(config);
}
