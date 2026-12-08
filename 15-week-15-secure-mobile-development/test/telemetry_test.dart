import 'package:flutter_test/flutter_test.dart';
import 'package:week15_secure_mobile_development/core/monitoring/telemetry.dart';

void main() {
  group('TelemetryService', () {
    test(
      'fallback lokal mencatat event dan membuang parameter sensitif',
      () async {
        final service = TelemetryService(
          clock: () => DateTime(2026, 12, 6, 10, 30),
        );

        await service.logEvent('beta_feedback_sent', {
          'screen_name': 'settings',
          'result': 'ok',
          'email': 'tester@example.com',
          'note_title': 'catatan rahasia',
          'api_key': 'AIza-contoh',
        });

        expect(service.mode, TelemetryMode.local);
        expect(service.recentEvents, hasLength(1));

        final event = service.recentEvents.single;
        expect(event.name, 'beta_feedback_sent');
        expect(event.parameters, {'screen_name': 'settings', 'result': 'ok'});
        expect(event.timestamp, DateTime(2026, 12, 6, 10, 30));
      },
    );

    test('nilai string yang terlalu panjang dipotong menjadi 64 karakter', () {
      final safe = TelemetryService.sanitizeParameters({
        'screen_name': 'x' * 100,
      });

      expect((safe['screen_name']! as String).length, 64);
    });

    test('recordError tidak menyimpan pesan error mentah', () async {
      final service = TelemetryService();

      await service.recordError(
        StateError('token=rahasia'),
        StackTrace.current,
        fatal: false,
      );

      final event = service.recentEvents.single;
      expect(event.name, 'non_fatal_error');
      expect(event.parameters, {'error_type': 'StateError'});
      expect(event.parameters.values.join(), isNot(contains('rahasia')));
    });
  });
}
