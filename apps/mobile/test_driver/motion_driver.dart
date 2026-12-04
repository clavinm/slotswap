import 'dart:io';

import 'package:integration_test/integration_test_driver_extended.dart';

Future<void> main() async {
  final output = Directory(
    Platform.environment['SLOTSWAP_MOTION_OUTPUT'] ?? 'build/motion',
  );
  await output.create(recursive: true);
  await integrationDriver(
    responseDataCallback: (data) async {
      final metrics = {...?data}..remove('screenshots');
      if (metrics.isNotEmpty) {
        await writeResponseData(
          metrics,
          destinationDirectory: output.path,
          testOutputFilename: 'frame-timings',
        );
      }
    },
    onScreenshot: (name, bytes, [_]) async {
      await File('${output.path}/$name.png').writeAsBytes(bytes);
      return true;
    },
  );
}
