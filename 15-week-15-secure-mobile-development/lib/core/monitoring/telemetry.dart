import 'dart:async';

import 'package:firebase_analytics/firebase_analytics.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:firebase_crashlytics/firebase_crashlytics.dart';
import 'package:flutter/foundation.dart';

/// Mode pengiriman telemetry yang sedang aktif.
enum TelemetryMode { firebase, local }

/// Event non-sensitif yang disimpan di memori untuk demonstrasi monitoring.
@immutable
class TelemetryEvent {
  const TelemetryEvent({
    required this.name,
    required this.parameters,
    required this.timestamp,
  });

  final String name;
  final Map<String, Object> parameters;
  final DateTime timestamp;
}

/// Membungkus Firebase Analytics/Crashlytics dengan fallback lokal.
///
/// Firebase hanya diaktifkan bila project Firebase tersedia. Tanpa
/// `google-services.json`/`firebase_options.dart`, aplikasi tetap berjalan dan
/// event dicatat ke log lokal agar alur rilis dapat didemonstrasikan.
class TelemetryService {
  TelemetryService({DateTime Function()? clock})
    : _clock = clock ?? DateTime.now;

  final DateTime Function() _clock;
  final List<TelemetryEvent> _events = [];

  TelemetryMode _mode = TelemetryMode.local;
  FirebaseAnalytics? _analytics;
  FirebaseCrashlytics? _crashlytics;

  TelemetryMode get mode => _mode;
  List<TelemetryEvent> get recentEvents => List.unmodifiable(_events);

  /// Log hanya aktif pada debug. Build release tidak mencetak event/parameter
  /// ke logcat (SEC-006).
  void _log(String message) {
    if (kDebugMode) {
      debugPrint(message);
    }
  }

  Future<void> initialize() async {
    try {
      if (Firebase.apps.isEmpty) {
        await Firebase.initializeApp().timeout(const Duration(seconds: 5));
      }
      _analytics = FirebaseAnalytics.instance;
      _crashlytics = FirebaseCrashlytics.instance;
      await _analytics!.setAnalyticsCollectionEnabled(true);
      await _crashlytics!.setCrashlyticsCollectionEnabled(true);
      _mode = TelemetryMode.firebase;
      _log('Telemetry: Firebase aktif.');
    } catch (error) {
      _mode = TelemetryMode.local;
      _log(
        'Telemetry: Firebase tidak tersedia (${error.runtimeType}); '
        'memakai fallback lokal.',
      );
    }
  }

  Future<void> logEvent(
    String name, [
    Map<String, Object?> parameters = const {},
  ]) async {
    final safeParameters = sanitizeParameters(parameters);
    _remember(
      TelemetryEvent(
        name: name,
        parameters: safeParameters,
        timestamp: _clock(),
      ),
    );

    if (_mode == TelemetryMode.firebase && _analytics != null) {
      try {
        await _analytics!.logEvent(name: name, parameters: safeParameters);
        return;
      } catch (error) {
        _log('Telemetry: gagal mengirim event (${error.runtimeType}).');
      }
    }

    _log('TELEMETRY event=$name params=$safeParameters');
  }

  Future<void> recordError(
    Object error,
    StackTrace stackTrace, {
    bool fatal = false,
  }) async {
    _remember(
      TelemetryEvent(
        name: fatal ? 'fatal_error' : 'non_fatal_error',
        parameters: {'error_type': error.runtimeType.toString()},
        timestamp: _clock(),
      ),
    );

    if (_mode == TelemetryMode.firebase && _crashlytics != null) {
      try {
        await _crashlytics!.recordError(error, stackTrace, fatal: fatal);
        return;
      } catch (caught) {
        _log('Telemetry: gagal mengirim error (${caught.runtimeType}).');
      }
    }

    _log('TELEMETRY error=${error.runtimeType} fatal=$fatal');
  }

  void _remember(TelemetryEvent event) {
    _events.add(event);
    if (_events.length > 20) {
      _events.removeAt(0);
    }
  }

  /// Hanya mengizinkan parameter yang aman dan relevan untuk analitik.
  static Map<String, Object> sanitizeParameters(
    Map<String, Object?> parameters,
  ) {
    const allowedKeys = {'screen_name', 'feature', 'action', 'result'};
    const blockedKeys = {
      'email',
      'token',
      'api_key',
      'apikey',
      'password',
      'secret',
      'note',
      'title',
      'body',
      'content',
      'query',
      'user_id',
      'uid',
    };

    final safe = <String, Object>{};
    for (final entry in parameters.entries) {
      final key = entry.key.trim().toLowerCase();
      if (!allowedKeys.contains(key) || blockedKeys.contains(key)) {
        continue;
      }

      final value = entry.value;
      if (value is String) {
        safe[key] = value.length > 64 ? value.substring(0, 64) : value;
      } else if (value is num) {
        safe[key] = value;
      } else if (value is bool) {
        safe[key] = value;
      }
    }
    return safe;
  }
}
