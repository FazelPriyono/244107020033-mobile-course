# Security Review — Clean Architecture Notes (Week 15)

- **Aplikasi:** Clean Architecture Notes (Flutter, Android)
- **Versi yang ditinjau:** `1.0.3+4` (`versionName 1.0.3`, `versionCode 4`)
- **Tanggal:** 8 Desember 2026
- **Basis pembanding:** Week 14 (`1.0.2+3`, commit `5f23566`)
- **Lingkup:** kode Dart, penyimpanan lokal, komunikasi API, manifest/konfigurasi
  Android, build release, dan telemetry.

## 1. Ringkasan eksekutif

Review menemukan **enam temuan nyata** pada kode Week 14. Semuanya diperbaiki
pada Week 15 dan diverifikasi dengan test otomatis serta bukti runtime:

| ID | Temuan | OWASP Mobile 2024 | Severity awal | Status |
|---|---|---|---|---|
| SEC-001 | API key ditulis & dibaca dari `SharedPreferences` plaintext | M9, M1 | **Kritis** | **Diperbaiki** |
| SEC-002 | API key dikirim pada query string `?key=` | M1, M5 | **Tinggi** | **Diperbaiki** |
| SEC-003 | Potongan API key muncul pada pesan error | M1, M6 | Sedang | **Diperbaiki** |
| SEC-004 | Manifest tanpa `allowBackup=false`, cleartext, network config | M8, M5 | **Tinggi** | **Diperbaiki** |
| SEC-005 | Build release tanpa obfuscation/split debug info | M7 | Sedang | **Diperbaiki** |
| SEC-006 | `debugPrint` telemetry aktif di build release | M6 | Sedang | **Diperbaiki** |

Hasil verifikasi akhir:

```text
$ dart format --output=none --set-exit-if-changed lib test integration_test
Formatted 61 files (0 changed)

$ flutter analyze --fatal-infos
No issues found!

$ flutter test
00:24 +81: All tests passed!
```

Build rilis ter-obfuscate berhasil dan dipasang di emulator:

```text
versionName=1.0.3  versionCode=4
APK : 57.364.852 byte (54,7 MB)
AAB : 57.298.365 byte (54,6 MB)
```

## 2. Metode review

1. **Inventaris** — daftar aset, endpoint, data lokal, permission, dan dependensi
   (lihat [`threat-model.md`](threat-model.md)).
2. **Review statis** — membaca `lib/`, `android/app/src/main/AndroidManifest.xml`,
   `network_security_config.xml`, `pubspec.yaml`, dan `build.gradle.kts`.
   Pencarian indikasi rahasia dilakukan dengan `grep` pada `lib/` lalu setiap
   hasil diverifikasi manual (nama variabel/dokumentasi bukan temuan).
3. **Uji dinamis** — memasang build debug, menyimpan **key dummy**
   `AIzaDummyWeek15Key000`, lalu membaca sandbox dengan `run-as`; memasang build
   release dan memeriksa logcat serta versi aplikasi.
4. **Uji otomatis** — menambahkan `test/security_test.dart` (5 test) dan
   menjalankan seluruh regresi 81 test.
5. **Uji ulang** — build release dijalankan setelah hardening untuk memastikan
   alur utama tidak rusak.
6. **Pembaruan risk register** — risiko sisa dicatat di
   [`risk-register.md`](risk-register.md).

## 3. Pemetaan OWASP Mobile Top 10 (2024)

| Kode | Relevansi pada aplikasi ini | Status |
|---|---|---|
| M1 Improper Credential Usage | API key pengguna disimpan/dikirim/ditampilkan dengan aman | Diperbaiki (SEC-001/002/003) |
| M2 Inadequate Supply Chain Security | Dependensi dikunci; ada paket transitif usang/berhenti | Diterima & dipantau |
| M3 Insecure Authentication/Authorization | Tidak ada akun/backend sendiri; otorisasi tidak berlaku | N/A |
| M4 Insufficient Input/Output Validation | Validator lokal untuk judul; data catatan lokal | Sebagian, sesuai konteks |
| M5 Insecure Communication | TLS wajib, cleartext ditolak, tanpa pengecualian CA | Diperbaiki (SEC-004) |
| M6 Inadequate Privacy Controls | Log release dimatikan, parameter telemetry disanitasi | Diperbaiki (SEC-003/006) |
| M7 Insufficient Binary Protections | Release di-obfuscate + simbol dipisah | Diperbaiki (SEC-005) |
| M8 Security Misconfiguration | Backup mati, cleartext mati, komponen `exported` ditinjau | Diperbaiki (SEC-004) |
| M9 Insecure Data Storage | Key hanya di secure storage; plaintext lama dimigrasi/dihapus | Diperbaiki (SEC-001) |
| M10 Insufficient Cryptography | Tidak ada kriptografi buatan sendiri; memakai Keystore OS | Sesuai |

## 4. Temuan dan perbaikan

### SEC-001 — API key disimpan plaintext di `SharedPreferences`

- **Kategori:** M9 Insecure Data Storage, M1 Improper Credential Usage
- **Severity:** Kritis (L=3, I=3)
- **Lokasi awal:** `14-week-14-deployment-monitoring/lib/features/ai_chat/data/datasources/ai_remote_datasource.dart`

**Bukti sebelum** (Week 14, baris 47–68):

```dart
try {
  final prefs = await SharedPreferences.getInstance();
  final prefVal = prefs.getString(_apiKeyStorageKey);
  if (prefVal != null && prefVal.trim().isNotEmpty) {
    return _cachedApiKey = prefVal.trim();
  }
} catch (_) {}

Future<void> saveApiKey(String key) async {
  final cleanKey = key.trim();
  _cachedApiKey = cleanKey.isEmpty ? null : cleanKey;
  try {
    await _storage.write(key: _apiKeyStorageKey, value: cleanKey);
  } catch (_) {}
  try {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString(_apiKeyStorageKey, cleanKey); // plaintext
  } catch (_) {}
}
```

`FlutterSecureStorage()` juga dibuat tanpa
`AndroidOptions(encryptedSharedPreferences: true)`.

**Dampak:** pada perangkat yang di-root atau lewat backup, key terbaca sebagai
teks biasa dan dapat dipakai pihak lain.

**Perbaikan:**

- Menambahkan abstraksi `lib/core/security/key_store.dart` dengan
  `SecureKeyStore` yang memakai `encryptedSharedPreferences: true`.
- `AiRemoteDatasource` hanya membaca/menulis ke `KeyStore`.
- Nilai plaintext lama dimigrasikan satu kali ke secure storage lalu dihapus.
- Tidak ada fallback ke plaintext bila secure storage gagal.

```dart
class SecureKeyStore implements KeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
    : _storage = storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );
  // read/write/delete
}
```

```dart
Future<void> saveApiKey(String key) async {
  final cleanKey = key.trim();
  _cachedApiKey = cleanKey.isEmpty ? null : cleanKey;
  try {
    if (cleanKey.isEmpty) {
      await _keyStore.delete(_apiKeyStorageKey);
    } else {
      await _keyStore.write(_apiKeyStorageKey, cleanKey);
    }
  } catch (_) {
    // Jangan pernah menulis ke plaintext.
  }
  await _deleteLegacyPlaintext();
}
```

**Verifikasi otomatis** (`test/security_test.dart`):

- `saveApiKey hanya menulis ke secure store, bukan SharedPreferences`
- `getApiKey memigrasikan plaintext lama lalu menghapusnya`
- `saveApiKey dengan nilai kosong menghapus key dari secure store`

**Bukti runtime** (`docs/secure-storage-evidence.txt`): setelah menyimpan key
dummy pada build debug, `FlutterSharedPreferences.xml` hanya berisi
`flutter.last_opened_at`; `grep -r ai_api_key shared_prefs` tidak menemukan apa
pun; nilai rahasia berada di `FlutterSecureStorage.xml` sebagai keyset
terenkripsi AndroidX/Tink.

**Status:** **Diperbaiki.**

### SEC-002 — API key dikirim pada query string

- **Kategori:** M1 Improper Credential Usage, M5 Insecure Communication
- **Severity:** Tinggi (L=3, I=2)
- **Lokasi awal:** datasource AI, baris 95–96

**Bukti sebelum:**

```dart
final endpoint =
    'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent?key=$apiKey';
```

**Dampak:** URL dan query string mudah tercatat pada proxy, log jaringan,
`dumpsys`, atau tool debugging; key dapat bocor meski TLS aktif.

**Perbaikan:**

```dart
final endpoint =
    'https://generativelanguage.googleapis.com/v1beta/models/$model:generateContent';
final response = await _client.post(
  Uri.parse(endpoint),
  headers: {
    'Content-Type': 'application/json',
    'x-goog-api-key': apiKey,
  },
  // ...
);
```

**Verifikasi otomatis:**

- `key dikirim lewat header, bukan query string URL` — memastikan
  `request.headers['x-goog-api-key'] == 'AIzaDummyKey'` dan
  `request.url.query.isEmpty` serta tidak mengandung `key=`.

**Status:** **Diperbaiki.**

### SEC-003 — Potongan API key tampil pada pesan error

- **Kategori:** M1, M6 Inadequate Privacy Controls
- **Severity:** Sedang (L=2, I=2)
- **Lokasi awal:** datasource AI, baris 84–88

**Bukti sebelum:**

```dart
final prefix = apiKey.length >= 6 ? apiKey.substring(0, 6) : apiKey;
return _generateOfflineFallback(
  question,
  reason: 'Format kunci "$prefix..." tidak dikenali. ...',
);
```

**Dampak:** enam karakter pertama key tampil di layar dan dapat tertangkap
screenshot; sebagian key juga ikut tercetak bila pesan error dilaporkan.

**Perbaikan:** pesan tidak lagi memuat bagian key, dan exception mentah tidak
ditampilkan (hanya tipe/status yang aman).

```dart
if (!apiKey.startsWith('AIza') && !apiKey.startsWith('AQ.')) {
  return _generateOfflineFallback(
    question,
    reason: 'Format kunci tidak dikenali. Pastikan menyalin Google API key '
        'dari aistudio.google.com/app/apikey (diawali "AQ." atau "AIza").',
  );
}
```

**Verifikasi otomatis:**

- `pesan format key salah tidak membocorkan potongan key` — memastikan output
  tidak mengandung `rahasia` dan tetap memuat pesan format yang jelas.

**Status:** **Diperbaiki.**

### SEC-004 — Manifest belum di-hardening

- **Kategori:** M8 Security Misconfiguration, M5
- **Severity:** Tinggi (L=2, I=3)
- **Lokasi awal:** `android/app/src/main/AndroidManifest.xml`

**Bukti sebelum:**

```xml
<application
    android:label="Catatan Mobile"
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher">
```

Tidak ada `allowBackup=false`, tidak ada penolakan cleartext, dan tidak ada
network security config. Backup dapat menyalin data aplikasi; cleartext
memungkinkan downgrade ke HTTP.

**Perbaikan:**

```xml
<application
    android:label="Catatan Mobile"
    android:name="${applicationName}"
    android:icon="@mipmap/ic_launcher"
    android:allowBackup="false"
    android:usesCleartextTraffic="false"
    android:networkSecurityConfig="@xml/network_security_config">
```

```xml
<network-security-config>
    <base-config cleartextTrafficPermitted="false">
        <trust-anchors>
            <certificates src="system" />
        </trust-anchors>
    </base-config>
</network-security-config>
```

**Verifikasi:** manifest hasil merge pada build release
(`build/app/intermediates/merged_manifests/release/processReleaseManifest/AndroidManifest.xml`)
memuat:

```text
android:allowBackup="false"
android:networkSecurityConfig="@xml/network_security_config"
android:usesCleartextTraffic="false"
```

Komponen `exported` ditinjau: hanya `MainActivity` (wajib untuk launcher) dan
`androidx.profileinstaller.ProfileInstallReceiver` (dilindungi
`android.permission.DUMP`, permission sistem) yang `exported=true`; receiver
aplikasi lain `exported=false`. Permission aplikasi hanya `INTERNET`.

**Status:** **Diperbaiki.**

### SEC-005 — Build release tanpa obfuscation

- **Kategori:** M7 Insufficient Binary Protections
- **Severity:** Sedang (L=2, I=2)
- **Lokasi awal:** tidak ada flag obfuscation pada build Week 14 (`flutter build apk --release`).

**Bukti sebelum:** perintah build dan CI Week 14 memakai
`flutter build apk --release` / `flutter build appbundle --release` tanpa
`--obfuscate` dan tanpa `--split-debug-info`.

**Perbaikan:**

```bash
flutter build apk --release \
  --obfuscate \
  --split-debug-info=build/symbols
flutter build appbundle --release \
  --obfuscate \
  --split-debug-info=build/symbols
```

**Verifikasi:**

- Build berhasil dan artefak terpasang (`versionName=1.0.3`, `versionCode=4`).
- Folder `build/symbols/` berisi `app.android-arm.symbols` (2.565.344 byte),
  `app.android-arm64.symbols` (2.995.912 byte), dan `app.android-x64.symbols`
  (2.996.184 byte), sehingga stack trace produksi tetap dapat dibaca.
- Simbol **tidak** di-commit (folder `build/` diabaikan); untuk rilis nyata,
  simbol harus diarsipkan di tempat aman.

**Status:** **Diperbaiki.**

### SEC-006 — Log telemetry aktif di build release

- **Kategori:** M6 Inadequate Privacy Controls
- **Severity:** Sedang (L=2, I=2)
- **Lokasi awal:** `lib/core/monitoring/telemetry.dart` (6 pemanggilan
  `debugPrint` langsung)

**Bukti sebelum:**

```dart
debugPrint('TELEMETRY event=$name params=$safeParameters');
```

**Dampak:** event dan parameter tercetak ke logcat pada build release; bila
parameter keliru memuat data sensitif, data itu ikut terekspos ke log perangkat.

**Perbaikan:** semua log melalui `_log()` yang hanya aktif saat `kDebugMode`;
log AI fallback juga digate.

```dart
void _log(String message) {
  if (kDebugMode) {
    debugPrint(message);
  }
}
```

**Verifikasi:**

- Pencarian `debugPrint` di `lib/` hanya menemukan 2 lokasi, keduanya di dalam
  `if (kDebugMode)` (`telemetry.dart` dan fallback AI).
- Runtime: build **release** dijalankan, `adb logcat -c`, aplikasi dibuka dan
  halaman pengaturan dibuka; pencarian `TELEMETRY|Telemetry:` pada logcat
  menghasilkan **tidak ada baris**.
- Parameter telemetry tetap disanitasi (`screen_name`, `feature`, `action`,
  `result`; nilai dipotong 64 karakter; kunci sensitif dibuang).

**Status:** **Diperbaiki.**

## 5. Test keamanan

`test/security_test.dart` berisi 5 test yang menguji perilaku, bukan sekadar
memanggil fungsi:

| Test | Yang dibuktikan |
|---|---|
| `saveApiKey hanya menulis ke secure store, bukan SharedPreferences` | Tidak ada penulisan plaintext (SEC-001) |
| `getApiKey memigrasikan plaintext lama lalu menghapusnya` | Migrasi aman + pembersihan (SEC-001) |
| `saveApiKey dengan nilai kosong menghapus key dari secure store` | Penghapusan key bersih (SEC-001) |
| `key dikirim lewat header, bukan query string URL` | Header `x-goog-api-key`, query kosong (SEC-002) |
| `pesan format key salah tidak membocorkan potongan key` | Redaksi pesan error (SEC-003) |

Regresi: **81 test lulus** (76 test Week 14 + 5 test keamanan),
`flutter analyze --fatal-infos` bersih, `dart format` 0 changed.

## 6. Bukti runtime pada perangkat

- Emulator **Pixel 7**, Android 16 / API 36, package
  `com.example.week5_offline_notes`.
- Build **debug** dipasang untuk `run-as` (hanya debug yang dapat dibaca).
  Key **dummy** `AIzaDummyWeek15Key000` dimasukkan lewat dialog aplikasi.
- Hasil: `FlutterSharedPreferences.xml` hanya memuat `flutter.last_opened_at`;
  `ai_api_key` tidak ditemukan; secure storage berisi keyset terenkripsi.
  Detail: [`secure-storage-evidence.txt`](secure-storage-evidence.txt).
- Build **release** final (`1.0.3+4`, ter-obfuscate) dipasang dan dijalankan;
  screenshot ada di [`../screenshots/`](../screenshots/).
- Logcat release tidak memuat event telemetry.
- CI `Flutter CI (Week 15)` run
  [#1](https://github.com/FazelPriyono/244107020033-mobile-course/actions/runs/47963947823)
  (commit `cacabae`) **success** dalam 5m 42s; artefak
  `android-builds-week15` berisi APK, AAB, dan simbol.

## 7. Penggunaan AI (transparansi)

AI dipakai sebagai *reviewer awal* dan pasangan refactoring, bukan sumber
kebenaran. Prompt yang dipakai (konteks disamarkan, tanpa key asli, tanpa data
pribadi):

```text
Peran: reviewer keamanan aplikasi mobile.
Konteks: aplikasi Flutter, tanpa backend sendiri, memakai Google Gemini API
dengan key yang diinput pengguna, penyimpanan catatan lokal SQLite, telemetry
Firebase dengan fallback lokal.
Tugas: petakan potongan kode berikut ke OWASP Mobile Top 10 (2024).
Untuk setiap temuan berikan kategori, alasan, dampak, bukti yang perlu diperiksa,
dan langkah verifikasi. Tandai ketidakpastian. Jangan mengarang API/perilaku paket.

Kode (disamarkan):
[DATASOURCE_AI_DENGAN_KEY_DISAMARKAN]
[MANIFEST_ANDROID]
[TELEMETRY_SERVICE]
```

**Temuan AI yang diterima setelah verifikasi manual:**

- API key plaintext di `SharedPreferences` → benar, terlihat di kode dan
  dibuktikan dengan `run-as`.
- Key pada query string → benar, terlihat di string endpoint.
- Key di pesan error → benar, `substring(0, 6)` ada di kode.
- Manifest tanpa hardening → benar, dibandingkan dengan manifest hasil merge.

**Saran AI yang ditolak beserta alasannya:**

- **Hardcoded API key** di kode: tidak ditemukan pada repository; tidak
  ditambahkan sebagai temuan.
- **`--dart-define` untuk API key**: ditolak karena nilai tetap terkompilasi ke
  binary; modul sendiri menyatakan ini bukan tempat rahasia. Key tetap
  diinput pengguna dan disimpan di secure storage.
- **Certificate pinning ke Gemini**: ditolak karena domain pihak ketiga; rotasi
  sertifikat di luar kendali dan berisiko memutus akses. Kompensasi: TLS wajib
  dan cleartext ditolak, dicatat sebagai risiko diterima.
- **Menambahkan dependency baru** (mis. SQLCipher) untuk enkripsi database:
  ditunda karena menambah permukaan rantai pasok dan belum ada kebutuhan data
  sensitif tingkat tinggi; dicatat di risk register.

Setiap perubahan AI dibaca ulang, diformat, dianalisis, diuji, dan dijalankan
pada perangkat sebelum diterima. Tidak ada bukti test yang dibuat-buat.

## 8. Keterbatasan dan catatan

- `run-as` hanya bekerja pada build **debug**; karena itu bukti secure storage
  diambil pada build debug. Build release diverifikasi terpisah lewat versi,
  instalasi, dan logcat.
- Emulator tidak di-root; skenario root disimulasikan dengan pembacaan sandbox
  aplikasi sendiri.
- Tidak ada akses Firebase/Play Console; dashboard tidak diverifikasi dan tidak
  difabrikasi.
- Build release masih memakai **debug signing key** untuk artefak internal;
  ini risiko distribusi yang diterima dengan syarat (lihat risk register).
- Peringatan build `package_info_plus` terkait Built-in Kotlin muncul, tetapi
  build APK/AAB tetap sukses; dicatat sebagai risiko rantai pasok rendah.
