# Threat Model — Clean Architecture Notes (Week 15)

Dokumen ini memetakan aset, aktor, jalur serangan, dan kontrol pada aplikasi
**Clean Architecture Notes** versi `1.0.3+4`. Model ini sengaja dibuat ringkas
agar dapat ditinjau ulang, bukan menjadi daftar centang yang memberi rasa aman
palsu.

- **Tanggal review:** 8 Desember 2026
- **Ruang lingkup:** aplikasi Flutter Android (`com.example.week5_offline_notes`),
  konfigurasi build, penyimpanan lokal, komunikasi ke Google Gemini, dan
  telemetry.
- **Di luar ruang lingkup:** backend/Google Gemini sendiri, Play Console,
  perangkat yang sudah di-*root* secara sengaja oleh penyerang dengan akses
  fisik penuh, dan distribusi produksi (keystore produksi belum dikonfigurasi).
- **Metode:** membaca kode dan konfigurasi, `flutter analyze`, `flutter test`,
  pemeriksaan manifest hasil merge, serta pengujian runtime pada emulator
  (build debug dan release).

## 1. Aset yang dilindungi

| ID | Aset | Klasifikasi | Lokasi | Mengapa penting |
|---|---|---|---|---|
| A1 | Google Gemini API key (diinput pengguna) | Terbatas | Secure storage (Android Keystore) | Kebocoran memberi akses ke kuota/biaya API atas nama pemilik key. |
| A2 | Isi dan judul catatan | Konfidensial | SQLite lokal | Berisi pemikiran/rencana pribadi pengguna. |
| A3 | Metadata preferensi (tema, waktu buka terakhir) | Internal | `SharedPreferences` | Tidak sensitif, tetapi menunjukkan pola penggunaan. |
| A4 | Event dan log telemetry | Internal | Memori, logcat (debug), Firebase (jika tersedia) | Dapat membocorkan data pribadi bila parameter tidak disanitasi. |
| A5 | Artefak rilis (APK/AAB), simbol debug, dan material penandatanganan | Terbatas | Build host, CI, perangkat uji | Artefak yang dapat dibongkar/dimodifikasi melemahkan kepercayaan rilis. |
| A6 | Backup perangkat | Konfidensial | Android backup | Dapat menyalin data aplikasi keluar dari perangkat. |

## 2. Aktor dan batas kepercayaan

| Aktor | Kemampuan | Motivasi |
|---|---|---|
| Pencuri perangkat / pengguna fisik tak berhak | Membuka aplikasi, membaca notifikasi, mencoba akses data | Membaca catatan, mengambil key |
| Malware atau penyerang dengan akses root | Membaca sandbox aplikasi, memori, dan file preferensi | Mencuri kredensial/data |
| Penyerang jaringan (public Wi-Fi) | Menyadap/mengubah lalu lintas | Mencuri key atau respons API |
| Penyerang rantai pasok | Menyisipkan kode berbahaya lewat dependensi | Eksekusi kode di aplikasi |
| Pihak yang melihat layar / tangkapan layar | Melihat isi layar dan clipboard | Membocorkan data |
| Pengguna sendiri | Salah memasukkan key, menyalin data | Kesalahan operasional |

Batas kepercayaan utama:

1. **Sandbox aplikasi ↔ OS** — data di sandbox tidak dipercaya untuk rahasia
   jangka panjang; OS menyediakan Keystore/Keychain.
2. **Aplikasi ↔ jaringan** — semua data yang melintas dianggap dapat dibaca;
   wajib TLS.
3. **Aplikasi ↔ layanan pihak ketiga** — Gemini adalah pihak ketiga yang
   sertifikatnya tidak kita kendalikan.
4. **Build host ↔ artefak** — artefak yang beredar harus dapat ditelusuri ke
   commit dan tidak memuat simbol/debug yang memudahkan analisis.

## 3. Alur data ringkas

```text
Pengguna --(key)--> dialog API key --> Secure storage (Keystore)
Pengguna --(catatan)--> SQLite lokal (tidak dikirim ke mana pun)
Pengguna --(pertanyaan)--> HTTPS + header x-goog-api-key --> Gemini API
Event non-sensitif --> Telemetry (Firebase bila tersedia / log debug lokal)
Build host --(obfuscate + split symbols)--> APK/AAB
```

Catatan penting: **tidak ada backend milik sendiri**, sehingga tidak ada
otorisasi sisi server untuk catatan. Catatan tidak pernah meninggalkan
perangkat; satu-satunya data keluar adalah pertanyaan AI dan event telemetry
yang sudah disanitasi.

## 4. Ancaman dan kontrol

| ID | Ancaman | Jalur | Kontrol yang sudah ada | Risiko awal |
|---|---|---|---|---|
| T1 | API key tersimpan plaintext | `SharedPreferences`/backup | Hanya secure storage; migrasi + hapus plaintext lama; `allowBackup=false` | **Kritis** → SEC-001 |
| T2 | API key bocor lewat URL | Query string `?key=` pada request | Key dikirim lewat header `x-goog-api-key`; test memastikan query kosong | **Tinggi** → SEC-002 |
| T3 | Potongan key tampil di pesan error/UI | Pesan validasi & exception | Pesan generik tanpa potongan key; exception mentah tidak ditampilkan | **Sedang** → SEC-003 |
| T4 | Data disadap karena cleartext / backup terbuka / komponen terekspos | Jaringan, adb backup, intent | `usesCleartextTraffic=false`, `networkSecurityConfig` menolak cleartext, `allowBackup=false`, komponen `exported` ditinjau | **Tinggi** → SEC-004 |
| T5 | Binary mudah dibongkar/dimodifikasi | APK/AAB rilis | Obfuscation + `--split-debug-info`, R8 default Android | **Sedang** → SEC-005 |
| T6 | Log release membocorkan event/data | logcat | Log hanya aktif saat `kDebugMode`; parameter disanitasi | **Sedang** → SEC-006 |
| T7 | Dependensi usang/berhenti dipelihara | Rantai pasok | Versi dikunci `pubspec.lock`, `flutter pub outdated` ditinjau | **Sedang** → diterima, dipantau |
| T8 | Catatan terbaca pada perangkat yang di-root | Sandbox | Enkripsi perangkat Android + `allowBackup=false`; SQLite belum dienkripsi di level aplikasi | **Sedang** → diterima |
| T9 | Artefak rilis ditandatangani debug key | Distribusi | Hanya untuk uji internal; keystore produksi belum ada | **Tinggi (bila didistribusikan)** → diterima dengan syarat |
| T10 | MITM dengan sertifikat palsu | HTTPS ke Gemini | TLS + CA sistem; certificate pinning ke domain pihak ketiga **tidak** dipakai | **Rendah–Sedang** → diterima |

## 5. Skala penilaian risiko

| Skor | Kemungkinan (L) | Dampak (I) |
|---|---|---|
| 1 | Jarang | Minor (tidak ada data sensitif) |
| 2 | Mungkin | Sedang (data terbatas / gangguan) |
| 3 | Sering | Besar (kredensial/data pribadi) |

Prioritas = L × I:

- **6–9 = Tinggi/Kritis** → wajib diperbaiki sebelum rilis.
- **3–5 = Sedang** → perbaiki bila memungkinkan, atau terima dengan justifikasi.
- **1–2 = Rendah** → terima dan pantau.

## 6. Keputusan threat model

- T1–T6 diperbaiki pada Week 15 dan diuji; lihat
  [`security-review.md`](security-review.md).
- T7–T10 dicatat sebagai risiko sisa dengan justifikasi pada
  [`risk-register.md`](risk-register.md).
- Certificate pinning **tidak** diterapkan ke `generativelanguage.googleapis.com`
  karena domain pihak ketiga yang sertifikatnya dapat berganti tanpa
  pemberitahuan; pinning tanpa rencana rotasi berisiko memutus seluruh akses.
  Kompensasinya: TLS wajib, cleartext ditolak, dan key pengguna dapat dicabut
  sendiri.

## 7. Keterbatasan

- Tidak ada akses ke backend Gemini, sehingga pengujian otorisasi sisi server
  tidak dapat dilakukan.
- Tidak ada perangkat fisik; pengujian memakai emulator Pixel 7 (Android 16,
  API 36). Emulator tidak di-root, sehingga skenario penyerang dengan root
  disimulasikan lewat pembacaan sandbox build debug (`run-as`).
- Tidak ada akses Firebase/Play Console; verifikasi dashboard tidak dilakukan
  dan tidak difabrikasi.
