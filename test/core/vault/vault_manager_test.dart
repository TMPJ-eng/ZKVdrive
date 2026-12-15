import 'dart:convert';
import 'dart:ffi' as ffi;
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:sodium/sodium_sumo.dart' as sodium_vm;
import 'package:sodium_libs/sodium_libs_sumo.dart';
import 'package:zkvdrive/core/crypto/crypto.dart';
import 'package:zkvdrive/core/storage/storage.dart';
import 'package:zkvdrive/core/vault/vault.dart';

import '../storage/mock_cloud_storage_provider.dart';

ffi.DynamicLibrary _openTestLibsodium() {
  if (Platform.isMacOS) {
    for (final path in const [
      '/opt/homebrew/lib/libsodium.dylib',
      '/usr/local/lib/libsodium.dylib',
      'libsodium.dylib',
    ]) {
      if (File(path).existsSync() || !path.startsWith('/')) {
        return ffi.DynamicLibrary.open(path);
      }
    }
  } else if (Platform.isLinux) {
    for (final path in const ['libsodium.so.26', 'libsodium.so.23', 'libsodium.so']) {
      try {
        return ffi.DynamicLibrary.open(path);
      } on ArgumentError {
        continue;
      }
    }
  } else if (Platform.isWindows) {
    return ffi.DynamicLibrary.open('libsodium.dll');
  }
  throw UnsupportedError('Could not load libsodium for host test platform.');
}

Future<Uint8List> _collect(Stream<Uint8List> stream) async {
  final builder = BytesBuilder(copy: false);
  await for (final chunk in stream) {
    builder.add(chunk);
  }
  return builder.takeBytes();
}

void main() {
  late SodiumSumo sodium;
  late VaultCryptoEngine crypto;

  setUpAll(() async {
    sodium = await sodium_vm.SodiumSumoInit.init(_openTestLibsodium);
    crypto = VaultCryptoEngine(sodium);
  });

  group('Multi-device vault synchronization (PC + iPhone)', () {
    test('PC creates vault & uploads file; iPhone unlocks, verifies zero-knowledge, and decrypts', () async {
      final sharedCloud = MockCloudStorageProvider();
      await sharedCloud.connect();

      final pc = VaultManager(storage: sharedCloud, crypto: crypto);
      final iphone = VaultManager(storage: sharedCloud, crypto: crypto);

      try {
        // 1. PC creates vault
        final recoveryKey = await pc.createVault(
          'master-pass-2026',
          profile: Argon2Profile.interactive,
        );

        // 2. PC creates a folder and uploads a secret file
        final folder = await pc.createFolder(name: 'Finances 2026');
        final secretContent = Uint8List.fromList(
          utf8.encode('Confidentiel: relevé bancaire #42'),
        );
        final fileEntry = await pc.uploadFile(
          name: 'releve_decembre.pdf',
          plaintextStream: Stream.value(secretContent),
          plaintextSize: secretContent.length,
          mimeType: 'application/pdf',
          folderId: folder.id,
        );

        // 3. Verify zero-knowledge on the shared cloud:
        //    - Only vault.json, index.enc, and blobs/<uuid>.enc exist
        //    - No plaintext filename or content leaks anywhere on the cloud
        final rawFiles = sharedCloud.rawFiles;
        expect(rawFiles.keys, contains(VaultRemotePaths.vaultConfig));
        expect(rawFiles.keys, contains(VaultRemotePaths.vaultIndex));
        expect(rawFiles.keys, contains('blobs/${fileEntry.id}.enc'));

        for (final entry in rawFiles.entries) {
          final asLatin1 = latin1.decode(entry.value, allowInvalid: true);
          expect(asLatin1, isNot(contains('releve_decembre.pdf')));
          expect(asLatin1, isNot(contains('Finances 2026')));
          expect(asLatin1, isNot(contains('relevé bancaire')));
        }

        // 4. iPhone unlocks the same vault with password and downloads the file
        final iphoneIndex = await iphone.unlockWithPassword('master-pass-2026');
        expect(iphoneIndex.folders.single.name, equals('Finances 2026'));
        expect(iphoneIndex.files.single.name, equals('releve_decembre.pdf'));

        final decryptedOnIphone = await _collect(
          iphone.downloadFile(fileEntry.id),
        );
        expect(decryptedOnIphone, equals(secretContent));

        // 5. iPhone can also unlock via recovery key
        iphone.lock();
        expect(iphone.isUnlocked, isFalse);
        final recoveredIndex = await iphone.unlockWithRecoveryKey(recoveryKey);
        expect(recoveredIndex.files.single.id, equals(fileEntry.id));
      } finally {
        pc.lock();
        iphone.lock();
      }
    });

    test('failOnConflict prevents iPhone from overwriting PC changes when ETag changed', () async {
      final sharedCloud = MockCloudStorageProvider();
      await sharedCloud.connect();

      final pc = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.failOnConflict,
      );
      final iphone = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.failOnConflict,
      );

      try {
        await pc.createVault('shared-pass', profile: Argon2Profile.interactive);
        await iphone.unlockWithPassword('shared-pass');

        // PC uploads a file -> advances remote index.enc ETag
        final pcBytes = Uint8List.fromList(utf8.encode('from PC'));
        await pc.uploadFile(
          name: 'pc_notes.txt',
          plaintextStream: Stream.value(pcBytes),
          plaintextSize: pcBytes.length,
        );

        // iPhone still holds the stale ETag and tries to upload -> MUST fail
        final iphoneBytes = Uint8List.fromList(utf8.encode('from iPhone'));
        await expectLater(
          iphone.uploadFile(
            name: 'iphone_photo.jpg',
            plaintextStream: Stream.value(iphoneBytes),
            plaintextSize: iphoneBytes.length,
          ),
          throwsA(isA<VaultSyncConflictException>()),
        );

        // Orphan blob from failed iPhone upload must be cleaned up, and PC file preserved
        final blobs = await sharedCloud.listFiles(
          directoryPath: VaultRemotePaths.blobsFolderName,
        );
        expect(blobs.length, equals(1));

        // After explicit syncIndex(), iPhone sees PC's file and can now write cleanly
        final synced = await iphone.syncIndex();
        expect(synced.files.map((f) => f.name), equals(['pc_notes.txt']));

        await iphone.uploadFile(
          name: 'iphone_photo.jpg',
          plaintextStream: Stream.value(iphoneBytes),
          plaintextSize: iphoneBytes.length,
        );

        final finalIndex = await pc.syncIndex();
        expect(
          finalIndex.files.map((f) => f.name),
          unorderedEquals(['pc_notes.txt', 'iphone_photo.jpg']),
        );
      } finally {
        pc.lock();
        iphone.lock();
      }
    });

    test('detects conflict using modifiedAt fallback when provider omits ETag', () async {
      final sharedCloud = MockCloudStorageProvider(emitEtags: false);
      await sharedCloud.connect();

      final pc = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.failOnConflict,
      );
      final iphone = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.failOnConflict,
      );

      try {
        await pc.createVault('shared-pass', profile: Argon2Profile.interactive);
        await iphone.unlockWithPassword('shared-pass');

        await pc.createFolder(name: 'PC Folder');

        await expectLater(
          iphone.createFolder(name: 'iPhone Folder'),
          throwsA(isA<VaultSyncConflictException>()),
        );
      } finally {
        pc.lock();
        iphone.lock();
      }
    });

    test('pullAndMerge automatically merges concurrent PC and iPhone uploads without data loss', () async {
      final sharedCloud = MockCloudStorageProvider();
      await sharedCloud.connect();

      final pc = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.pullAndMerge,
      );
      final iphone = VaultManager(
        storage: sharedCloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.pullAndMerge,
      );

      try {
        await pc.createVault('shared-pass', profile: Argon2Profile.interactive);
        await iphone.unlockWithPassword('shared-pass');

        // PC uploads contrat.pdf
        final pdfBytes = Uint8List.fromList(utf8.encode('%PDF-1.7-secret'));
        final pdfEntry = await pc.uploadFile(
          name: 'contrat.pdf',
          plaintextStream: Stream.value(pdfBytes),
          plaintextSize: pdfBytes.length,
          mimeType: 'application/pdf',
        );

        // iPhone (stale index) uploads photo.jpg -> auto-pulls PC's index and merges!
        final jpgBytes = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3]);
        final jpgEntry = await iphone.uploadFile(
          name: 'photo.jpg',
          plaintextStream: Stream.value(jpgBytes),
          plaintextSize: jpgBytes.length,
          mimeType: 'image/jpeg',
        );

        // iPhone already has both files in its index
        expect(
          iphone.currentIndex.files.map((f) => f.name),
          unorderedEquals(['contrat.pdf', 'photo.jpg']),
        );

        // PC syncs and can decrypt both files
        await pc.syncIndex();
        expect(
          pc.currentIndex.files.map((f) => f.name),
          unorderedEquals(['contrat.pdf', 'photo.jpg']),
        );
        expect(await _collect(pc.downloadFile(pdfEntry.id)), equals(pdfBytes));
        expect(await _collect(pc.downloadFile(jpgEntry.id)), equals(jpgBytes));

        // PC renames and deletes a file; iPhone sees the updated state after sync
        await pc.renameFile(fileId: pdfEntry.id, newName: 'contrat_signe.pdf');
        await pc.deleteFile(jpgEntry.id);

        final refreshedIphone = await iphone.syncIndex();
        expect(
          refreshedIphone.files.map((f) => f.name),
          equals(['contrat_signe.pdf']),
        );
        expect(
          await sharedCloud.getFileMetadata(jpgEntry.blobPath),
          isNull,
        );
      } finally {
        pc.lock();
        iphone.lock();
      }
    });

    test('concurrent parallel uploads commit individually with zero ETag conflicts',
        () async {
      final cloud = MockCloudStorageProvider();
      await cloud.connect();
      final vault = VaultManager(
        storage: cloud,
        crypto: crypto,
        conflictStrategy: VaultConflictStrategy.failOnConflict,
      );

      await vault.createVault(
        'Parallel-Upload-Password-2026!',
        profile: Argon2Profile.interactive,
      );

      try {
        final uploads = List.generate(8, (i) {
          final data = Uint8List.fromList(utf8.encode('mini-file-payload-$i'));
          return vault.uploadFile(
            name: 'mini_$i.txt',
            plaintextStream: Stream.value(data),
            plaintextSize: data.length,
            mimeType: 'text/plain',
          );
        });

        final entries = await Future.wait(uploads);
        expect(entries.length, equals(8));
        expect(vault.currentIndex.files.length, equals(8));
        expect(
          vault.currentIndex.files.map((f) => f.name),
          unorderedEquals([for (var i = 0; i < 8; i++) 'mini_$i.txt']),
        );

        for (var i = 0; i < 8; i++) {
          final entry = entries[i];
          final decrypted = await _collect(vault.downloadFile(entry.id));
          expect(utf8.decode(decrypted), equals('mini-file-payload-$i'));
        }
      } finally {
        vault.lock();
      }
    });

    test('moveFolder moves folders cleanly and rejects self/descendant cycles',
        () async {
      final cloud = MockCloudStorageProvider();
      await cloud.connect();
      final vault = VaultManager(storage: cloud, crypto: crypto);

      await vault.createVault(
        'Move-Folder-Password-2026!',
        profile: Argon2Profile.interactive,
      );

      try {
        final f1 = await vault.createFolder(name: 'Dossier 1');
        final f2 = await vault.createFolder(name: 'Dossier 2');
        final childOfF1 =
            await vault.createFolder(name: 'Sous-dossier', parentId: f1.id);

        // Move Dossier 1 into Dossier 2
        final moved = await vault.moveFolder(
          folderId: f1.id,
          targetParentId: f2.id,
        );
        expect(moved.parentId, equals(f2.id));

        // Reject moving Dossier 2 into Dossier 1 or Sous-dossier (cycle)
        await expectLater(
          vault.moveFolder(folderId: f2.id, targetParentId: f1.id),
          throwsArgumentError,
        );
        await expectLater(
          vault.moveFolder(folderId: f2.id, targetParentId: childOfF1.id),
          throwsArgumentError,
        );
        // Reject self-move
        await expectLater(
          vault.moveFolder(folderId: f1.id, targetParentId: f1.id),
          throwsArgumentError,
        );

        // Move Dossier 1 back to vault root (null)
        final backToRoot = await vault.moveFolder(
          folderId: f1.id,
          targetParentId: null,
        );
        expect(backToRoot.parentId, isNull);
      } finally {
        vault.lock();
      }
    });

    test('ensureFolderTree creates deep nested folders in 1 single commit and reuses existing ones',
        () async {
      final cloud = MockCloudStorageProvider();
      await cloud.connect();
      final vault = VaultManager(storage: cloud, crypto: crypto);

      await vault.createVault(
        'Tree-Commit-Password-2026!',
        profile: Argon2Profile.interactive,
      );

      try {
        final revBefore = vault.currentIndex.revision;
        final paths = <List<String>>[
          for (var i = 0; i < 15; i++) ['BigFolder', 'Sub_$i', 'Nested_$i'],
        ];

        final first = await vault.ensureFolderTree(
          baseParentId: null,
          relativeFolderPaths: paths,
        );
        // 1 root + 15 Sub_i + 15 Nested_i = 31 folders created in ONE revision bump!
        expect(vault.currentIndex.folders.length, equals(31));
        expect(vault.currentIndex.revision, equals(revBefore + 1));
        expect(first['BigFolder'], isNotNull);
        expect(first['BigFolder/Sub_14/Nested_14'], isNotNull);

        // Calling again with the exact same tree reuses all folders with ZERO new revision!
        final second = await vault.ensureFolderTree(
          baseParentId: null,
          relativeFolderPaths: paths,
        );
        expect(vault.currentIndex.folders.length, equals(31));
        expect(vault.currentIndex.revision, equals(revBefore + 1));
        expect(
          second['BigFolder/Sub_14/Nested_14'],
          equals(first['BigFolder/Sub_14/Nested_14']),
        );
      } finally {
        vault.lock();
      }
    });
  });
}
