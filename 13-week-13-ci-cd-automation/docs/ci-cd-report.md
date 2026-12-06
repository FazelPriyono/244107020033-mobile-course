# Laporan CI/CD - Week 13

Dokumen ini menjelaskan pipeline CI/CD yang ditambahkan pada aplikasi
**Clean Architecture Notes** (project kumulatif Week 7-12), hasil eksekusinya di
GitHub Actions, artefak yang dihasilkan, serta batasan yang masih perlu
ditangani sebelum rilis produksi.

## 1. Ringkasan

| Item | Nilai |
|---|---|
| Workflow | `Flutter CI` |
| File | `.github/workflows/flutter-ci.yml` |
| Project | `13-week-13-ci-cd-automation` |
| Trigger | `push` dan `pull_request` ke `main`, `workflow_dispatch` |
| Runner | `ubuntu-latest` |
| Flutter | `3.47.1` (stable, dipin) |
| Jumlah step | 9 step utama + step bawaan runner |
| Status run terakhir | **success** |
| Run terakhir | [#2](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624741567) |
| Commit | `39d83162f40cab9d9c94cbaf575d567402d04798` |
| Durasi | 7m 8s (job 7m 6s) |
| Artefak | `android-builds` (APK + AAB), 81,9 MB, retensi 7 hari |

## 2. Lingkungan

### 2.1 Lokal

| Komponen | Nilai |
|---|---|
| Sistem operasi | Windows 11 |
| Flutter / Dart | Flutter 3.47.1 (stable) / Dart 3.13.1 |
| Java | JDK 25 |
| Android build | Gradle 9.3.1, AGP 9.1.0, Kotlin 2.4.0 |
| Perintah | `flutter analyze`, `flutter test`, `flutter build apk/appbundle` |

### 2.2 CI

| Komponen | Nilai |
|---|---|
| Runner | GitHub-hosted `ubuntu-latest` |
| Flutter | 3.47.1 via `subosito/flutter-action@v2` |
| Cache | aktif (`cache: true`) |
| Permission | `contents: read` |
| Timeout job | 30 menit |
| Concurrency | `${{ github.workflow }}-${{ github.ref }}`, cancel-in-progress |

Versi Flutter dipin agar hasil `dart format` dan `flutter analyze` konsisten
dengan lokal. Tanpa pin, channel `stable` dapat berubah sewaktu-waktu dan
memunculkan aturan lint baru yang membuat pipeline gagal tanpa perubahan kode.

## 3. Alur Pipeline

```text
Commit / Pull Request
        |
        v
[1] Checkout repository
        |
        v
[2] Set up Flutter 3.47.1 + cache
        |
        v
[3] flutter pub get
        |
        v
[4] dart format --set-exit-if-changed
        |
        v
[5] flutter analyze --fatal-infos
        |
        v
[6] flutter test --coverage
        |
        v
[7] flutter build apk --release
        |
        v
[8] flutter build appbundle --release
        |
        v
[9] upload-artifact: android-builds
```

Job berhenti pada kegagalan pertama. Jika format, analyze, atau test gagal,
build dan upload artefak tidak dijalankan. Dengan demikian artefak yang
tersimpan hanya berasal dari commit yang lolos seluruh pemeriksaan.

## 4. Konfigurasi Workflow

### 4.1 Trigger dan permission

```yaml
on:
  push:
    branches: [main]
  pull_request:
    branches: [main]
  workflow_dispatch:

permissions:
  contents: read
```

- `push` memeriksa branch utama setelah perubahan masuk.
- `pull_request` memeriksa perubahan sebelum merge.
- `workflow_dispatch` memungkinkan run manual dari UI Actions.
- `contents: read` adalah permission minimum; workflow tidak perlu menulis ke
  repository.

### 4.2 Working directory

Repository berisi satu folder per minggu. Workflow memakai:

```yaml
defaults:
  run:
    working-directory: 13-week-13-ci-cd-automation
```

Semua step `run` dijalankan di folder Week 13, sehingga pipeline tidak
terganggu oleh project minggu lain. Step `uses` tidak terpengaruh
`working-directory`, karena itu path artefak diberi prefix folder secara
eksplisit:

```yaml
path: |
  13-week-13-ci-cd-automation/build/app/outputs/flutter-apk/app-release.apk
  13-week-13-ci-cd-automation/build/app/outputs/bundle/release/app-release.aab
```

### 4.3 Pemeriksaan kualitas

```yaml
- name: Check formatting
  run: dart format --output=none --set-exit-if-changed lib test integration_test

- name: Analyze
  run: flutter analyze --fatal-infos

- name: Run tests with coverage
  run: flutter test --coverage
```

- `dart format --output=none` tidak menulis ulang file; `--set-exit-if-changed`
  membuat job gagal jika ada file yang belum terformat.
- `flutter analyze --fatal-infos` memperlakukan info sebagai error, sehingga
  peringatan sekecil apa pun menggagalkan pipeline.
- `flutter test --coverage` menghasilkan `coverage/lcov.info`. File ini tidak
  di-commit dan tidak diunggah sebagai artefak pada pipeline ini.

### 4.4 Build dan artefak

```yaml
- name: Build release APK
  run: flutter build apk --release

- name: Build release AAB
  run: flutter build appbundle --release

- name: Upload Android artifacts
  uses: actions/upload-artifact@v7
  with:
    name: android-builds
    path: |
      13-week-13-ci-cd-automation/build/app/outputs/flutter-apk/app-release.apk
      13-week-13-ci-cd-automation/build/app/outputs/bundle/release/app-release.aab
    if-no-files-found: error
    retention-days: 7
```

`if-no-files-found: error` mencegah job dianggap sukses ketika file build tidak
benar-benar dihasilkan. Retensi 7 hari cukup untuk review tugas, tetapi tidak
untuk arsip rilis jangka panjang.

## 5. Hasil Lokal

Pemeriksaan dijalankan sebelum push agar kegagalan diketahui lebih cepat.

### 5.1 Format

```text
PS ...\13-week-13-ci-cd-automation> dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 56 files (0 changed) in 0.18 seconds.
```

### 5.2 Analyze

```text
PS ...\13-week-13-ci-cd-automation> flutter analyze --fatal-infos
Analyzing 13-week-13-ci-cd-automation...
No issues found! (ran in 3.1s)
```

### 5.3 Test

```text
PS ...\13-week-13-ci-cd-automation> flutter test
00:08 +73: All tests passed!
```

Seluruh 73 test (46 test bawaan Week 7-11 + 27 test Week 12) tetap lulus setelah
project dipindahkan ke folder Week 13 dan nama package diubah menjadi
`week13_ci_cd_automation`.

### 5.4 Build

```text
Built build\app\outputs\flutter-apk\app-release.apk (56.7MB)
Built build\app\outputs\bundle\release\app-release.aab (55.7MB)
```

| Artefak | Ukuran lokal |
|---|---:|
| APK release | 56,7 MB |
| AAB release | 55,7 MB |
| ZIP artefak CI | 81,9 MB (keduanya dikompresi) |

## 6. Hasil CI

### 6.1 Run pertama: gagal di Analyze

| Item | Nilai |
|---|---|
| Run | [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624425396) |
| Commit | `7b42d1b` |
| Status | failure |
| Step gagal | Analyze |
| Durasi | 53 detik |
| Step setelah Analyze | skipped (test, build, upload) |

Step `Check formatting` berhasil, lalu `Analyze` keluar dengan exit code 1.
Workflow saat itu memakai `channel: stable` tanpa `flutter-version`, sehingga
runner dapat memakai versi Flutter yang lebih baru daripada environment lokal.
Aturan analyzer dapat berubah antar versi dan `--fatal-infos` mengubah info
menjadi kegagalan.

Perbaikan yang dilakukan:

1. Pin `flutter-version: 3.47.1` pada `subosito/flutter-action`.
2. Perbarui `actions/checkout` ke `v7` dan `actions/upload-artifact` ke `v7`
   untuk menghindari peringatan Node.js 20 yang sudah deprecated.
3. Jalankan ulang seluruh pemeriksaan lokal dengan versi yang sama.

### 6.2 Run kedua: sukses

| Item | Nilai |
|---|---|
| Run | [#2](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624741567) |
| Commit | `39d83162f40cab9d9c94cbaf575d567402d04798` |
| Event | push ke `main` |
| Mulai | 2026-12-06 07:49:28 UTC |
| Selesai | 2026-12-06 07:56:36 UTC |
| Durasi | 7m 8s |
| Job | 7m 6s |
| Status | **success** |

Status setiap step:

| # | Step | Status |
|---|---|---|
| 1 | Set up job | success |
| 2 | Checkout repository | success |
| 3 | Set up Flutter | success |
| 4 | Install dependencies | success |
| 5 | Check formatting | success |
| 6 | Analyze | success |
| 7 | Run tests with coverage | success |
| 8 | Build release APK | success |
| 9 | Build release AAB | success |
| 10 | Upload Android artifacts | success |
| 11 | Post Set up Flutter | success |
| 12 | Post Checkout repository | success |
| 13 | Complete job | success |

### 6.3 Artefak

| Item | Nilai |
|---|---|
| Nama | `android-builds` |
| ID | `15977411272` |
| Ukuran | 85.926.303 byte (81,9 MB) |
| Dibuat | 2026-12-06 07:56:14 UTC |
| Kedaluwarsa | setelah 7 hari |
| Isi | `app-release.apk` dan `app-release.aab` |

Artefak dapat diunduh dari halaman run pada bagian **Artifacts**. GitHub
mewajibkan sign in untuk mengunduh artefak, sehingga tombol unduh tidak muncul
pada sesi anonim.

## 7. Versioning

`pubspec.yaml` menggunakan:

```yaml
version: 1.0.1+2
```

- `1.0.1` = versi aplikasi (`versionName` Android). Perubahan ini adalah patch
  karena hanya menambah otomatisasi dan perbaikan, tanpa perubahan API/fitur
  yang tidak kompatibel.
- `2` = build number (`versionCode` Android). Nilai ini harus naik untuk setiap
  unggahan baru ke Play Store.
- Tag `v1.0.1` dibuat pada commit yang sudah lolos CI, sehingga artefak dapat
  ditelusuri kembali ke source yang tepat.

## 8. Batasan dan Risiko

1. **Signing release masih debug key.** `android/app/build.gradle.kts` memakai
   `signingConfigs.getByName("debug")`. APK/AAB valid untuk uji internal, tetapi
   tidak layak dipublikasikan.
2. **Belum ada deployment otomatis.** Pipeline menyimpan artefak, tetapi tidak
   mengunggah ke Play Store atau mendistribusikan ke testers. Ini adalah continuous delivery
   sederhana, bukan continuous deployment.
3. **Action belum dipin ke SHA.** `actions/checkout@v7`,
   `actions/upload-artifact@v7`, dan `subosito/flutter-action@v2` mengikuti tag
   major. Tag dapat dipindahkan oleh pemilik action; pin ke commit SHA lebih
   aman untuk rantai pasok.
4. **Artefak hanya 7 hari.** Setelah kedaluwarsa, build harus dijalankan ulang
   dari commit yang sama. Simpan artefak rilis di tempat terpisah bila perlu
   arsip jangka panjang.
5. **API key AI bersifat sensitif.** Key diisi pengguna, disimpan di secure
   storage dengan fallback `shared_preferences`, dan dikirim ke Google API.
   Key tidak boleh dimasukkan ke workflow atau source code.
6. **`--dart-define` bukan tempat menyimpan secret.** Nilai yang dikompilasi ke
   aplikasi dapat diekstrak dari binary. Workflow ini tidak memakai secret apa
   pun.
7. **Log CI memerlukan login.** Untuk investigasi kegagalan, buka run sebagai
   pemilik repository atau gunakan GitHub CLI/API dengan token yang sesuai.

## 9. Cara Memverifikasi Ulang

```bash
cd 13-week-13-ci-cd-automation
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test --coverage
flutter build apk --release
flutter build appbundle --release
```

Setelah push, buka **Actions -> Flutter CI**, pilih run terbaru, dan pastikan:

- seluruh step hijau;
- artefak `android-builds` muncul;
- commit pada halaman run sama dengan commit yang diuji;
- ukuran artefak wajar (puluhan MB, bukan 0 byte).
