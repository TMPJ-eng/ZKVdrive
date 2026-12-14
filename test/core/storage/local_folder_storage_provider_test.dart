import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zkvdrive/core/storage/storage.dart';

void main() {
  late Directory tempRoot;
  late LocalFolderStorageProvider provider;

  setUp(() async {
    tempRoot = await Directory.systemTemp.createTemp('zkvdrive_local_test_');
    provider = LocalFolderStorageProvider(rootDirectoryPath: tempRoot.path);
    await provider.connect();
    await provider.ensureVaultFolder();
  });

  tearDown(() async {
    await provider.disconnect();
    if (await tempRoot.exists()) {
      await tempRoot.delete(recursive: true);
    }
  });

  test('uploads, downloads, detects ETag conflicts, lists, and deletes files locally', () async {
    final data1 = Uint8List.fromList(utf8.encode('encrypted-blob-v1'));
    final uploaded = await provider.uploadStream(
      remotePath: VaultRemotePaths.vaultIndex,
      dataStream: Stream.value(data1),
    );
    expect(uploaded.etag, isNotNull);
    expect(uploaded.size, equals(data1.length));

    final downloaded = BytesBuilder();
    await for (final chunk in provider.downloadStream(VaultRemotePaths.vaultIndex)) {
      downloaded.add(chunk);
    }
    expect(downloaded.takeBytes(), equals(data1));

    // Wrong expectedEtag must throw StorageConflictException
    await expectLater(
      provider.uploadStream(
        remotePath: VaultRemotePaths.vaultIndex,
        dataStream: Stream.value(Uint8List.fromList([1, 2, 3])),
        expectedEtag: 'stale-etag',
      ),
      throwsA(isA<StorageConflictException>()),
    );

    // Matching expectedEtag succeeds
    final data2 = Uint8List.fromList(utf8.encode('encrypted-blob-v2-longer'));
    final updated = await provider.uploadStream(
      remotePath: VaultRemotePaths.vaultIndex,
      dataStream: Stream.value(data2),
      expectedEtag: uploaded.etag,
    );
    expect(updated.etag, isNot(equals(uploaded.etag)));

    final listed = await provider.listFiles();
    expect(listed.map((f) => f.name), contains('index.enc'));

    await provider.deleteFile(VaultRemotePaths.vaultIndex);
    expect(await provider.getFileMetadata(VaultRemotePaths.vaultIndex), isNull);
  });
}
