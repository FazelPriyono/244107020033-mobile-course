import 'package:flutter_secure_storage/flutter_secure_storage.dart';

/// Abstraksi penyimpanan nilai rahasia.
///
/// Tujuan abstraksi ini adalah agar akses secure storage dapat diganti dengan
/// implementasi palsu pada test, dan agar kode fitur tidak bergantung langsung
/// pada plugin platform.
abstract interface class KeyStore {
  Future<String?> read(String key);

  Future<void> write(String key, String value);

  Future<void> delete(String key);
}

/// Implementasi yang memakai Android Keystore / iOS Keychain melalui
/// `flutter_secure_storage`.
///
/// `encryptedSharedPreferences` membuat nilai dienkripsi oleh Keystore, bukan
/// disimpan sebagai teks biasa pada file preferensi.
class SecureKeyStore implements KeyStore {
  SecureKeyStore([FlutterSecureStorage? storage])
    : _storage =
          storage ??
          const FlutterSecureStorage(
            aOptions: AndroidOptions(encryptedSharedPreferences: true),
          );

  final FlutterSecureStorage _storage;

  @override
  Future<String?> read(String key) => _storage.read(key: key);

  @override
  Future<void> write(String key, String value) =>
      _storage.write(key: key, value: value);

  @override
  Future<void> delete(String key) => _storage.delete(key: key);
}
