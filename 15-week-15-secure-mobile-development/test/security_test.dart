import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:week15_secure_mobile_development/core/security/key_store.dart';
import 'package:week15_secure_mobile_development/features/ai_chat/data/datasources/ai_remote_datasource.dart';

/// Penyimpanan palsu di memori untuk pengujian.
class FakeKeyStore implements KeyStore {
  final Map<String, String> values = {};

  @override
  Future<String?> read(String key) async => values[key];

  @override
  Future<void> write(String key, String value) async {
    values[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    values.remove(key);
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Secure API key storage (SEC-001)', () {
    test(
      'saveApiKey hanya menulis ke secure store, bukan SharedPreferences',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = FakeKeyStore();
        final datasource = AiRemoteDatasource(
          keyStore: store,
          client: MockClient((_) async => http.Response('{}', 200)),
        );

        await datasource.saveApiKey('AIzaDummyKeyUntukTest123');

        expect(store.values['ai_api_key'], 'AIzaDummyKeyUntukTest123');
        final prefs = await SharedPreferences.getInstance();
        expect(prefs.getString('ai_api_key'), isNull);
      },
    );

    test('getApiKey memigrasikan plaintext lama lalu menghapusnya', () async {
      SharedPreferences.setMockInitialValues({
        'ai_api_key': 'AIzaLegacyKeyPlaintext',
      });
      final store = FakeKeyStore();
      final datasource = AiRemoteDatasource(
        keyStore: store,
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      final key = await datasource.getApiKey();

      expect(key, 'AIzaLegacyKeyPlaintext');
      expect(store.values['ai_api_key'], 'AIzaLegacyKeyPlaintext');
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.containsKey('ai_api_key'), isFalse);
    });

    test(
      'saveApiKey dengan nilai kosong menghapus key dari secure store',
      () async {
        SharedPreferences.setMockInitialValues({});
        final store = FakeKeyStore()..values['ai_api_key'] = 'AIzaLama';
        final datasource = AiRemoteDatasource(
          keyStore: store,
          client: MockClient((_) async => http.Response('{}', 200)),
        );

        await datasource.saveApiKey('   ');

        expect(store.values.containsKey('ai_api_key'), isFalse);
      },
    );
  });

  group('Kebocoran API key pada request & error (SEC-002/SEC-003)', () {
    test('key dikirim lewat header, bukan query string URL', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FakeKeyStore()..values['ai_api_key'] = 'AIzaDummyKey';
      late Uri capturedUrl;
      String? capturedHeader;

      final client = MockClient((request) async {
        capturedUrl = request.url;
        capturedHeader = request.headers['x-goog-api-key'];
        return http.Response(
          jsonEncode({
            'candidates': [
              {
                'content': {
                  'parts': [
                    {'text': 'jawaban aman'},
                  ],
                },
              },
            ],
          }),
          200,
        );
      });

      final datasource = AiRemoteDatasource(keyStore: store, client: client);
      final answer = await datasource.ask('halo');

      expect(answer, 'jawaban aman');
      expect(capturedHeader, 'AIzaDummyKey');
      expect(capturedUrl.toString(), isNot(contains('key=')));
      expect(capturedUrl.query, isEmpty);
    });

    test('pesan format key salah tidak membocorkan potongan key', () async {
      SharedPreferences.setMockInitialValues({});
      final store = FakeKeyStore()..values['ai_api_key'] = 'rahasiaSuper123';
      final datasource = AiRemoteDatasource(
        keyStore: store,
        client: MockClient((_) async => http.Response('{}', 200)),
      );

      final answer = await datasource.ask('halo');

      expect(answer, isNot(contains('rahasia')));
      expect(answer, contains('Format kunci tidak dikenali'));
    });
  });
}
