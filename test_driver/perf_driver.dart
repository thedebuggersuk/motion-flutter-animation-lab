import 'dart:convert';
import 'dart:io';

import 'package:integration_test/integration_test_driver.dart';

/// Writes the frame-timing summaries reported by `perf_test.dart` to
/// $PERF_OUT (default: build/perf/frame_timings.json).
Future<void> main() {
  final out = Platform.environment['PERF_OUT'] ?? 'build/perf/frame_timings.json';
  return integrationDriver(
    responseDataCallback: (data) async {
      final file = File(out);
      await file.create(recursive: true);
      await file.writeAsString(const JsonEncoder.withIndent('  ').convert(data));
    },
  );
}
