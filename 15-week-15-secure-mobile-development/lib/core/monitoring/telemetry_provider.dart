import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'telemetry.dart';

/// Service telemetry global; diinisialisasi sekali pada `main()`.
final telemetryProvider = Provider<TelemetryService>((ref) {
  return TelemetryService();
});

/// Informasi versi aplikasi untuk kartu rilis di halaman pengaturan.
final packageInfoProvider = FutureProvider<PackageInfo>((ref) {
  return PackageInfo.fromPlatform();
});
