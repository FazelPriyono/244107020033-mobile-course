# Week 13 - CI/CD Automation

Project ini adalah kelanjutan aplikasi **Clean Architecture Notes** dari Week 12.
Fokus Week 13 adalah otomatisasi pemeriksaan kualitas dan build Android melalui
**GitHub Actions**: format, analisis statis, test, build APK/AAB, dan penyimpanan
artefak.

## Status

- Pipeline `Flutter CI` berhasil dijalankan pada commit
  [`39d8316`](https://github.com/FazelPriyono/244107020033-mobile-course/commit/39d83162f40cab9d9c94cbaf575d567402d04798).
- Run sukses: [#2 - Flutter CI](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624741567)
  (push ke `main`, **7m 8s**, seluruh step hijau).
- Seluruh **9 step** berhasil: checkout, setup Flutter, `pub get`, format,
  analyze, test, build APK, build AAB, dan upload artefak.
- **73 test** lulus di CI dan lokal; `flutter analyze --fatal-infos` bersih;
  `dart format` melaporkan **0 changed**.
- Artefak **`android-builds`** tersedia di halaman run: **81,9 MB** (ZIP berisi
  APK dan AAB), retensi **7 hari**.
- Versi aplikasi dinaikkan menjadi **`1.0.1+2`** dan diberi tag **`v1.0.1`**
  pada commit yang sudah lulus CI.
- Run pertama sempat gagal di step **Analyze** karena workflow memakai channel
  `stable` tanpa versi yang dipin. Perbaikan dan analisisnya ada di
  [`docs/ci-cd-findings.md`](docs/ci-cd-findings.md).
- Laporan lengkap ada di [`docs/ci-cd-report.md`](docs/ci-cd-report.md).

## Dokumentasi Tangkapan Layar

| Screenshot | Keterangan |
| :---: | :--- |
| ![Hasil Workflow](screenshots/hasil-workflow.png) | **1. Seluruh Step Workflow Berhasil**<br>Run `#2` pada commit `39d8316`: setup, format, analyze, test, build APK, build AAB, dan upload artefak semuanya bertanda hijau. |
| ![Hasil Artefak](screenshots/hasil-artifact.png) | **2. Ringkasan Run dan Artefak**<br>Status `Success`, durasi `7m 8s`, dan artefak `android-builds` berukuran `81.9 MB` yang dihasilkan dari run tersebut. |

> Log mentah GitHub Actions hanya dapat dibuka setelah sign in. Tangkapan layar
> di atas diambil dari halaman publik run dan job yang menampilkan status setiap
> step serta artefak. Bukti hasil test, analyze, dan build secara lokal
> didokumentasikan pada bagian **Hasil Lokal** dan `docs/ci-cd-report.md`.

## Alur Pipeline

```text
push / pull_request ke main
        |
        v
checkout -> setup Flutter 3.47.1 -> flutter pub get
        |
        v
dart format --set-exit-if-changed -> flutter analyze --fatal-infos
        |
        v
flutter test --coverage (73 test)
        |
        v
flutter build apk --release -> flutter build appbundle --release
        |
        v
upload-artifact: android-builds (APK + AAB, 7 hari)
```

| # | Step | Perintah / Action | Hasil |
|---|---|---|---|
| 1 | Checkout repository | `actions/checkout@v7` | sukses |
| 2 | Set up Flutter | `subosito/flutter-action@v2`, Flutter `3.47.1` | sukses |
| 3 | Install dependencies | `flutter pub get` | sukses |
| 4 | Check formatting | `dart format --output=none --set-exit-if-changed lib test integration_test` | 0 changed |
| 5 | Analyze | `flutter analyze --fatal-infos` | no issues |
| 6 | Run tests with coverage | `flutter test --coverage` | 73 test lulus |
| 7 | Build release APK | `flutter build apk --release` | sukses |
| 8 | Build release AAB | `flutter build appbundle --release` | sukses |
| 9 | Upload Android artifacts | `actions/upload-artifact@v7` | `android-builds` |

Workflow berada di [`../.github/workflows/flutter-ci.yml`](../.github/workflows/flutter-ci.yml).
Karena repository berisi project kumulatif per minggu, workflow memakai
`working-directory: 13-week-13-ci-cd-automation` agar hanya project Week 13 yang
diperiksa dan dibangun.

## Hasil Lokal

Dijalankan pada Windows 11 dengan Flutter 3.47.1 / Dart 3.13.1:

```text
$ dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 56 files (0 changed) in 0.18 seconds.

$ flutter analyze --fatal-infos
Analyzing 13-week-13-ci-cd-automation...
No issues found! (ran in 3.1s)

$ flutter test
00:08 +73: All tests passed!
```

Build Android lokal juga berhasil:

| Artefak | Lokasi | Ukuran |
|---|---|---:|
| APK release | `build/app/outputs/flutter-apk/app-release.apk` | 56,7 MB |
| AAB release | `build/app/outputs/bundle/release/app-release.aab` | 55,7 MB |

## Hasil CI

| Item | Nilai |
|---|---|
| Workflow | `Flutter CI` (`flutter-ci.yml`) |
| Event | `push` ke `main` |
| Run | [#2](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624741567) |
| Commit | `39d83162f40cab9d9c94cbaf575d567402d04798` |
| Mulai | 2026-12-06 07:49:28 UTC |
| Selesai | 2026-12-06 07:56:36 UTC |
| Durasi | 7m 8s (job 7m 6s) |
| Status | **success** |
| Artefak | `android-builds`, 85.926.303 byte (81,9 MB), retensi 7 hari |

Run pertama ([#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624425396))
gagal di step **Analyze** setelah 53 detik. Penyebabnya adalah ketidaksesuaian
versi Flutter: workflow memakai `channel: stable` yang bergerak, sedangkan
pemeriksaan lokal memakai Flutter 3.47.1. Setelah versi dipin ke `3.47.1`,
seluruh step berhasil. Detail ada di
[`docs/ci-cd-findings.md`](docs/ci-cd-findings.md).

## Cara Menjalankan

```bash
cd 13-week-13-ci-cd-automation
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

Workflow dapat dipicu dengan push/PR ke `main` atau manual melalui
**Actions -> Flutter CI -> Run workflow**.

## Versioning

- `pubspec.yaml` memakai `version: 1.0.1+2`.
  - `1.0.1` adalah `versionName` (semantic versioning: patch untuk perbaikan).
  - `2` adalah `versionCode` Android; naikkan setiap kali mengunggah build baru.
- Tag `v1.0.1` dibuat pada commit yang sudah lolos CI, sehingga source, log
  pipeline, dan artefak dapat ditelusuri ke commit yang sama.
- Untuk rilis berikutnya: naikkan versi/build number, jalankan pipeline, unduh
  artefak, lalu buat tag baru setelah run hijau.

## Keamanan dan Batasan

- Workflow hanya memakai `permissions: contents: read`; tidak ada token tulis
  atau secret yang disimpan di repository.
- API key AI diisi pengguna saat runtime dan disimpan melalui
  `flutter_secure_storage`; aplikasi juga memiliki fallback ke
  `shared_preferences` bila secure storage tidak tersedia. Key tidak pernah
  dimasukkan ke workflow.
- Build release masih ditandatangani dengan **debug key**
  (`android/app/build.gradle.kts`). Artefak ini cocok untuk uji internal, tetapi
  **belum siap** diunggah ke Google Play.
- Artefak Actions disimpan 7 hari dan dapat diunduh oleh pengguna yang memiliki
  akses ke repository. Jangan pernah menaruh keystore atau secret di dalam
  build.
- Action pihak ketiga dipin ke tag major (`v7`, `v2`), belum ke commit SHA.
  Untuk rantai pasok yang lebih ketat, pin ke SHA dan aktifkan Dependabot.
- Pipeline ini adalah **CI + continuous delivery sederhana** (menyimpan
  artefak), bukan continuous deployment ke Play Store.

## Struktur Folder

```text
13-week-13-ci-cd-automation/
|-- android/                  # konfigurasi Android untuk build CI
|-- docs/
|   |-- ci-cd-report.md       # laporan pipeline dan hasil run
|   `-- ci-cd-findings.md     # temuan, kegagalan, dan risiko
|-- integration_test/
|-- lib/
|-- screenshots/
|   |-- hasil-artifact.png
|   `-- hasil-workflow.png
|-- test/
|-- pubspec.yaml              # versi 1.0.1+2
`-- README.md
```

## Tindakan Manual yang Masih Diperlukan

1. Buka halaman run, login ke GitHub, lalu unduh artefak `android-builds` untuk
   memverifikasi isi ZIP (APK + AAB).
2. Untuk distribusi Play Store: buat keystore produksi, simpan material signing
   di GitHub Actions Secrets, ubah `signingConfig` release, lalu build ulang AAB.
3. Aktifkan branch protection yang mewajibkan job `Flutter CI` lulus sebelum
   merge ke `main` (opsional, tetapi disarankan).
4. Tinjau kembali penanganan API key AI: fallback `shared_preferences` menyimpan
   key tanpa enkripsi, dan key dikirim sebagai query parameter ke endpoint
   Google. Pertimbangkan menghapus fallback dan memakai header saja.
5. Jika repository memakai environment/protection rules, pastikan workflow
   diizinkan berjalan dan artefak dapat diunduh oleh reviewer.
