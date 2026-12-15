import 'dart:io';
import 'dart:typed_data';

/// Manages ephemeral decrypted preview files on disk (when needed, e.g. for
/// PDF viewers) and guarantees overwrite-and-delete cleanup on viewer close or
/// vault lock.
class SecureTempCache {
  final Set<String> _trackedPaths = {};

  /// Overwrites and deletes any orphaned `zkvdrive_preview_*` temp directories
  /// left behind by a previous crash or unexpected termination.
  static Future<void> purgeOrphanedCaches([Directory? baseDir]) async {
    final root = baseDir ?? Directory.systemTemp;
    try {
      if (!await root.exists()) return;
      await for (final entity in root.list(followLinks: false)) {
        final name = entity.path.split(Platform.pathSeparator).last;
        if (entity is Directory && name.startsWith('zkvdrive_preview_')) {
          try {
            await for (final child in entity.list(recursive: true)) {
              if (child is File) {
                await _secureDeleteFileStatic(child);
              }
            }
            await entity.delete(recursive: true);
          } catch (_) {}
        }
      }
    } catch (_) {}
  }

  /// Writes [bytes] into an isolated temporary file and tracks it for automatic
  /// wiping when [wipeFile] or [wipeAll] is called.
  Future<File> writeEphemeral(String filename, Uint8List bytes) async {
    final base = filename.split('/').last.split(r'\').last;
    var safeName = base.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    if (safeName.isEmpty || safeName == '.' || safeName == '..') {
      safeName = 'preview.bin';
    }
    final dir = await Directory.systemTemp.createTemp('zkvdrive_preview_');
    final file = File('${dir.path}${Platform.pathSeparator}$safeName');
    await file.writeAsBytes(bytes, flush: true);
    _trackedPaths.add(dir.path);
    return file;
  }

  /// Overwrites a single ephemeral file with zeros and deletes its parent temp
  /// directory.
  Future<void> wipeFile(File file) async {
    await _secureDeleteFile(file);
    final parent = file.parent;
    _trackedPaths.remove(parent.path);
    try {
      if (await parent.exists()) {
        await parent.delete(recursive: true);
      }
    } catch (_) {}
  }

  /// Overwrites and deletes ALL tracked temporary preview files/directories.
  Future<void> wipeAll() async {
    final paths = _trackedPaths.toList();
    _trackedPaths.clear();
    for (final dirPath in paths) {
      final dir = Directory(dirPath);
      try {
        if (await dir.exists()) {
          await for (final entity in dir.list(recursive: true)) {
            if (entity is File) {
              await _secureDeleteFile(entity);
            }
          }
          await dir.delete(recursive: true);
        }
      } catch (_) {}
    }
  }

  Future<void> _secureDeleteFile(File file) => _secureDeleteFileStatic(file);

  static Future<void> _secureDeleteFileStatic(File file) async {
    try {
      if (!await file.exists()) return;
      final length = await file.length();
      if (length > 0) {
        final raf = await file.open(mode: FileMode.writeOnly);
        try {
          const blockSize = 64 * 1024;
          final zeros = Uint8List(blockSize);
          var remaining = length;
          while (remaining > 0) {
            final toWrite = remaining < blockSize ? remaining : blockSize;
            await raf.writeFrom(zeros, 0, toWrite);
            remaining -= toWrite;
          }
          await raf.flush();
        } finally {
          await raf.close();
        }
      }
      await file.delete();
    } catch (_) {}
  }
}
