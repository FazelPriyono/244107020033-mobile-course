# Laporan Rilis Beta & Monitoring - Week 14

Dokumen ini mencatat kandidat rilis beta aplikasi **Clean Architecture Notes**,
distribusi ke perangkat uji, konfigurasi monitoring, hasil pengujian, temuan,
dampak, keputusan, dan langkah berikutnya. Fokusnya adalah menyiapkan rilis yang
dapat ditelusuri dan memantau sinyal setelah rilis, bukan menambah fitur baru.

## 1. Ringkasan

| Item | Nilai |
|---|---|
| Versi aplikasi | `1.0.2` (`versionName`) |
| Build number | `3` (`versionCode`) |
| Tag | `v1.0.2` |
| Package | `com.example.week5_offline_notes` |
| APK release | `60.722.976` byte (57,9 MB) |
| AAB release | `60.573.304` byte (57,8 MB) |
| SHA-256 APK | `A32125F39401008F63DAFBE9C4D6C50B2F9CEFE29A3C9AB4AEB45F8B24893AE9` |
| SHA-256 AAB | `6F69CBCDF64298A34B7D1F240F982D291B2B8836495342B3CD3F3F103A9594C1` |
| Perangkat uji | Emulator Pixel 7, Android 16 (API 36) |
| Hasil test | 76 test lulus |
| Status analisis | `flutter analyze --fatal-infos` bersih |
| CI run | [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47636226453), success, 6m 27s |
| Artefak CI | `android-builds-week14`, 84,8 MB, retensi 7 hari |
| Telemetry | Fallback lokal (Firebase tidak terkonfigurasi) |

## 2. Kandidat Rilis

Kandidat dibangun dari folder `14-week-14-deployment-monitoring` dengan
`pubspec.yaml`:

```yaml
version: 1.0.2+3
```

- `1.0.2` adalah patch: menambah monitoring dan memperbaiki inisialisasi
  Firebase yang sempat menahan startup.
- `3` adalah `versionCode`; naik dari `2` pada Week 13.
- Tag `v1.0.2` dibuat pada commit yang sudah lolos CI.

Perubahan utama pada kandidat ini:

1. Menambah `firebase_core`, `firebase_crashlytics`, `firebase_analytics`, dan
   `package_info_plus`.
2. Menambah service telemetry dengan sanitasi parameter dan fallback lokal.
3. Memasang handler global `FlutterError.onError` dan
   `PlatformDispatcher.instance.onError`.
4. Menambah kartu **Rilis & Monitoring** di halaman pengaturan (versi, mode,
   dan tombol event uji).
5. Mencatat event `app_opened`, `note_created`, dan `beta_feedback_sent`.

## 3. Pemeriksaan Kualitas

Dijalankan pada Windows 11, Flutter 3.47.1 / Dart 3.13.1.

| Pemeriksaan | Perintah | Hasil |
|---|---|---|
| Format | `dart format --output=none --set-exit-if-changed lib test integration_test` | 0 changed |
| Analisis | `flutter analyze --fatal-infos` | No issues found |
| Test | `flutter test` | 76 test lulus |
| Build APK | `flutter build apk --release` | sukses, 57,9 MB |
| Build AAB | `flutter build appbundle --release` | sukses, 57,8 MB |

Test baru pada Week 14 ada di `test/telemetry_test.dart` dan memverifikasi:

- fallback lokal mencatat event dan membuang parameter sensitif;
- nilai string dipotong menjadi 64 karakter;
- `recordError` tidak menyimpan pesan error mentah (mis. token).

### 3.1 Hasil CI

Workflow `Flutter CI (Week 14)` dijalankan otomatis setelah push ke `main`.

| Item | Nilai |
|---|---|
| Run | [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47636226453) |
| Commit | `7b6476dd61d5cda78026eda43308b968f860b3d5` |
| Event | `push` ke `main` |
| Status | **success** |
| Durasi | 6m 27s (job 6m 26s) |
| Artefak | `android-builds-week14`, 88.898.746 byte (84,8 MB) |
| Kedaluwarsa artefak | 7 hari |

Seluruh step berhasil: setup, checkout, setup Flutter 3.47.1, `pub get`,
format, analyze, test (76 lulus), build APK, build AAB, dan upload artefak.

## 4. Distribusi

### 4.1 Jalur yang tersedia

Modul menyarankan **Google Play Internal testing** atau **Firebase App
Distribution**. Keduanya **tidak dapat dipakai** pada pengerjaan ini karena:

- tidak ada akses Google Play Console untuk package
  `com.example.week5_offline_notes`;
- tidak ada akses project Firebase yang cocok dan tidak ada
  `google-services.json`/`firebase_options.dart`;
- `firebase`/`flutterfire` CLI tidak tersedia di environment.

### 4.2 Demonstrasi alternatif

Build release didistribusikan secara privat dengan **instalasi APK langsung ke
emulator Pixel 7** melalui `adb install -r`. Ini bukan distribusi ke tester
nyata, tetapi tetap membuktikan bahwa artefak release dapat dipasang dan
dijalankan.

| Langkah | Perintah | Hasil |
|---|---|---|
| Pasang APK | `adb install -r app-release.apk` | `Success` |
| Jalankan | `adb shell am start -n com.example.week5_offline_notes/.MainActivity` | aplikasi tampil |
| Verifikasi versi | `adb shell dumpsys package ...` | `versionName=1.0.2`, `versionCode=3` |

Bukti visual: [`../screenshots/01-home-week14.png`](../screenshots/01-home-week14.png).

### 4.3 Keterbatasan distribusi

- Tidak ada tester eksternal; umpan balik berasal dari pengujian sendiri.
- Tidak ada tautan opt-in, track rilis, atau catatan rilis di Play Console.
- Tidak ada bukti dashboard distribusi. Sesuai arahan modul, bukti tersebut
  **tidak dibuat-buat**.

## 5. Konfigurasi Monitoring

### 5.1 Crashlytics dan Analytics

Aplikasi sudah mengimpor dan menginisialisasi Firebase melalui
`lib/core/monitoring/telemetry.dart`:

```dart
if (Firebase.apps.isEmpty) {
  await Firebase.initializeApp().timeout(const Duration(seconds: 5));
}
_analytics = FirebaseAnalytics.instance;
_crashlytics = FirebaseCrashlytics.instance;
await _analytics!.setAnalyticsCollectionEnabled(true);
await _crashlytics!.setCrashlyticsCollectionEnabled(true);
```

Handler error global dipasang di `main.dart`:

```dart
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
```

Karena tidak ada `google-services.json`, `Firebase.initializeApp()` gagal dan
service beralih ke fallback lokal. Inisialisasi dijalankan **non-blocking**
(`unawaited`) dan dibatasi 5 detik agar aplikasi tidak tertahan.

### 5.2 Event non-sensitif

| Event | Parameter | Kapan dicatat |
|---|---|---|
| `app_opened` | `screen_name=notes` | Saat aplikasi dibuka |
| `note_created` | `screen_name=notes` | Setelah catatan berhasil disimpan |
| `beta_feedback_sent` | `screen_name=settings` | Tombol event uji di pengaturan |
| `fatal_error` | `error_type` | Error fatal dari handler global |
| `non_fatal_error` | `error_type` | Error non-fatal |

### 5.3 Sanitasi

`sanitizeParameters` hanya mengizinkan `screen_name`, `feature`, `action`, dan
`result`. Nilai string dipotong menjadi 64 karakter. Kunci sensitif berikut
selalu dibuang: `email`, `token`, `api_key`, `apikey`, `password`, `secret`,
`note`, `title`, `body`, `content`, `query`, `user_id`, `uid`. Dengan demikian
isi catatan dan identitas pengguna tidak pernah masuk ke log atau Analytics.

## 6. Bukti Telemetry

Logcat dari sesi uji pada build release (sudah disaring, tanpa data pribadi):

```text
12-06 16:52:24.864 W FirebaseApp: Default FirebaseApp failed to initialize
  because no default options were found. This usually means that
  com.google.gms:google-services was not applied to your gradle project.
12-06 16:52:24.864 I FirebaseInitProvider: FirebaseApp initialization unsuccessful
12-06 16:52:25.661 E FA      : Missing google_app_id. Firebase Analytics disabled.
12-06 16:52:25.670 E FA      : Uploading is not possible. App measurement disabled
12-06 16:52:26.333 I flutter : TELEMETRY event=app_opened params={screen_name: notes}
12-06 16:52:26.457 I flutter : Telemetry: Firebase tidak tersedia
  (PlatformException); memakai fallback lokal.
12-06 16:52:32.878 I flutter : TELEMETRY event=beta_feedback_sent
  params={screen_name: settings}
12-06 16:53:21.134 I flutter : TELEMETRY event=note_created
  params={screen_name: notes}
```

Log mentah: [`telemetry-logcat.txt`](telemetry-logcat.txt).

Bukti visual:

- [`../screenshots/02-settings-release-monitoring.png`](../screenshots/02-settings-release-monitoring.png)
  menampilkan `Versi 1.0.2+3 • Fallback lokal`.
- [`../screenshots/03-event-beta-feedback.png`](../screenshots/03-event-beta-feedback.png)
  menampilkan snackbar `Event beta_feedback_sent dicatat tanpa data pribadi.`
- [`../screenshots/04-note-created-event.png`](../screenshots/04-note-created-event.png)
  menampilkan catatan tersimpan dan event `note_created` di logcat.

### 6.1 Verifikasi dashboard

Verifikasi di dashboard Crashlytics/Analytics **tidak dapat dilakukan** karena
project Firebase tidak tersedia. Yang dapat diverifikasi adalah:

- event tercatat di logcat dengan nama dan parameter yang benar;
- tidak ada data sensitif pada parameter;
- build tidak crash dan tidak ANR setelah perbaikan inisialisasi.

## 7. Hasil Uji pada Perangkat

| # | Skenario | Hasil yang diharapkan | Hasil aktual |
|---|---|---|---|
| 1 | Buka aplikasi | Home tampil, event `app_opened` tercatat | Sesuai |
| 2 | Buka Pengaturan | Kartu Rilis & Monitoring menampilkan versi & mode | `1.0.2+3 • Fallback lokal` |
| 3 | Tekan kirim event uji | Snackbar konfirmasi, `beta_feedback_sent` tercatat | Sesuai |
| 4 | Buat catatan | Catatan tersimpan, `note_created` tercatat | Sesuai |
| 5 | Cek stabilitas startup | Tidak ada ANR/crash | Tidak ditemukan ANR |

## 8. Temuan

| # | Temuan | Bukti | Dampak |
|---|---|---|---|
| 1 | Firebase tidak terkonfigurasi | `Missing google_app_id`, `FirebaseApp initialization unsuccessful` | Crashlytics/Analytics tidak aktif; dashboard tidak dapat diverifikasi |
| 2 | Inisialisasi Firebase awal menahan startup | Startup lambat/berisiko ANR sebelum perbaikan | Diperbaiki dengan `unawaited` + timeout 5 detik |
| 3 | `package_info_plus` memunculkan peringatan KGP | Log build: "plugins that apply KGP" | Belum memblokir build; perlu upgrade saat Flutter mewajibkan |
| 4 | `screencap` emulator kadang menghasilkan frame hitam | Screenshot 15.580 byte (polos) | Bukan bug aplikasi; diatasi dengan mode GPU SwiftShader |
| 5 | Signing masih debug key | `android/app/build.gradle.kts` | Artefak belum layak untuk Play Store |

## 9. Dampak

- Pengguna build beta dapat menjalankan alur utama (buka aplikasi, buat catatan,
  buka pengaturan) tanpa crash.
- Tim belum memiliki visibilitas crash produksi karena Crashlytics belum aktif.
  Keputusan rilis harus mengandalkan pengujian manual sampai Firebase
  dikonfigurasi.
- Tidak ada risiko kebocoran data melalui telemetry karena event dibatasi dan
  parameter disanitasi.

## 10. Keputusan

**Lanjutkan sebagai build beta internal, tahan distribusi lebih luas.**

Alasan:

- Alur utama stabil dan 76 test lulus; tidak ada crash/ANR pada perangkat uji.
- Namun Crashlytics/Analytics belum aktif dan belum ada verifikasi dashboard,
  sehingga belum ada sinyal produksi yang memadai untuk distribusi luas.
- Signing masih debug key, jadi belum memenuhi syarat unggah Play Store.

## 11. Langkah Berikutnya

1. Sediakan project Firebase dan jalankan `flutterfire configure` untuk
   menghasilkan `google-services.json`/`firebase_options.dart` dengan package
   `com.example.week5_offline_notes`.
2. Verifikasi event dan crash pada dashboard Crashlytics/Analytics, lalu simpan
   tangkapan layar sebagai bukti.
3. Siapkan keystore produksi dan `key.properties` (jangan di-commit), lalu
   konfigurasikan `signingConfigs.release`.
4. Bila tersedia, unggah AAB ke **Play Console Internal testing** atau
   **Firebase App Distribution** dan undang tester.
5. Naikkan `versionCode` untuk setiap unggahan baru dan buat tag setelah run CI
   hijau.
6. Tambahkan uji crash non-fatal/fatal terkontrol pada perangkat uji setelah
   Crashlytics aktif.

## 12. Penggunaan AI

- **Alat:** asisten coding AI (agent) dipakai untuk menyusun service telemetry,
  sanitasi parameter, workflow CI, dan kerangka laporan.
- **Konteks log yang disamarkan:** log yang diberikan ke AI hanya berisi nama
  event dan parameter kategori (`screen_name`, `error_type`). Email, token,
  ID pengguna, dan isi catatan dihapus sebelum dianalisis.
- **Verifikasi saran AI:**
  - `flutter analyze --fatal-infos` dan `flutter test` (76 test) dijalankan ulang
    setelah perubahan.
  - Build APK/AAB dijalankan ulang, lalu dipasang dan diuji di emulator.
  - Setiap event diverifikasi lewat logcat dan screenshot, bukan hanya dari
    klaim AI.
  - Saran yang tidak dapat dibuktikan (mis. dashboard Firebase) **tidak**
    ditulis sebagai bukti.

## 13. Refleksi

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Versi/build dan commit yang jelas, hasil format/analyze/test, artefak APK/AAB,
   bukti instalasi dan pengujian alur utama, serta event/crash yang terpantau
   tanpa data sensitif.
2. **Bagaimana memutuskan menahan atau melanjutkan rilis?**
   Lanjut bila alur utama stabil dan tidak ada crash fatal. Tahan bila ada
   crash/ANR berulang, kehilangan data, atau telemetry mengirim informasi
   sensitif.
3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Isi catatan, judul, email, token/API key, ID pengguna, dan query pencarian.
   Cukup nama event dan parameter kategori.
