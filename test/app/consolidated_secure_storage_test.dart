import 'package:flutter_test/flutter_test.dart';
import 'package:zkvdrive/app/consolidated_secure_storage.dart';

class _RecordingKeychainBackend implements RawKeychainBackend {
  final Map<String, String> store = <String, String>{};
  final List<String> readKeys = <String>[];
  bool failBundleRead = false;

  @override
  Future<String?> read(String key) async {
    readKeys.add(key);
    if (failBundleRead && key == ConsolidatedSecureStorage.bundleKey) {
      throw Exception('OS Keychain denied');
    }
    return store[key];
  }

  @override
  Future<void> write(String key, String value) async {
    store[key] = value;
  }

  @override
  Future<void> delete(String key) async {
    store.remove(key);
  }
}

void main() {
  group('ConsolidatedSecureStorage', () {
    test('stores all app secrets in a single OS Keychain entry', () async {
      final backend = _RecordingKeychainBackend();
      final storage = ConsolidatedSecureStorage(backend: backend);

      await storage.write('zkvdrive_google_client_secret', 'secret-1');
      await storage.write('zkvdrive_oauth_tokens_acc1', '{"accessToken":"a"}');
      await storage.write('zkvdrive_chill_mk_vault1', 'base64-mk-1');
      await storage.write('zkvdrive_webdav_pass_acc2', 'wd-pass');

      // Only ONE physical key should exist in the OS Keychain.
      expect(backend.store.keys, equals([ConsolidatedSecureStorage.bundleKey]));

      // Simulate an app restart (fresh instance after update).
      backend.readKeys.clear();
      final restarted = ConsolidatedSecureStorage(backend: backend);
      expect(
        await restarted.read('zkvdrive_google_client_secret'),
        equals('secret-1'),
      );
      expect(
        await restarted.read('zkvdrive_oauth_tokens_acc1'),
        equals('{"accessToken":"a"}'),
      );
      expect(
        await restarted.read('zkvdrive_chill_mk_vault1'),
        equals('base64-mk-1'),
      );
      expect(
        await restarted.read('zkvdrive_webdav_pass_acc2'),
        equals('wd-pass'),
      );

      // Reading all 4 secrets after restart touched ONLY the single bundle key!
      expect(
        backend.readKeys,
        equals([ConsolidatedSecureStorage.bundleKey]),
      );
    });

    test('migrates legacy scattered Keychain keys into the single bundle and deletes them',
        () async {
      final backend = _RecordingKeychainBackend();
      backend.store['zkvdrive_google_client_secret'] = 'legacy-secret';
      backend.store['zkvdrive_oauth_tokens_acc1'] = '{"accessToken":"old"}';

      final storage = ConsolidatedSecureStorage(backend: backend);

      expect(
        await storage.read('zkvdrive_google_client_secret'),
        equals('legacy-secret'),
      );
      expect(
        await storage.read('zkvdrive_oauth_tokens_acc1'),
        equals('{"accessToken":"old"}'),
      );

      // Legacy keys must be removed; only the consolidated bundle remains.
      expect(backend.store.keys, equals([ConsolidatedSecureStorage.bundleKey]));
    });

    test('serializes concurrent writes without losing entries', () async {
      final backend = _RecordingKeychainBackend();
      final storage = ConsolidatedSecureStorage(backend: backend);

      await Future.wait([
        for (var i = 0; i < 10; i++) storage.write('key_$i', 'val_$i'),
      ]);

      storage.clearMemoryCache();
      for (var i = 0; i < 10; i++) {
        expect(await storage.read('key_$i'), equals('val_$i'));
      }
      expect(backend.store.keys, equals([ConsolidatedSecureStorage.bundleKey]));
    });

    test('deletes individual keys and removes bundle when empty', () async {
      final backend = _RecordingKeychainBackend();
      final storage = ConsolidatedSecureStorage(backend: backend);

      await storage.write('a', '1');
      await storage.write('b', '2');
      await storage.delete('a');
      expect(await storage.read('a'), isNull);
      expect(await storage.read('b'), equals('2'));

      await storage.delete('b');
      expect(backend.store, isEmpty);
    });

    test('never overwrites persisted bundle when initial Keychain read fails',
        () async {
      final backend = _RecordingKeychainBackend();
      backend.store[ConsolidatedSecureStorage.bundleKey] =
          '{"existing_secret":"precious"}';
      backend.failBundleRead = true;

      final storage = ConsolidatedSecureStorage(backend: backend);
      expect(await storage.read('existing_secret'), isNull);

      // Writing a new key while Keychain read failed must stay in RAM and
      // NEVER overwrite the real persisted bundle.
      await storage.write('new_token', 'temp-val');
      expect(await storage.read('new_token'), equals('temp-val'));
      expect(
        backend.store[ConsolidatedSecureStorage.bundleKey],
        equals('{"existing_secret":"precious"}'),
      );
    });
  });
}
