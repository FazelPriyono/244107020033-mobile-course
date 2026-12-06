# Week 14 - Deployment & Monitoring

Project ini adalah kelanjutan aplikasi **Clean Architecture Notes** dari Week 13.
Fokus Week 14 adalah menyiapkan **kandidat rilis beta**, mendistribusikannya ke
perangkat uji, serta memantau crash dan penggunaan fitur melalui
**Firebase Crashlytics** dan **Firebase Analytics** (dengan fallback lokal bila
project Firebase tidak tersedia).

## Status

- Versi aplikasi dinaikkan menjadi **`1.0.2+3`** dan diberi tag **`v1.0.2`**.
- Workflow baru `Flutter CI (Week 14)` **hijau** pada run
  [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47636226453)
  (commit `7b6476d`, 6m 27s, seluruh 10 step sukses).
- **76 test** lulus, `flutter analyze --fatal-infos` bersih, dan
  `dart format` melaporkan **0 changed**.
- Artefak rilis lokal berhasil dibangun:
  - APK release **57,9 MB** (`60.722.976` byte)
  - AAB release **57,8 MB** (`60.573.304` byte)
- Build release dipasang dan dijalankan pada **emulator Pixel 7**
  (`Android 16`, API 36), package `com.example.week5_offline_notes`,
  `versionName 1.0.2`, `versionCode 3`.
- Telemetry berjalan dalam **mode fallback lokal** karena repository tidak
  memiliki `google-services.json`/`firebase_options.dart` dan tidak ada akses
  project Firebase. Event `app_opened`, `note_created`, dan
  `beta_feedback_sent` tercatat di logcat tanpa data pribadi.
- **Dashboard Firebase tidak dibuat atau difabrikasi.** Keterbatasan dan
  demonstrasi alternatif dijelaskan di
  [`docs/release-report.md`](docs/release-report.md).
- Laporan lengkap ada di [`docs/release-report.md`](docs/release-report.md).
  Log telemetry mentah (sudah disaring) ada di
  [`docs/telemetry-logcat.txt`](docs/telemetry-logcat.txt).

## Dokumentasi Tangkapan Layar

| Screenshot | Keterangan |
| :---: | :--- |
| ![Home Week 14](screenshots/01-home-week14.png) | **1. Build beta berjalan di perangkat**<br>Header `Week 14 • Deployment & Monitoring` pada APK release `1.0.2+3` yang dipasang di emulator Pixel 7. |
| ![Rilis & Monitoring](screenshots/02-settings-release-monitoring.png) | **2. Kartu Rilis & Monitoring**<br>Halaman pengaturan menampilkan versi `1.0.2+3` dan mode telemetry `Fallback lokal`. |
| ![Event beta_feedback_sent](screenshots/03-event-beta-feedback.png) | **3. Event Analytics non-sensitif**<br>Menekan tombol kirim mencatat `beta_feedback_sent` dengan parameter `screen_name=settings`; snackbar menegaskan tidak ada data pribadi. |
| ![Event note_created](screenshots/04-note-created-event.png) | **4. Alur utama tetap berfungsi**<br>Membuat catatan memicu event `note_created` (`screen_name=notes`) sekaligus membuktikan alur CRUD berjalan pada build rilis. |

## Alur Rilis Beta

```text
commit kandidat (lulus format + analyze + test)
        |
        v
naikkan version/build -> build APK + AAB release
        |
        v
distribusi (Internal testing / App Distribution / instal langsung)
        |
        v
uji alur utama di perangkat -> catat versi, perangkat, langkah, hasil
        |
        v
monitoring: crash + event non-sensitif -> triage -> keputusan lanjut/tahan
```

| Tahap | Yang dilakukan | Bukti |
|---|---|---|
| Kandidat | `version: 1.0.2+3`, tag `v1.0.2`, commit tercatat | `pubspec.yaml`, tag Git |
| Pemeriksaan | format, analyze, test, build APK/AAB | bagian **Hasil Lokal** |
| Distribusi | instal APK release ke emulator Pixel 7 | `screenshots/01-home-week14.png` |
| Monitoring | Crashlytics + Analytics dengan fallback lokal | `docs/telemetry-logcat.txt` |
| Triage | tinjau event dan error, tentukan keputusan | `docs/release-report.md` |

## Monitoring dan Telemetry

Telemetry dibungkus oleh `lib/core/monitoring/telemetry.dart`:

- Mencoba `Firebase.initializeApp()` dengan batas waktu **5 detik**.
- Bila berhasil, event dikirim ke **Firebase Analytics** dan error ke
  **Crashlytics**.
- Bila gagal (mis. tanpa `google-services.json`), service otomatis memakai
  **fallback lokal**: event disimpan di memori dan dicetak ke logcat.
- Inisialisasi dijalankan **non-blocking** (`unawaited`) agar aplikasi tidak
  tertahan saat Firebase tidak tersedia.
- `FlutterError.onError` dan `PlatformDispatcher.instance.onError` meneruskan
  error fatal ke telemetry.

Event yang dicatat sengaja tidak sensitif:

| Event | Parameter | Arti |
|---|---|---|
| `app_opened` | `screen_name=notes` | Aplikasi dibuka |
| `note_created` | `screen_name=notes` | Catatan berhasil disimpan |
| `beta_feedback_sent` | `screen_name=settings` | Tombol umpan balik beta ditekan |
| `fatal_error` / `non_fatal_error` | `error_type` | Error yang tertangkap handler global |

`sanitizeParameters` hanya mengizinkan kunci `screen_name`, `feature`,
`action`, `result`, memotong nilai string menjadi 64 karakter, dan membuang
kunci sensitif seperti `email`, `token`, `api_key`, `password`, `note`,
`title`, `body`, `query`, dan `user_id`. Isi catatan **tidak pernah** dikirim.

## Hasil Lokal

Dijalankan pada Windows 11 dengan Flutter 3.47.1 / Dart 3.13.1:

```text
$ dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 59 files (0 changed) in 0.19 seconds.

$ flutter analyze --fatal-infos
Analyzing 14-week-14-deployment-monitoring...
No issues found! (ran in 3.4s)

$ flutter test
00:09 +76: All tests passed!
```

Build Android lokal:

| Artefak | Lokasi | Ukuran |
|---|---|---:|
| APK release | `build/app/outputs/flutter-apk/app-release.apk` | 57,9 MB |
| AAB release | `build/app/outputs/bundle/release/app-release.aab` | 57,8 MB |

## Bukti Telemetry (logcat)

Build release tanpa konfigurasi Firebase mencatat bahwa Analytics dinonaktifkan
dan service beralih ke fallback lokal:

```text
W FirebaseApp: Default FirebaseApp failed to initialize because no default
  options were found.
E FA      : Missing google_app_id. Firebase Analytics disabled.
I flutter : TELEMETRY event=app_opened params={screen_name: notes}
I flutter : Telemetry: Firebase tidak tersedia (PlatformException); memakai
  fallback lokal.
I flutter : TELEMETRY event=beta_feedback_sent params={screen_name: settings}
I flutter : TELEMETRY event=note_created params={screen_name: notes}
```

Log lengkap: [`docs/telemetry-logcat.txt`](docs/telemetry-logcat.txt).

## Hasil CI

Workflow baru `Flutter CI (Week 14)` ada di
[`../.github/workflows/flutter-ci-week14.yml`](../.github/workflows/flutter-ci-week14.yml)
dan hanya membangun folder Week 14.

| Item | Nilai |
|---|---|
| Run | [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47636226453) |
| Commit | `7b6476dd61d5cda78026eda43308b968f860b3d5` |
| Status | **success** |
| Durasi | 6m 27s (job 6m 26s) |
| Test di CI | 76 test lulus |
| Artefak | `android-builds-week14`, 88.898.746 byte (84,8 MB), retensi 7 hari |

Seluruh 10 step berhasil: checkout, setup Flutter 3.47.1, `pub get`, format,
analyze, test, build APK, build AAB, upload artefak, dan post-step. Detail ada di
[`docs/release-report.md`](docs/release-report.md).

## Cara Menjalankan

```bash
cd 14-week-14-deployment-monitoring
flutter pub get
flutter run
```

Menjalankan pemeriksaan yang sama dengan CI:

```bash
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --release
flutter build appbundle --release
```

## Versioning

- `pubspec.yaml` memakai `version: 1.0.2+3`.
  - `1.0.2` adalah `versionName` (patch: penambahan monitoring dan perbaikan
    inisialisasi).
  - `3` adalah `versionCode`; naikkan setiap kali mengunggah build baru.
- Tag `v1.0.2` dibuat pada commit yang sudah lolos CI, sehingga source, log
  pipeline, dan artefak dapat ditelusuri ke commit yang sama.

## Keamanan dan Batasan

- Build release masih ditandatangani dengan **debug key**
  (`android/app/build.gradle.kts`). Artefak ini cocok untuk uji internal, tetapi
  **belum siap** diunggah ke Google Play.
- Tidak ada `google-services.json`/`firebase_options.dart`, sehingga
  Crashlytics/Analytics **belum aktif**. Dashboard Firebase tidak dapat
  diverifikasi dan tidak dibuat secara palsu.
- Tidak ada akses Play Console atau Firebase App Distribution; distribusi
  didemonstrasikan lewat instalasi APK langsung ke emulator.
- Log yang dianalisis disaring agar tidak memuat email, token, ID pengguna, atau
  isi catatan.
- Pipeline ini adalah **CI + continuous delivery sederhana** (menyimpan
  artefak), bukan continuous deployment ke Play Store.

## Refleksi

1. **Bukti apa yang diperlukan sebelum memperluas distribusi beta?**
   Versi/build dan commit yang jelas, hasil format/analyze/test, build APK/AAB,
   bukti instalasi pada perangkat, alur utama yang lolos, serta event dan crash
   yang terpantau tanpa data sensitif.
2. **Bagaimana memutuskan menahan atau melanjutkan rilis?**
   Lanjutkan bila alur utama stabil dan tidak ada crash fatal pada versi uji.
   Tahan bila ada crash/ANR berulang, kehilangan data, atau telemetry
   mengirim informasi sensitif.
3. **Data apa yang tidak perlu dikirim ke layanan monitoring?**
   Isi catatan, judul, email, token/API key, ID pengguna, dan query pencarian.
   Cukup nama event dan parameter kategori seperti `screen_name`.

## Struktur Folder

```text
14-week-14-deployment-monitoring/
|-- android/                       # konfigurasi Android untuk build rilis
|-- docs/
|   |-- release-report.md          # laporan rilis beta dan monitoring
|   `-- telemetry-logcat.txt       # potongan logcat telemetry (disaring)
|-- integration_test/
|-- lib/
|   `-- core/monitoring/
|       |-- telemetry.dart         # Crashlytics/Analytics + fallback lokal
|       `-- telemetry_provider.dart
|-- screenshots/
|   |-- 01-home-week14.png
|   |-- 02-settings-release-monitoring.png
|   |-- 03-event-beta-feedback.png
|   `-- 04-note-created-event.png
|-- test/
|-- pubspec.yaml                   # versi 1.0.2+3
`-- README.md
```
