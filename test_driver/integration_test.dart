import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

/// Saves every screenshot the device test takes to build/screenshots.
Future<void> main() => integrationDriver(
  onScreenshot: (name, bytes, [args]) async {
    final f = File('build/screenshots/$name.png');
    f.parent.createSync(recursive: true);
    f.writeAsBytesSync(bytes);
    return true;
  },
);
