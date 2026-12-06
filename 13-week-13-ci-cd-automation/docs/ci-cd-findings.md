# Temuan CI/CD - Week 13

Dokumen ini mencatat masalah yang muncul saat menyiapkan pipeline, akar masalah,
perbaikan yang dilakukan, serta risiko yang belum diselesaikan. Fokusnya adalah
workflow `.github/workflows/flutter-ci.yml` dan build Android pada folder
`13-week-13-ci-cd-automation`.

## Ringkasan

| # | Temuan | Dampak | Status |
|---|---|---|---|
| 1 | Versi Flutter tidak dipin (`channel: stable`) | Analyze gagal di CI, build tidak pernah berjalan | Diperbaiki: pin `3.47.1` |
| 2 | Action lama memakai Node.js 20 | Peringatan deprecation pada job | Diperbaiki: `checkout@v7`, `upload-artifact@v7` |
| 3 | Path artefak tidak mengikuti `working-directory` | Risiko upload gagal / file tidak ditemukan | Diperbaiki: prefix folder |
| 4 | Gradle wrapper tidak di-commit | Build bergantung pada injeksi otomatis Flutter | Diverifikasi, didokumentasikan |
| 5 | Release ditandatangani debug key | Artefak tidak siap Play Store | Belum, perlu keystore produksi |
| 6 | API key AI disimpan/dikirim kurang ketat | Potensi kebocoran credential pengguna | Belum, perlu peninjauan |
| 7 | Action dipin ke tag major, bukan SHA | Risiko supply chain | Belum, peningkatan opsional |
| 8 | Semua push memicu build penuh | Waktu runner terbuang untuk perubahan dokumen | Belum, dapat ditambah `paths-ignore` |

---

## 1. Analyze gagal karena versi Flutter tidak dipin

### Gejala

Run pertama
([#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624425396))
pada commit `7b42d1b` berakhir **failure** setelah 53 detik:

```text
Check formatting  -> success
Analyze           -> failure (exit code 1)
Run tests         -> skipped
Build APK         -> skipped
Build AAB         -> skipped
Upload artifacts  -> skipped
```

Pemeriksaan lokal dengan Flutter 3.47.1 justru bersih:

```text
Analyzing 13-week-13-ci-cd-automation...
No issues found!
```

### Akar masalah

Workflow awal memakai:

```yaml
- uses: subosito/flutter-action@v2
  with:
    channel: stable
```

`stable` adalah channel yang bergerak. Runner dapat memasang rilis Flutter yang
lebih baru daripada SDK lokal. Analyzer Dart dapat menambahkan aturan/lint baru
antar versi, dan `flutter analyze --fatal-infos` memperlakukan setiap info
sebagai error. Akibatnya kode yang sama bisa lulus di lokal tetapi gagal di CI.

Log mentah run memerlukan sign in, sehingga pesan lint spesifik tidak dapat
dibaca dari sesi anonim. Kesimpulan ini didukung oleh fakta bahwa:

1. format lulus;
2. analyze lokal dengan 3.47.1 lulus;
3. setelah versi dipin ke 3.47.1, analyze di CI lulus tanpa perubahan kode
   produksi.

### Perbaikan

```yaml
- uses: subosito/flutter-action@v2
  with:
    flutter-version: 3.47.1
    channel: stable
    cache: true
```

Versi yang dipin sama dengan environment lokal dan `pubspec.yaml`
(`sdk: ^3.13.1`). Run kedua
([#2](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47624741567))
sukses dengan seluruh step hijau.

### Pelajaran

CI harus reproducible. Untuk project tim, pin versi SDK di workflow atau gunakan
file versi (misalnya `.fvmrc`/FVM) agar lokal dan CI memakai versi yang sama.
Jangan menghapus `--fatal-infos` hanya agar pipeline terlihat hijau; perbaiki
penyebab atau samakan versi tool.

---

## 2. Peringatan Node.js 20 pada action lama

### Gejala

Run pertama menampilkan annotation pada step **Complete job**:

```text
Node.js 20 is deprecated. The following actions target Node.js 20 but are being
forced to run on Node.js 24: actions/checkout@v4.
```

### Perbaikan

- `actions/checkout@v4` -> `actions/checkout@v7`
- `actions/upload-artifact@v4` -> `actions/upload-artifact@v7`

Kedua versi sudah mendukung runner terbaru dan tidak lagi memunculkan peringatan
tersebut pada run kedua. `subosito/flutter-action@v2` tetap dipakai karena versi
major terbarunya masih `v2`.

---

## 3. Path artefak dan `working-directory`

`working-directory` pada workflow hanya berlaku untuk step `run`, bukan untuk
step `uses`. Karena itu path artefak harus dihitung dari root repository:

```yaml
path: |
  13-week-13-ci-cd-automation/build/app/outputs/flutter-apk/app-release.apk
  13-week-13-ci-cd-automation/build/app/outputs/bundle/release/app-release.aab
```

Jika hanya memakai `build/...`, action akan mencari file di root repository dan
gagal. `if-no-files-found: error` sengaja dipakai agar kesalahan path langsung
terlihat sebagai kegagalan, bukan job sukses dengan artefak kosong.

---

## 4. Gradle wrapper tidak tersimpan di repository

`android/.gitignore` mengabaikan `gradlew`, `gradlew.bat`, dan
`gradle/wrapper/gradle-wrapper.jar`. Build tetap berhasil karena Flutter
menginjeksi wrapper dari cache SDK saat build (perilaku
`injectGradleWrapperIfNeeded`). Namun ada implikasi:

- build CI bergantung pada versi Flutter yang dipin untuk menyediakan wrapper
  yang cocok;
- jika suatu saat wrapper perlu dikustomisasi, file tersebut harus di-commit
  secara eksplisit;
- pengembang baru tidak bisa menjalankan `./gradlew` sebelum menjalankan build
  Flutter pertama.

Untuk tugas ini, build APK/AAB di CI dan lokal sudah membuktikan mekanisme
tersebut berjalan. Tidak ada perubahan yang diperlukan.

---

## 5. Release masih memakai debug signing

`android/app/build.gradle.kts`:

```kotlin
release {
    signingConfig = signingConfigs.getByName("debug")
}
```

Konsekuensi:

- APK/AAB bisa diinstal untuk uji internal;
- Google Play akan menolak atau menganggap build tidak ditandatangani dengan
  kunci rilis yang benar;
- kunci debug tidak boleh dianggap sebagai identitas rilis.

Langkah produksi:

1. Buat keystore rilis di luar repository.
2. Simpan path, password, alias, dan key password sebagai GitHub Actions
   Secrets.
3. Buat `key.properties` saat workflow berjalan (jangan di-commit).
4. Ubah `signingConfig` release untuk membaca konfigurasi tersebut.
5. Batasi workflow rilis agar tidak berjalan pada pull request dari fork.

---

## 6. Penanganan API key AI

Berdasarkan `lib/features/ai_chat/data/datasources/ai_remote_datasource.dart`:

- key diisi pengguna dan disimpan di `flutter_secure_storage`;
- jika secure storage gagal, kode memiliki fallback ke `shared_preferences`
  (penyimpanan biasa, tidak terenkripsi);
- key dikirim ke endpoint Google Generative Language API sebagai query
  parameter `?key=...` dan juga header `x-goog-api-key`.

Risiko:

- fallback `shared_preferences` dapat dibaca pada perangkat yang di-root atau
  melalui backup;
- query parameter lebih mudah tercatat di log proxy/perantara dibanding header;
- key pengguna dapat disalahgunakan jika perangkat atau log bocor.

Rekomendasi:

- hapus fallback plaintext, atau beri peringatan eksplisit;
- kirim key hanya lewat header;
- gunakan backend perantara bila aplikasi dipakai banyak pengguna;
- rotasi key yang pernah terekspos.

Workflow CI tidak memakai API key dan tidak menyimpan secret apa pun, sehingga
temuan ini tidak memengaruhi pipeline. Namun tetap relevan untuk risiko rilis.

---

## 7. Action dipin ke tag major

Workflow memakai:

```yaml
actions/checkout@v7
actions/upload-artifact@v7
subosito/flutter-action@v2
```

Tag major lebih mudah dirawat, tetapi tag dapat dipindahkan. Untuk keamanan
rantai pasok yang lebih tinggi, pin ke commit SHA, misalnya:

```yaml
uses: actions/checkout@<commit-sha> # v7
```

Aktifkan Dependabot untuk memperbarui pin tersebut secara terkontrol.

---

## 8. Build penuh pada setiap push

Workflow tidak memakai filter `paths`, sehingga perubahan README atau dokumen
juga memicu format, analyze, test, dan build Android. Untuk repository tugas ini
masih wajar, tetapi pada project nyata dapat menghemat waktu dengan:

```yaml
on:
  push:
    branches: [main]
    paths-ignore:
      - '13-week-13-ci-cd-automation/docs/**'
      - '13-week-13-ci-cd-automation/screenshots/**'
      - '**.md'
```

Hati-hati: menambahkan `paths-ignore` membuat status check tidak muncul pada
pull request yang hanya mengubah dokumen. Sesuaikan dengan aturan branch
protection.

---

## 9. Artefak dan retensi

- Nama artefak: `android-builds`.
- Ukuran run #2: 85.926.303 byte (81,9 MB) untuk APK + AAB terkompresi.
- Retensi: 7 hari.
- Unduhan memerlukan akun GitHub yang memiliki akses ke repository.

Untuk rilis yang perlu diarsipkan, simpan APK/AAB di object storage atau GitHub
Release. Jangan mengandalkan artefak Actions sebagai satu-satunya arsip.
