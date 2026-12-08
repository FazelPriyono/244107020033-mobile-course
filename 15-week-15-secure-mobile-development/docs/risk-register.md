# Risk Register — Clean Architecture Notes (Week 15)

Register ini mencatat risiko yang **masih tersisa** setelah hardening Week 15,
termasuk keputusan menerima risiko secara sadar. Setiap keputusan harus memiliki
alasan, kontrol kompensasi, dan pemilik.

- **Versi aplikasi:** `1.0.3+4`
- **Tanggal:** 8 Desember 2026
- **Skala:** L (kemungkinan) dan I (dampak) 1–3; skor = L × I.
  - 6–9: Tinggi/Kritis
  - 3–5: Sedang
  - 1–2: Rendah
- **Status:** `Dimitigasi` (kontrol sudah ada), `Diterima` (keputusan sadar),
  `Dipantau` (perlu evaluasi berkala).

## 1. Register risiko sisa

| ID | Risiko | L | I | Skor | Perlakuan | Kontrol / alasan | Status |
|---|---|---|---|---|---|---|---|
| RISK-01 | Artefak rilis ditandatangani **debug key** | 3 | 3 | **9** | Diterima dengan syarat | Hanya untuk uji internal; **wajib** keystore produksi sebelum Play Store. Kunci tidak di-commit. | **Diterima** |
| RISK-02 | Tidak ada **certificate pinning** ke Gemini | 1 | 3 | 3 | Diterima | Domain pihak ketiga; rotasi sertifikat di luar kendali. TLS wajib, cleartext ditolak, CA sistem. | **Diterima** |
| RISK-03 | API key tetap berada di perangkat (diinput pengguna) | 2 | 3 | 6 | Dimitigasi | Hanya di Keystore (terenkripsi); tidak di backup; key dapat dicabut pengguna. Sisa risiko bila perangkat di-root. | **Dimitigasi** |
| RISK-04 | Tidak ada backend perantara; key dapat diekstrak saat dipakai di memori | 2 | 2 | 4 | Diterima | Aplikasi personal; key milik pengguna sendiri. Untuk produksi, gunakan proxy server + token berumur pendek. | **Diterima** |
| RISK-05 | Catatan di SQLite tidak dienkripsi tingkat aplikasi | 2 | 2 | 4 | Diterima | Bergantung enkripsi perangkat Android; `allowBackup=false`; tidak ada sinkronisasi cloud. | **Diterima** |
| RISK-06 | Data layar dapat difoto/di-recents (tidak ada `FLAG_SECURE`) | 2 | 2 | 4 | Diterima | Tidak ada data kredensial yang ditampilkan terus-menerus; dialog key memakai input tersembunyi. | **Diterima** |
| RISK-07 | Dependensi usang/berhenti dipelihara (`js`, `flutter_secure_storage_macos`) | 2 | 2 | 4 | Dipantau | Hanya transitif; target Android tidak memakai macOS; versi dikunci `pubspec.lock`; `flutter pub outdated` ditinjau. | **Dipantau** |
| RISK-08 | Peringatan Built-in Kotlin pada `package_info_plus` | 2 | 1 | 2 | Dipantau | Build APK/AAB sukses; tidak ada kegagalan runtime; pantau rilis paket berikutnya. | **Dipantau** |
| RISK-09 | Firebase tidak tersedia; telemetry memakai fallback lokal | 2 | 1 | 2 | Diterima | Tidak ada data keluar perangkat; log hanya debug (`kDebugMode`); event disanitasi. | **Diterima** |
| RISK-10 | Tidak ada scan secret otomatis di CI | 2 | 2 | 4 | Dimitigasi sebagian | `.gitignore` mencegah file lokal/keystore; review manual; disarankan menambah secret scanning di pipeline. | **Dipantau** |
| RISK-11 | Tidak ada otorisasi sisi server (karena tidak ada backend) | 1 | 2 | 2 | Diterima | Catatan hanya lokal; tidak ada multi-user/IDOR. Bila backend ditambahkan, wajib otorisasi server. | **Diterima** |
| RISK-12 | Emulator/root tidak diuji secara nyata | 2 | 1 | 2 | Diterima | Keterbatasan alat; diuji dengan pembacaan sandbox build debug dan analisis statis. | **Diterima** |

## 2. Keputusan menerima risiko (eksplisit)

### RISK-01 — Debug signing key

**Keputusan:** artefak Week 15 tetap memakai debug signing key karena hanya
untuk demonstrasi internal dan tidak diunggah ke Play Store.

**Justifikasi:** membuat/menyimpan keystore produksi di repository akan
menambah risiko kebocoran material penandatanganan. CI juga tidak memiliki
secret keystore. Ini adalah risiko **distribusi**, bukan risiko runtime.

**Syarat sebelum distribusi nyata:**

1. Buat keystore produksi di mesin aman (bukan repository).
2. Simpan path/password di `android/key.properties` yang di-`.gitignore`.
3. Konfigurasikan `signingConfigs.release` dan verifikasi dengan
   `apksigner verify --print-certs`.
4. Simpan cadangan keystore di tempat aman; kehilangan keystore berarti tidak
   dapat memperbarui aplikasi di Play Store.

### RISK-02 — Tanpa certificate pinning

**Keputusan:** tidak mem-pin `generativelanguage.googleapis.com`.

**Justifikasi:** modul menyatakan jangan mem-pin domain pihak ketiga yang tidak
dikendalikan. Sertifikat/CA Google dapat berubah; pinning tanpa backup pin dan
prosedur rotasi berisiko memutus seluruh pengguna. Kontrol yang dipakai:
HTTPS wajib, `usesCleartextTraffic=false`, `networkSecurityConfig` hanya
mempercayai CA sistem, dan key dapat dicabut pengguna.

**Kapan ditinjau ulang:** bila ada backend sendiri dengan domain dan rencana
rotasi sertifikat yang jelas, pinning dapat dipertimbangkan.

### RISK-04 — Tanpa backend perantara

**Keputusan:** key Gemini tetap di perangkat dan dipakai langsung dari klien.

**Justifikasi:** aplikasi ini adalah catatan personal tanpa akun pengguna dan
tanpa backend. Menambahkan proxy berarti menambah server, biaya, dan tanggung
jawab menyimpan kredensial. Untuk produksi komersial, pola yang disarankan
adalah backend perantara + token berumur pendek + rate limiting.

### RISK-05 — SQLite tidak dienkripsi tingkat aplikasi

**Keputusan:** catatan disimpan di SQLite biasa.

**Justifikasi:** data tidak pernah dikirim ke server, backup dinonaktifkan, dan
perangkat Android modern memakai enkripsi penyimpanan. Enkripsi tingkat
aplikasi (mis. SQLCipher) menambah dependensi dan kompleksitas kunci yang belum
sepadan untuk lingkup tugas ini. Bila catatan memuat data kesehatan/keuangan,
enkripsi database menjadi wajib.

### RISK-09 — Telemetry fallback lokal

**Keputusan:** bila Firebase tidak tersedia, event disimpan di memori dan hanya
dicetak pada debug.

**Justifikasi:** tidak ada data yang meninggalkan perangkat; build release tidak
mencetak log. Dashboard Firebase tidak dapat diverifikasi karena tidak ada
akses project, dan hal ini didokumentasikan, bukan difabrikasi.

## 3. Risiko yang tidak berlaku (N/A)

| Kategori | Alasan |
|---|---|
| M3 Insecure Authentication/Authorization | Tidak ada login, akun, atau backend sendiri. Bila ditambahkan, wajib review ulang. |
| M10 Insufficient Cryptography | Tidak ada kriptografi buatan sendiri; enkripsi diserahkan ke Android Keystore/Tink. |
| IDOR / akses objek pengguna lain | Tidak ada multi-user dan tidak ada API data catatan. |

## 4. Rencana tindak lanjut

| Prioritas | Tindakan | Target |
|---|---|---|
| Tinggi | Konfigurasi keystore produksi + `key.properties` sebelum distribusi | Sebelum Play Store |
| Sedang | Tambahkan secret scanning (mis. gitleaks) ke CI | Sprint berikutnya |
| Sedang | Evaluasi enkripsi database bila data makin sensitif | Bila ada kebutuhan |
| Rendah | Perbarui dependensi yang tertinggal; pantau `package_info_plus` | Bulanan |
| Rendah | Pertimbangkan `FLAG_SECURE` untuk layar yang menampilkan key | Bila UI berubah |

## 5. Kadensi review

- Register ditinjau setiap ada perubahan dependensi, fitur baru yang
  mengumpulkan data, atau perubahan mekanisme autentikasi.
- Setiap risiko yang diterima harus ditinjau ulang minimal **satu kali per
  semester** atau saat konteks distribusi berubah.
- Keputusan baru harus mencantumkan tanggal, alasan, dan pemilik.
