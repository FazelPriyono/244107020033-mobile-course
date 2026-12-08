import 'dart:async';
import 'dart:ui';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/monitoring/telemetry_provider.dart';
import 'core/performance_metrics.dart';
import 'features/notes/data/datasources/notes_database.dart';
import 'features/settings/presentation/providers/settings_providers.dart';
import 'routes.dart';

/// Batas cache gambar di memori (modul Week 11: optimasi memori & gambar).
const int _maxImageCacheEntries = 50;
const int _maxImageCacheBytes = 24 * 1024 * 1024; // 24 MB

void main() async {
  WidgetsFlutterBinding.ensureInitialized();

  // Rekam FrameTiming secara global untuk benchmark performa.
  WidgetsBinding.instance.addTimingsCallback(
    PerformanceMetrics.instance.recordTimings,
  );

  // Batasi memcache gambar agar tidak memakan RAM berlebih.
  PaintingBinding.instance.imageCache.maximumSize = _maxImageCacheEntries;
  PaintingBinding.instance.imageCache.maximumSizeBytes = _maxImageCacheBytes;

  configureDatabaseFactory();

  final container = ProviderContainer();
  final telemetry = container.read(telemetryProvider);

  // Firebase Analytics/Crashlytics dipakai bila project Firebase tersedia.
  // Tanpa konfigurasi, service otomatis memakai fallback log lokal. Inisialisasi
  // tidak ditunggu agar aplikasi tidak tertahan saat Firebase tidak tersedia.
  unawaited(telemetry.initialize());

  FlutterError.onError = (details) {
    FlutterError.presentError(details);
    telemetry.recordError(
      details.exception,
      details.stack ?? StackTrace.current,
      fatal: true,
    );
  };
  PlatformDispatcher.instance.onError = (error, stack) {
    telemetry.recordError(error, stack, fatal: true);
    return true;
  };

  // Catat riwayat buka aplikasi via clean architecture settings repository
  await container.read(settingsRepositoryProvider).markOpenedNow();
  await telemetry.logEvent('app_opened', {'screen_name': 'notes'});

  runApp(
    UncontrolledProviderScope(
      container: container,
      child: const CleanNotesApp(),
    ),
  );
}

class CleanNotesApp extends ConsumerWidget {
  const CleanNotesApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final darkModeAsync = ref.watch(darkModeProvider);
    final isDark = darkModeAsync.value ?? false;

    // Skema warna modern Deep Teal & Emerald yang konsisten sejak Week 7.
    const seedColor = Color(0xFF0F766E); // Deep Teal

    return MaterialApp.router(
      title: 'Clean Architecture Notes (Week 15)',
      debugShowCheckedModeBanner: false,
      themeMode: isDark ? ThemeMode.dark : ThemeMode.light,
      theme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.light,
          primary: const Color(0xFF0F766E),
          surface: const Color(0xFFF8FAFC),
        ),
        scaffoldBackgroundColor: const Color(0xFFF1F5F9),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.grey.shade200),
          ),
          color: Colors.white,
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Color(0xFF0F766E),
          foregroundColor: Colors.white,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: const Color(0xFF0F766E),
          foregroundColor: Colors.white,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 3,
        ),
      ),
      darkTheme: ThemeData(
        useMaterial3: true,
        colorScheme: ColorScheme.fromSeed(
          seedColor: seedColor,
          brightness: Brightness.dark,
          surface: const Color(0xFF1E293B),
        ),
        scaffoldBackgroundColor: const Color(0xFF0F172A),
        cardTheme: CardThemeData(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: Colors.white.withAlpha(25)),
          ),
          color: const Color(0xFF1E293B),
        ),
        appBarTheme: const AppBarTheme(
          centerTitle: false,
          elevation: 0,
          backgroundColor: Color(0xFF1E293B),
          foregroundColor: Colors.white,
          titleTextStyle: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            letterSpacing: 0.2,
          ),
        ),
        floatingActionButtonTheme: FloatingActionButtonThemeData(
          backgroundColor: const Color(0xFF14B8A6),
          foregroundColor: Colors.black87,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
          ),
          elevation: 3,
        ),
      ),
      routerConfig: appRouter,
    );
  }
}
