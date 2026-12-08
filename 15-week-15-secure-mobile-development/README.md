# Week 15 — Secure Mobile Development

Project ini adalah kelanjutan **Clean Architecture Notes** dari Week 14. Fokus
Week 15 adalah meninjau keamanan aplikasi secara sistematis, melakukan
*hardening* nyata pada kode dan konfigurasi, serta menilai risiko yang tersisa.

Keamanan diperlakukan sebagai properti sistem: temuan harus punya bukti,
perbaikan harus diuji, dan risiko yang tidak diperbaiki harus dicatat beserta
alasan dan kontrol kompensasinya.

## Status

- Versi aplikasi: **`1.0.3+4`** (`versionName 1.0.3`, `versionCode 4`).
- **81 test lulus** (76 test Week 14 + 5 test keamanan baru).
- `flutter analyze --fatal-infos` bersih dan `dart format` **0 changed**.
- Build release **ter-obfuscate** berhasil:
  - APK: **57.364.852 byte** (54,7 MB)
  - AAB: **57.298.365 byte** (54,6 MB)
- Build release dipasang dan dijalankan pada **emulator Pixel 7**
  (Android 16 / API 36), package `com.example.week5_offline_notes`.
- Workflow `Flutter CI (Week 15)` **hijau** pada run
  [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47963947823)
  (commit `cacabae`, 5m 42s).
- Enam temuan nyata diperbaiki; lihat
  [`docs/security-review.md`](docs/security-review.md).
- Risiko sisa dan keputusan menerima risiko ada di
  [`docs/risk-register.md`](docs/risk-register.md).
- Bukti runtime secure storage ada di
  [`docs/secure-storage-evidence.txt`](docs/secure-storage-evidence.txt).

## Ruang lingkup

| Termasuk | Tidak termasuk |
|---|---|
| Kode Dart (`lib/`), test, dan konfigurasi Android | Backend/Google Gemini itu sendiri |
| Penyimpanan API key, catatan lokal, telemetry | Play Console / Firebase Console |
| Build APK/AAB dan manifest hasil merge | Keystore produksi (belum dikonfigurasi) |
| Pengujian pada emulator sendiri | Perangkat fisik dan perangkat yang di-root |

## Ringkasan hardening

| ID | Temuan | Perbaikan | Bukti |
|---|---|---|---|
| SEC-001 | API key ditulis & dibaca dari `SharedPreferences` plaintext | Hanya secure storage (`encryptedSharedPreferences`), migrasi + hapus plaintext lama | 3 test + `docs/secure-storage-evidence.txt` |
| SEC-002 | API key pada query string `?key=` | Dikirim lewat header `x-goog-api-key` | Test query kosong |
| SEC-003 | Potongan key di pesan error | Pesan generik tanpa potongan key; exception mentah disembunyikan | Test redaksi |
| SEC-004 | Manifest tanpa hardening | `allowBackup=false`, `usesCleartextTraffic=false`, `networkSecurityConfig` | Manifest release hasil merge |
| SEC-005 | Release tanpa obfuscation | `--obfuscate --split-debug-info=build/symbols` | Folder simbol + artefak |
| SEC-006 | Log telemetry aktif di release | Log hanya saat `kDebugMode` | Grep + logcat release kosong |

## Threat model ringkas

Enam aset utama: API key Gemini, isi catatan, metadata preferensi, event
telemetry, artefak rilis/simbol, dan backup perangkat. Aktor yang
dipertimbangkan: pencuri perangkat, malware/root, penyerang jaringan, penyerang
rantai pasok, dan orang yang melihat layar.

Ancaman paling berdampak adalah **kebocoran API key** dan **data catatan**.
Karena aplikasi tidak memiliki backend, catatan tidak pernah dikirim ke server;
satu-satunya data keluar adalah pertanyaan AI dan event telemetry yang sudah
disanitasi. Detail lengkap: [`docs/threat-model.md`](docs/threat-model.md).

## Dokumentasi tangkapan layar

| Screenshot | Keterangan |
| :---: | :--- |
| ![Home Week 15](screenshots/01-home-week15.png) | **1. Build rilis Week 15 berjalan**<br>Header `Week 15 • Secure Development` pada APK release `1.0.3+4` di emulator Pixel 7. |
| ![Pengaturan versi](screenshots/02-settings-version.png) | **2. Versi rilis terverifikasi**<br>Halaman pengaturan menampilkan `Versi 1.0.3+4 • Fallback lokal`. |
| ![Dialog API key](screenshots/03-secure-key-dialog.png) | **3. Key disimpan aman**<br>Dialog menjelaskan bahwa kunci disimpan di `FlutterSecureStorage`, bukan preferensi plaintext. |

Tidak ada token asli, kredensial produksi, atau data pribadi pada screenshot.
Key yang dipakai untuk pengujian adalah **dummy** `AIzaDummyWeek15Key000`.

## Cara verifikasi

### 1. Pemeriksaan statis dan test

```bash
cd 15-week-15-secure-mobile-development
flutter pub get
dart format --output=none --set-exit-if-changed lib test integration_test
flutter analyze --fatal-infos
flutter test
```

Hasil yang diharapkan: format 0 changed, analyze bersih, **81 test lulus**.

### 2. Bukti secure storage (build debug)

`run-as` hanya bekerja pada build debug milik aplikasi sendiri. Jangan
menjalankan perintah ini pada aplikasi orang lain.

```bash
adb shell run-as com.example.week5_offline_notes ls shared_prefs
adb shell run-as com.example.week5_offline_notes cat shared_prefs/FlutterSharedPreferences.xml
adb shell run-as com.example.week5_offline_notes grep -r ai_api_key shared_prefs
```

Hasil yang diharapkan: `FlutterSharedPreferences.xml` hanya berisi
`flutter.last_opened_at`; `ai_api_key` tidak ditemukan; nilai rahasia berada di
`FlutterSecureStorage.xml` sebagai keyset terenkripsi. Rekaman lengkap ada di
[`docs/secure-storage-evidence.txt`](docs/secure-storage-evidence.txt).

### 3. Manifest hasil merge (build release)

```bash
grep -E "allowBackup|usesCleartextTraffic|networkSecurityConfig" \
  build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml
```

Hasil yang diharapkan:

```text
android:allowBackup="false"
android:networkSecurityConfig="@xml/network_security_config"
android:usesCleartextTraffic="false"
```

### 4. Log release tidak membocorkan event

```bash
adb logcat -c
adb shell am start -n com.example.week5_offline_notes/.MainActivity
adb logcat -d | grep -E "TELEMETRY|Telemetry:"
```

Build release tidak menghasilkan baris tersebut karena log hanya aktif saat
`kDebugMode`.

### 5. Build release ter-obfuscate

```bash
flutter build apk --release --obfuscate --split-debug-info=build/symbols
flutter build appbundle --release --obfuscate --split-debug-info=build/symbols
```

Folder `build/symbols/` harus berisi `app.android-arm.symbols`,
`app.android-arm64.symbols`, dan `app.android-x64.symbols`. Simpan folder ini
untuk membaca stack trace produksi; jangan di-commit.

## Hasil lokal

Dijalankan pada Windows 11 dengan Flutter 3.47.1 / Dart 3.13.1:

```text
$ dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 61 files (0 changed)

$ flutter analyze --fatal-infos
Analyzing 15-week-15-secure-mobile-development...
No issues found!

$ flutter test
00:24 +81: All tests passed!
```

| Artefak | Lokasi | Ukuran |
|---|---|---:|
| APK release (obfuscated) | `build/app/outputs/flutter-apk/app-release.apk` | 57.364.852 byte |
| AAB release (obfuscated) | `build/app/outputs/bundle/release/app-release.aab` | 57.298.365 byte |
| Simbol ARM | `build/symbols/app.android-arm.symbols` | 2.565.344 byte |
| Simbol ARM64 | `build/symbols/app.android-arm64.symbols` | 2.995.912 byte |
| Simbol x64 | `build/symbols/app.android-x64.symbols` | 2.996.184 byte |

## Hasil CI

Workflow `Flutter CI (Week 15)` ada di
[`../.github/workflows/flutter-ci-week15.yml`](../.github/workflows/flutter-ci-week15.yml).
Workflow menjalankan format, analyze, test dengan coverage, build APK/AAB dengan
obfuscation, lalu mengunggah artefak `android-builds-week15`.

| Item | Nilai |
|---|---|
| Run | [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47963947823) |
| Commit | `cacabaefa3fde1ac5a091141aef24ceb9c7cfeba` |
| Status | **success** |
| Durasi | 5m 42s |
| Test di CI | 81 test |
| Artefak | `android-builds-week15` (APK + AAB + symbols), retensi 7 hari |

Seluruh step berhasil: checkout, setup Flutter 3.47.1, `pub get`, audit
dependensi (non-blocking), format, analyze, test, build APK/AAB ter-obfuscate,
dan upload artefak.

## Penggunaan AI dan verifikasi

AI dipakai sebagai *reviewer awal* dan pasangan refactoring. Prompt memakai
konteks yang sudah disamarkan (tanpa key asli, tanpa data pribadi, tanpa URL
privat). Setiap saran AI diperiksa terhadap kode versi saat ini, diuji, dan
dijalankan pada perangkat.

Saran yang **ditolak** setelah verifikasi:

- hardcoded API key — tidak ditemukan di repository;
- `--dart-define` untuk API key — tetap terkompilasi ke binary, bukan tempat
  rahasia;
- certificate pinning ke Gemini — domain pihak ketiga, risiko rotasi;
- menambah SQLCipher — ditunda, dicatat sebagai risiko.

Detail prompt, temuan yang diterima/ditolak, dan cara verifikasinya ada di
[`docs/security-review.md`](docs/security-review.md) bagian 7.

## Risiko yang diterima

Keputusan lengkap ada di [`docs/risk-register.md`](docs/risk-register.md).
Dua yang paling penting:

1. **Debug signing key** — artefak hanya untuk uji internal; keystore produksi
   wajib dikonfigurasi sebelum distribusi nyata.
2. **Tanpa certificate pinning ke Gemini** — TLS + penolakan cleartext dianggap
   cukup; pinning ke domain pihak ketiga berisiko memutus akses saat sertifikat
   berubah.

## Cara menjalankan

```bash
cd 15-week-15-secure-mobile-development
flutter pub get
flutter run
```

Untuk mencoba alur AI: buka **AI Note Assistant** → ikon kunci → masukkan API
key **dummy/uji** (jangan key produksi) → kirim pertanyaan. Key disimpan di
secure storage dan tidak muncul lagi sebagai plaintext di preferensi.

## Struktur folder

```text
15-week-15-secure-mobile-development/
|-- android/
|   |-- app/src/main/AndroidManifest.xml          # allowBackup/cleartext/network config
|   `-- app/src/main/res/xml/network_security_config.xml
|-- docs/
|   |-- threat-model.md                           # aset, ancaman, kontrol, risiko awal
|   |-- security-review.md                        # SEC-001..006 + bukti + verifikasi
|   |-- risk-register.md                          # risiko sisa + keputusan menerima
|   `-- secure-storage-evidence.txt               # bukti runtime shared_prefs
|-- lib/
|   |-- core/security/key_store.dart              # abstraksi + SecureKeyStore
|   `-- core/monitoring/telemetry.dart            # log digate kDebugMode
|-- screenshots/
|   |-- 01-home-week15.png
|   |-- 02-settings-version.png
|   `-- 03-secure-key-dialog.png
|-- test/security_test.dart                       # 5 test keamanan
|-- pubspec.yaml                                  # versi 1.0.3+4
`-- README.md
```

## Keterbatasan

- Build release masih memakai **debug signing key**; belum siap untuk Play
  Store sampai keystore produksi dikonfigurasi.
- Tidak ada `google-services.json`/`firebase_options.dart`, sehingga
  Crashlytics/Analytics berjalan dalam **fallback lokal**. Dashboard Firebase
  tidak dapat diverifikasi dan tidak dibuat secara palsu.
- `run-as` hanya bekerja pada build debug; bukti secure storage diambil pada
  build debug, sedangkan build release diverifikasi lewat versi, instalasi, dan
  logcat.
- Tidak ada perangkat fisik; pengujian memakai emulator Pixel 7. Emulator tidak
  di-root, sehingga skenario root disimulasikan dengan pembacaan sandbox
  aplikasi sendiri.
- Peringatan Built-in Kotlin dari `package_info_plus` muncul saat build, tetapi
  APK/AAB tetap berhasil dibangun.

## Refleksi

1. **Risiko apa yang paling berdampak?** API key plaintext di
   `SharedPreferences` dan pengiriman key pada URL. Keduanya mudah dieksploitasi
   pada perangkat yang di-root atau jaringan yang disadap, dan dampaknya langsung
   ke kredensial pengguna.
2. **Kontrol mana yang gagal/terlambat?** Penyimpanan key sempat ditulis ke dua
   tempat (secure storage *dan* plaintext) demi kompatibilitas. Prioritas
   perbaikan diberikan pada temuan dengan skor tertinggi dan bukti paling jelas,
   lalu diikuti hardening build dan log.
3. **Bagian AI yang ditolak?** Pinning ke domain pihak ketiga, `--dart-define`
   untuk rahasia, dan penambahan dependensi enkripsi database. Alasannya adalah
   risiko operasional/rantai pasok yang lebih besar dari manfaat langsungnya.
4. **Risiko sisa yang diterima?** Debug signing key, tanpa pinning, dan SQLite
   tanpa enkripsi tingkat aplikasi — semuanya dicatat dengan syarat dan rencana
   tindak lanjut di risk register.

## Tindakan manual yang diperlukan

1. **Sebelum distribusi nyata:** buat keystore produksi, simpan
   `android/key.properties` di luar Git, dan konfigurasikan
   `signingConfigs.release`.
2. **Verifikasi Firebase (opsional):** jika project Firebase tersedia, tambahkan
   `google-services.json`, jalankan ulang, dan periksa dashboard Analytics/
   Crashlytics. Tanpa akses tersebut, aplikasi tetap berjalan dengan fallback
   lokal.
3. **Rotasi key:** jika pernah memakai API key asli saat pengujian, cabut dan
   buat key baru di Google AI Studio.
