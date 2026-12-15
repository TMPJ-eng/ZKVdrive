import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/account_profile.dart';
import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import '../../l10n/app_localizations.dart';
import '../settings/settings_screen.dart';
import '../viewer/secure_viewer_screen.dart';

/// Adaptive Google Drive-style encrypted file explorer.
class ExplorerScreen extends StatefulWidget {
  const ExplorerScreen({
    super.key,
    required this.controller,
    this.enableDesktopDrop = true,
    this.onSwitchToAccount,
  });

  final VaultAppController controller;
  final bool enableDesktopDrop;
  final Future<void> Function(AccountProfile account)? onSwitchToAccount;

  @override
  State<ExplorerScreen> createState() => _ExplorerScreenState();
}

enum _ExplorerSortMode { nameAsc, nameDesc, dateDesc, sizeDesc }

enum _ExplorerTypeFilter { all, images, pdf, videos, documents }

class _ExplorerScreenState extends State<ExplorerScreen> {
  int _selectedNavIndex = 0; // 0 = My Vault, 1 = Recents, 2 = Settings
  String? _currentFolderId;
  String? _lastActiveAccountId;
  String _searchQuery = '';
  bool _isDragging = false;
  bool _isGridView = true;
  _ExplorerSortMode _sortMode = _ExplorerSortMode.nameAsc;
  _ExplorerTypeFilter _typeFilter = _ExplorerTypeFilter.all;
  bool _showInspector = false;
  VaultFileEntry? _inspectedFile;
  VaultFolderEntry? _inspectedFolder;
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _lastActiveAccountId = widget.controller.activeAccount?.id;
  }

  Future<void> _handleVaultMenuSelected(String value) async {
    if (value == '__manage__') {
      await widget.controller.switchAccount();
      return;
    }
    final target = widget.controller.accounts.cast<AccountProfile?>().firstWhere(
          (a) => a?.id == value,
          orElse: () => null,
        );
    if (target == null || target.id == widget.controller.activeAccount?.id) {
      return;
    }
    if (widget.controller.trySwitchToUnlockedAccount(target)) {
      if (mounted) {
        setState(() {
          _currentFolderId = null;
          _searchQuery = '';
          _searchController.clear();
          _lastActiveAccountId = target.id;
        });
      }
      return;
    }
    final handler = widget.onSwitchToAccount;
    if (handler != null) {
      await handler(target);
    } else {
      await widget.controller.switchAccount();
    }
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  bool get _isDesktopLayout => MediaQuery.sizeOf(context).width >= 840;

  List<VaultFolderEntry> _buildBreadcrumbs(VaultIndex index) {
    final chain = <VaultFolderEntry>[];
    var cursor = _currentFolderId;
    final visited = <String>{};
    while (cursor != null && visited.add(cursor)) {
      final idx = index.folders.indexWhere((f) => f.id == cursor);
      if (idx == -1) break;
      final folder = index.folders[idx];
      chain.add(folder);
      cursor = folder.parentId;
    }
    return chain.reversed.toList();
  }

  Future<void> _pickAndUploadFiles() async {
    final targetAccountId = widget.controller.activeAccount?.id;
    final targetFolderId = _currentFolderId;
    final files = await FilePicker.pickFiles();
    if (files.isEmpty) return;

    for (final picked in files) {
      final length = (await picked.length()) ?? 0;
      await widget.controller.uploadFile(
        name: picked.name,
        plaintextStream: picked.readAsByteStream(),
        plaintextSize: length,
        mimeType: _guessMimeType(picked.name),
        folderId: targetFolderId,
        accountId: targetAccountId,
      );
    }
  }

  Future<void> _jumpToTransferFolder(
    String? accountId,
    String? folderId,
  ) async {
    if (accountId != null && accountId != widget.controller.activeAccount?.id) {
      final target = widget.controller.accounts
          .cast<AccountProfile?>()
          .firstWhere((a) => a?.id == accountId, orElse: () => null);
      if (target != null) {
        widget.controller.trySwitchToUnlockedAccount(target);
      }
    }
    if (!mounted) return;
    setState(() {
      _selectedNavIndex = 0;
      _searchQuery = '';
      _searchController.clear();
      _currentFolderId = folderId;
      _lastActiveAccountId = widget.controller.activeAccount?.id;
    });
  }

  Future<void> _pickAndUploadFolder() async {
    final targetAccountId = widget.controller.activeAccount?.id;
    final targetFolderId = _currentFolderId;
    final dirUri = await FilePicker.pickDirectory();
    if (dirUri == null || dirUri.scheme != 'file') return;
    final dirPath = dirUri.toFilePath();
    if (dirPath.isEmpty) return;

    try {
      await _uploadFolderWithGlobalProgress(
        Directory(dirPath),
        parentFolderId: targetFolderId,
        accountId: targetAccountId,
      );
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<
      ({
        int totalFiles,
        int totalBytes,
        List<({List<String> relFolders, File file, String name, int size})>
            files,
      })> _scanLocalDirectory(Directory rootDir) async {
    final collected =
        <({List<String> relFolders, File file, String name, int size})>[];
    var totalBytes = 0;

    Future<void> walk(Directory dir, List<String> relFolders) async {
      final entries = await dir.list(followLinks: false).toList();
      entries.sort((a, b) => a.path.compareTo(b.path));
      for (final entity in entries) {
        final baseName =
            entity.path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
        if (baseName == '.DS_Store' || baseName == 'Thumbs.db') continue;
        if (entity is Directory) {
          await walk(entity, [...relFolders, baseName]);
        } else if (entity is File) {
          final size = await entity.length();
          totalBytes += size;
          collected.add((
            relFolders: relFolders,
            file: entity,
            name: baseName,
            size: size,
          ));
        }
      }
    }

    await walk(rootDir, const []);
    return (
      totalFiles: collected.length,
      totalBytes: totalBytes,
      files: collected,
    );
  }

  Future<void> _uploadFolderWithGlobalProgress(
    Directory dir, {
    required String? parentFolderId,
    required String? accountId,
  }) async {
    final segments =
        dir.path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).toList();
    final folderName = segments.isEmpty ? 'Folder' : segments.last;

    widget.controller.showTransferPreparationStatus(
      label: folderName,
      statusDetail: 'Analyse du dossier « $folderName »…',
      accountId: accountId,
      rootFolderId: parentFolderId,
    );

    final scan = await _scanLocalDirectory(dir);
    widget.controller.beginFolderBatch(
      label: folderName,
      totalFiles: scan.totalFiles,
      totalBytes: scan.totalBytes,
      accountId: accountId,
      rootFolderId: parentFolderId,
    );

    var uploadedCount = 0;
    try {
      // Collect all unique folder paths (root + all subfolders) and create the
      // ENTIRE folder tree in ONE SINGLE index.enc commit (~0.5s instead of
      // hundreds of sequential writes!).
      final folderPaths = <List<String>>[
        [folderName],
      ];
      final seenPathKeys = <String>{folderName};
      for (final item in scan.files) {
        if (item.relFolders.isNotEmpty) {
          final fullSegs = <String>[folderName, ...item.relFolders];
          final key = fullSegs.join('/');
          if (seenPathKeys.add(key)) {
            folderPaths.add(fullSegs);
          }
        }
      }

      widget.controller.showTransferPreparationStatus(
        label: folderName,
        statusDetail:
            'Création de l\'arborescence (${folderPaths.length} dossier(s)) en 1 seul envoi…',
        accountId: accountId,
        rootFolderId: parentFolderId,
      );

      final folderIdByPath = await widget.controller.ensureFolderTree(
        baseParentId: parentFolderId,
        relativeFolderPaths: folderPaths,
        accountId: accountId,
      );
      final rootVaultFolderId = folderIdByPath[folderName] ?? parentFolderId;
      widget.controller.updateFolderBatchRootFolder(rootVaultFolderId);

      final queuedItems =
          <({File file, String name, int size, String? folderId})>[];
      for (final item in scan.files) {
        final key = item.relFolders.isEmpty
            ? folderName
            : '$folderName/${item.relFolders.join('/')}';
        queuedItems.add((
          file: item.file,
          name: item.name,
          size: item.size,
          folderId: folderIdByPath[key] ?? rootVaultFolderId,
        ));
      }

      // Start ETA clock right when actual file encryption & upload begins.
      widget.controller.resetFolderBatchClock();

      // Upload files in parallel (each file commits individually to index.enc
      // via VaultManager's serialized commit queue — no file batching).
      final maxConcurrentUploads = widget.controller.parallelUploads;
      var nextIndex = 0;
      final failedTasks =
          <({File file, String name, int size, String? folderId})>[];

      Future<void> worker() async {
        while (true) {
          if (nextIndex >= queuedItems.length) return;
          final task = queuedItems[nextIndex++];
          try {
            await widget.controller.uploadFile(
              name: task.name,
              plaintextStream: task.file.openRead(),
              plaintextSize: task.size,
              mimeType: _guessMimeType(task.name),
              folderId: task.folderId,
              accountId: accountId,
            );
            uploadedCount += 1;
          } catch (_) {
            failedTasks.add(task);
          }
        }
      }

      final workerCount = queuedItems.length < maxConcurrentUploads
          ? queuedItems.length
          : maxConcurrentUploads;
      await Future.wait([
        for (var i = 0; i < workerCount; i++) worker(),
      ]);

      if (mounted) {
        final pct = scan.totalFiles == 0
            ? 100
            : ((uploadedCount / scan.totalFiles) * 100).round();
        final errSuffix = failedTasks.isNotEmpty
            ? ' • ${failedTasks.length} erreur(s)'
            : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: Duration(seconds: failedTasks.isNotEmpty ? 8 : 4),
            content: Text(
              'Dossier "$folderName" : $pct % ($uploadedCount/${scan.totalFiles} fichiers envoyés$errSuffix)',
            ),
            action: failedTasks.isNotEmpty
                ? SnackBarAction(
                    label: 'Réessayer (${failedTasks.length})',
                    onPressed: () => _retryFailedUploads(
                      label: folderName,
                      tasks: failedTasks,
                      accountId: accountId,
                      rootFolderId: rootVaultFolderId,
                    ),
                  )
                : null,
          ),
        );
      }
    } finally {
      widget.controller.endFolderBatch();
    }
  }

  Future<void> _retryFailedUploads({
    required String label,
    required List<({File file, String name, int size, String? folderId})> tasks,
    required String? accountId,
    required String? rootFolderId,
  }) async {
    final totalBytes = tasks.fold<int>(0, (sum, t) => sum + t.size);
    widget.controller.beginFolderBatch(
      label: label,
      totalFiles: tasks.length,
      totalBytes: totalBytes,
      accountId: accountId,
      rootFolderId: rootFolderId,
    );
    var recovered = 0;
    var stillFailed = 0;
    try {
      final maxConcurrent = widget.controller.parallelUploads;
      var nextIndex = 0;
      Future<void> worker() async {
        while (true) {
          if (nextIndex >= tasks.length) return;
          final task = tasks[nextIndex++];
          try {
            await widget.controller.uploadFile(
              name: task.name,
              plaintextStream: task.file.openRead(),
              plaintextSize: task.size,
              mimeType: _guessMimeType(task.name),
              folderId: task.folderId,
              accountId: accountId,
            );
            recovered += 1;
          } catch (_) {
            stillFailed += 1;
          }
        }
      }

      final workerCount =
          tasks.length < maxConcurrent ? tasks.length : maxConcurrent;
      await Future.wait([
        for (var i = 0; i < workerCount; i++) worker(),
      ]);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              stillFailed > 0
                  ? 'Reprise "$label" : $recovered/${tasks.length} envoyés ($stillFailed restant(s))'
                  : 'Reprise "$label" : 100 % ($recovered/${tasks.length} fichiers envoyés)',
            ),
          ),
        );
      }
    } finally {
      widget.controller.endFolderBatch();
    }
  }

  /// Compares a vault folder against a local folder on disk to verify 100%
  /// completeness and optionally resume uploading only missing files.
  Future<void> _verifyOrResumeFolder(VaultFolderEntry folder) async {
    final targetAccountId = widget.controller.activeAccount?.id;
    final dirUri = await FilePicker.pickDirectory();
    if (dirUri == null || dirUri.scheme != 'file') return;
    final dirPath = dirUri.toFilePath();
    if (dirPath.isEmpty) return;

    final index = widget.controller.indexForAccount(targetAccountId);
    if (index == null) return;

    // Build set of "rel/path/to/file.ext" -> sizes already present in this vault folder.
    final presentByRelPath = <String, Set<int>>{};
    void collectVaultTree(String folderId, String prefix) {
      for (final f in index.files.where((x) => x.folderId == folderId)) {
        final rel = prefix.isEmpty ? f.name : '$prefix/${f.name}';
        presentByRelPath.putIfAbsent(rel, () => <int>{}).add(f.size);
      }
      for (final sub in index.folders.where((x) => x.parentId == folderId)) {
        final nextPrefix = prefix.isEmpty ? sub.name : '$prefix/${sub.name}';
        collectVaultTree(sub.id, nextPrefix);
      }
    }

    collectVaultTree(folder.id, '');

    final scan = await _scanLocalDirectory(Directory(dirPath));
    final missing =
        <({List<String> relFolders, File file, String name, int size})>[];
    var presentCount = 0;
    var presentBytes = 0;
    var missingBytes = 0;

    for (final item in scan.files) {
      final rel = item.relFolders.isEmpty
          ? item.name
          : '${item.relFolders.join('/')}/${item.name}';
      final sizes = presentByRelPath[rel];
      if (sizes != null && sizes.contains(item.size)) {
        presentCount += 1;
        presentBytes += item.size;
      } else {
        missing.add(item);
        missingBytes += item.size;
      }
    }

    if (!mounted) return;
    final totalFiles = scan.totalFiles;
    final fraction = totalFiles == 0
        ? 1.0
        : (scan.totalBytes > 0
            ? (presentBytes / scan.totalBytes).clamp(0.0, 1.0)
            : (presentCount / totalFiles).clamp(0.0, 1.0));
    final pct = (fraction * 100).round();
    final isComplete = missing.isEmpty;

    final shouldResume = await showDialog<bool>(
      context: context,
      builder: (ctx) {
        final scheme = Theme.of(ctx).colorScheme;
        return AlertDialog(
          title: Row(
            children: [
              Icon(
                isComplete
                    ? Icons.verified_rounded
                    : Icons.pending_actions_rounded,
                color: isComplete ? Colors.green : scheme.primary,
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  folder.name,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          content: SizedBox(
            width: 420,
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      isComplete
                          ? 'Complet à 100 %'
                          : 'Progression actuelle : $pct %',
                      style: Theme.of(ctx).textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w700,
                            color: isComplete ? Colors.green : scheme.primary,
                          ),
                    ),
                    Text(
                      '$presentCount / $totalFiles fichiers',
                      style: Theme.of(ctx).textTheme.bodySmall,
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                LinearProgressIndicator(
                  value: fraction,
                  color: isComplete ? Colors.green : null,
                ),
                const SizedBox(height: 12),
                Text(
                  'Déjà dans le coffre : ${_formatBytes(presentBytes)} / ${_formatBytes(scan.totalBytes)}',
                  style: Theme.of(ctx).textTheme.bodySmall,
                ),
                if (!isComplete) ...[
                  const SizedBox(height: 6),
                  Text(
                    'Manquants : ${missing.length} fichier(s) (${_formatBytes(missingBytes)})',
                    style: Theme.of(ctx).textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                  ),
                ],
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.of(ctx).pop(false),
              child: Text(AppLocalizations.of(ctx).cancelAction),
            ),
            if (!isComplete)
              FilledButton.icon(
                onPressed: () => Navigator.of(ctx).pop(true),
                icon: const Icon(Icons.play_arrow_rounded),
                label: Text('Compléter (${missing.length})'),
              ),
          ],
        );
      },
    );

    if (shouldResume != true || missing.isEmpty) return;

    widget.controller.beginFolderBatch(
      label: folder.name,
      totalFiles: missing.length,
      totalBytes: missingBytes,
      accountId: targetAccountId,
      rootFolderId: folder.id,
    );

    var uploadedCount = 0;
    final failedTasks =
        <({File file, String name, int size, String? folderId})>[];
    try {
      final subPaths = <List<String>>[];
      final seenKeys = <String>{};
      for (final item in missing) {
        if (item.relFolders.isNotEmpty) {
          final key = item.relFolders.join('/');
          if (seenKeys.add(key)) {
            subPaths.add(item.relFolders);
          }
        }
      }

      final folderIdByRelPath = subPaths.isEmpty
          ? const <String, String>{}
          : await widget.controller.ensureFolderTree(
              baseParentId: folder.id,
              relativeFolderPaths: subPaths,
              accountId: targetAccountId,
            );

      final queuedItems =
          <({File file, String name, int size, String? folderId})>[];
      for (final item in missing) {
        final key = item.relFolders.join('/');
        queuedItems.add((
          file: item.file,
          name: item.name,
          size: item.size,
          folderId:
              item.relFolders.isEmpty ? folder.id : (folderIdByRelPath[key] ?? folder.id),
        ));
      }

      // Start ETA clock right when actual missing-file uploads begin.
      widget.controller.resetFolderBatchClock();

      final maxConcurrentUploads = widget.controller.parallelUploads;
      var nextIndex = 0;

      Future<void> worker() async {
        while (true) {
          if (nextIndex >= queuedItems.length) return;
          final task = queuedItems[nextIndex++];
          try {
            await widget.controller.uploadFile(
              name: task.name,
              plaintextStream: task.file.openRead(),
              plaintextSize: task.size,
              mimeType: _guessMimeType(task.name),
              folderId: task.folderId,
              accountId: targetAccountId,
            );
            uploadedCount += 1;
          } catch (_) {
            failedTasks.add(task);
          }
        }
      }

      final workerCount = queuedItems.length < maxConcurrentUploads
          ? queuedItems.length
          : maxConcurrentUploads;
      await Future.wait([
        for (var i = 0; i < workerCount; i++) worker(),
      ]);

      if (mounted) {
        final msg = failedTasks.isNotEmpty
            ? 'Dossier "${folder.name}" : +$uploadedCount/${missing.length} fichier(s) (${failedTasks.length} erreur(s))'
            : 'Dossier "${folder.name}" complété à 100 % (+$uploadedCount fichier(s))';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            duration: Duration(seconds: failedTasks.isNotEmpty ? 8 : 4),
            content: Text(msg),
            action: failedTasks.isNotEmpty
                ? SnackBarAction(
                    label: 'Réessayer (${failedTasks.length})',
                    onPressed: () => _retryFailedUploads(
                      label: folder.name,
                      tasks: failedTasks,
                      accountId: targetAccountId,
                      rootFolderId: folder.id,
                    ),
                  )
                : null,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    } finally {
      widget.controller.endFolderBatch();
    }
  }

  Future<void> _handleDroppedFiles(DropDoneDetails details) async {
    setState(() => _isDragging = false);
    final targetAccountId = widget.controller.activeAccount?.id;
    final targetFolderId = _currentFolderId;
    try {
      for (final xfile in details.files) {
        final path = xfile.path;
        final type = FileSystemEntity.typeSync(path, followLinks: false);
        if (type == FileSystemEntityType.directory) {
          await _uploadFolderWithGlobalProgress(
            Directory(path),
            parentFolderId: targetFolderId,
            accountId: targetAccountId,
          );
        } else if (type == FileSystemEntityType.file) {
          final file = File(path);
          final length = await file.length();
          final name = xfile.name.isNotEmpty
              ? xfile.name
              : path.split(RegExp(r'[/\\]')).where((s) => s.isNotEmpty).last;
          await widget.controller.uploadFile(
            name: name,
            plaintextStream: file.openRead(),
            plaintextSize: length,
            mimeType: _guessMimeType(name),
            folderId: targetFolderId,
            accountId: targetAccountId,
          );
        } else {
          final length = await xfile.length();
          await widget.controller.uploadFile(
            name: xfile.name,
            plaintextStream: xfile.openRead(),
            plaintextSize: length,
            mimeType: _guessMimeType(xfile.name),
            folderId: targetFolderId,
            accountId: targetAccountId,
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _promptCreateFolder() async {
    final l10n = AppLocalizations.of(context);
    final name = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: l10n.newFolderAction,
        labelText: l10n.folderNameLabel,
        hintText: l10n.folderNameHint,
        confirmLabel: l10n.createAction,
        cancelLabel: l10n.cancelAction,
        fieldKey: const Key('new_folder_name_field'),
        confirmKey: const Key('confirm_create_folder_button'),
      ),
    );
    if (name == null || name.isEmpty) return;
    await widget.controller.createFolder(
      name: name,
      parentId: _currentFolderId,
    );
  }

  Future<void> _promptRename({
    required String initialName,
    required Future<void> Function(String newName) onConfirm,
  }) async {
    final l10n = AppLocalizations.of(context);
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: l10n.actionRename,
        labelText: l10n.newNameLabel,
        initialValue: initialName,
        confirmLabel: l10n.saveAction,
        cancelLabel: l10n.cancelAction,
      ),
    );
    if (newName == null || newName.isEmpty || newName == initialName) return;
    await onConfirm(newName);
  }

  Future<void> _promptMoveFile(VaultFileEntry file, VaultIndex index) async {
    final l10n = AppLocalizations.of(context);
    final targetId = await showDialog<Object?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.moveToTitle(file.name)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_RootSentinel.instance),
            child: ListTile(
              leading: const Icon(Icons.home_outlined),
              title: Text(l10n.vaultRootOption),
              dense: true,
            ),
          ),
          for (final folder in index.folders)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(folder.id),
              child: ListTile(
                leading: const Icon(Icons.folder_outlined),
                title: Text(folder.name),
                dense: true,
              ),
            ),
        ],
      ),
    );

    if (targetId == null) return;
    final resolved =
        identical(targetId, _RootSentinel.instance) ? null : targetId as String;
    await widget.controller.moveFile(
      fileId: file.id,
      targetFolderId: resolved,
    );
  }

  Future<void> _confirmDelete({
    required String label,
    required Future<void> Function() onDelete,
  }) async {
    final l10n = AppLocalizations.of(context);
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text(l10n.deleteConfirmTitle),
        content: Text(l10n.deleteConfirmBody(label)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text(l10n.cancelAction),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(l10n.actionDelete),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onDelete();
    }
  }

  String _sanitizeLocalSegment(String raw) {
    final cleaned = raw
        .replaceAll(RegExp(r'[/\\:*?"<>|\x00]'), '_')
        .trim();
    if (cleaned.isEmpty || cleaned == '.' || cleaned == '..') {
      return '_item';
    }
    return cleaned;
  }

  /// Recursively downloads and decrypts a vault folder (and all its subfolders
  /// and files) to a user-chosen local directory using streaming I/O + parallel
  /// workers + live ETA/speed progress.
  Future<void> _downloadFolder(
    VaultFolderEntry folder,
    VaultIndex index,
  ) async {
    final targetAccountId = widget.controller.activeAccount?.id;
    final destUri = await FilePicker.pickDirectory();
    if (destUri == null || destUri.scheme != 'file') return;
    final destBasePath = destUri.toFilePath();
    if (destBasePath.isEmpty) return;

    final sep = Platform.pathSeparator;
    final rootLocalDir = Directory(
      '$destBasePath$sep${_sanitizeLocalSegment(folder.name)}',
    );
    await rootLocalDir.create(recursive: true);

    final tasks = <({VaultFileEntry file, File localFile})>[];
    final dirsToCreate = <Directory>[];
    var totalBytes = 0;

    void collect(String folderId, String currentLocalPath) {
      for (final f in index.files.where((x) => x.folderId == folderId)) {
        final safeName = _sanitizeLocalSegment(f.name);
        tasks.add((
          file: f,
          localFile: File('$currentLocalPath$sep$safeName'),
        ));
        totalBytes += f.size;
      }
      for (final sub in index.folders.where((x) => x.parentId == folderId)) {
        final subPath =
            '$currentLocalPath$sep${_sanitizeLocalSegment(sub.name)}';
        dirsToCreate.add(Directory(subPath));
        collect(sub.id, subPath);
      }
    }

    collect(folder.id, rootLocalDir.path);

    for (final dir in dirsToCreate) {
      await dir.create(recursive: true);
    }

    if (tasks.isEmpty) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Dossier « ${folder.name} » créé (dossier vide).'),
          ),
        );
      }
      return;
    }

    widget.controller.beginFolderBatch(
      label: folder.name,
      totalFiles: tasks.length,
      totalBytes: totalBytes,
      accountId: targetAccountId,
      rootFolderId: folder.id,
      isUpload: false,
    );

    var downloadedCount = 0;
    var failedCount = 0;
    try {
      final maxConcurrent = widget.controller.parallelUploads;
      var nextIndex = 0;

      Future<void> worker() async {
        while (true) {
          if (nextIndex >= tasks.length) return;
          final task = tasks[nextIndex++];
          try {
            await widget.controller.downloadFileToFile(
              task.file,
              task.localFile,
              accountId: targetAccountId,
            );
            downloadedCount += 1;
          } catch (_) {
            failedCount += 1;
          }
        }
      }

      final workerCount =
          tasks.length < maxConcurrent ? tasks.length : maxConcurrent;
      await Future.wait([
        for (var i = 0; i < workerCount; i++) worker(),
      ]);

      if (mounted) {
        final errSuffix =
            failedCount > 0 ? ' • $failedCount erreur(s)' : '';
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              'Dossier « ${folder.name} » téléchargé ($downloadedCount/${tasks.length} fichiers$errSuffix)',
            ),
          ),
        );
      }
    } finally {
      widget.controller.endFolderBatch();
    }
  }

  Future<void> _downloadAndSaveFile(VaultFileEntry file) async {
    final l10n = AppLocalizations.of(context);
    final bytes = await widget.controller.downloadFileBytes(file);
    try {
      final savedUri = await FilePicker.saveFile(
        dialogTitle: l10n.saveDecryptedTitle,
        fileName: file.name,
        bytes: bytes,
        mimeType: file.mimeType,
      );
      if (savedUri != null && mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(l10n.downloadedSnackbar(file.name))),
        );
      }
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
  }

  Future<void> _promptMultiVaultSync({
    String? folderId,
    VaultFileEntry? file,
  }) async {
    final l10n = AppLocalizations.of(context);
    final activeId = widget.controller.activeAccount?.id;
    final otherAccounts = widget.controller.accounts
        .where((a) => a.id != activeId)
        .toList();

    final result = await showDialog<({List<String> targetIds, bool enableAuto})>(
      context: context,
      builder: (_) => _MultiVaultSyncDialog(
        controller: widget.controller,
        otherAccounts: otherAccounts,
      ),
    );
    if (result == null || result.targetIds.isEmpty) return;

    if (result.enableAuto && activeId != null) {
      final merged = {
        ...widget.controller.activeAutoMirrorTargets,
        ...result.targetIds,
      }.toList();
      await widget.controller.setAutoMirrorTargets(activeId, merged);
    }

    final summary = file != null
        ? await widget.controller.syncFileToVaults(
            file: file,
            targetAccountIds: result.targetIds,
          )
        : await widget.controller.syncFolderToVaults(
            sourceFolderId: folderId,
            targetAccountIds: result.targetIds,
          );

    if (!mounted) return;
    final msg = summary.errors.isNotEmpty
        ? '${l10n.multiSyncDoneSnackbar(summary.copiedFiles, summary.targetVaultCount, summary.skippedFiles)} (${summary.errors.first})'
        : l10n.multiSyncDoneSnackbar(
            summary.copiedFiles,
            summary.targetVaultCount,
            summary.skippedFiles,
          );
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  void _openViewer(VaultFileEntry file) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => SecureViewerScreen(
          controller: widget.controller,
          file: file,
        ),
      ),
    );
  }

  void _showMobileAddSheet() {
    final l10n = AppLocalizations.of(context);
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: Text(l10n.uploadAction),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAndUploadFiles();
              },
            ),
            ListTile(
              leading: const Icon(Icons.drive_folder_upload_rounded),
              title: Text(l10n.uploadFolderAction),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAndUploadFolder();
              },
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: Text(l10n.newFolderAction),
              onTap: () {
                Navigator.of(ctx).pop();
                _promptCreateFolder();
              },
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final activeId = widget.controller.activeAccount?.id;
    if (activeId != _lastActiveAccountId) {
      _lastActiveAccountId = activeId;
      _currentFolderId = null;
      _searchQuery = '';
      _searchController.clear();
    }

    final index = widget.controller.currentIndex;
    if (index == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final l10n = AppLocalizations.of(context);
    final isDesktop = _isDesktopLayout;
    final mainContent = _selectedNavIndex == 2
        ? SettingsScreen(controller: widget.controller)
        : _buildDriveView(context, index);

    if (isDesktop) {
      return Scaffold(
        body: Row(
          children: [
            _buildDesktopSidebar(context),
            const VerticalDivider(width: 1),
            Expanded(
              child: Column(
                children: [
                  _buildTopBar(context),
                  if (widget.controller.activeTransfer != null)
                    _TransferProgressBanner(
                      progress: widget.controller.activeTransfer!,
                      onOpenFolder: () => _jumpToTransferFolder(
                        widget.controller.activeTransfer!.targetAccountId,
                        widget.controller.activeTransfer!.targetFolderId,
                      ),
                    ),
                  Expanded(child: mainContent),
                ],
              ),
            ),
          ],
        ),
      );
    }

    return Scaffold(
      appBar: _buildMobileAppBar(context),
      body: Column(
        children: [
          if (widget.controller.activeTransfer != null)
            _TransferProgressBanner(
              progress: widget.controller.activeTransfer!,
              onOpenFolder: () => _jumpToTransferFolder(
                widget.controller.activeTransfer!.targetAccountId,
                widget.controller.activeTransfer!.targetFolderId,
              ),
            ),
          Expanded(child: mainContent),
        ],
      ),
      floatingActionButton: _selectedNavIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _showMobileAddSheet,
              icon: const Icon(Icons.add_rounded),
              label: Text(l10n.newAction),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (idx) => setState(() => _selectedNavIndex = idx),
        destinations: [
          NavigationDestination(
            icon: const Icon(Icons.folder_outlined),
            selectedIcon: const Icon(Icons.folder_rounded),
            label: l10n.navMyVault,
          ),
          NavigationDestination(
            icon: const Icon(Icons.schedule_outlined),
            selectedIcon: const Icon(Icons.schedule_rounded),
            label: l10n.navRecents,
          ),
          NavigationDestination(
            icon: const Icon(Icons.settings_outlined),
            selectedIcon: const Icon(Icons.settings_rounded),
            label: l10n.navSettings,
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final index = widget.controller.currentIndex;
    final totalFiles = index?.files.length ?? 0;
    final totalBytes =
        index?.files.fold<int>(0, (sum, f) => sum + f.size) ?? 0;

    return Material(
      color: scheme.surfaceContainerLowest,
      child: SizedBox(
        width: 256,
        child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  Icon(
                    Icons.enhanced_encryption_rounded,
                    color: scheme.primary,
                    size: 28,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    l10n.appTitle,
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              if (widget.controller.accounts.isNotEmpty) ...[
                const SizedBox(height: 12),
                _buildQuickVaultSwitcher(context),
              ],
              const SizedBox(height: 14),

              // Google Drive-style elevated "+ New" pill button
              PopupMenuButton<String>(
                key: const Key('drive_new_menu_button'),
                onSelected: (action) {
                  if (action == 'folder') {
                    _promptCreateFolder();
                  } else if (action == 'file') {
                    _pickAndUploadFiles();
                  } else if (action == 'upload_folder') {
                    _pickAndUploadFolder();
                  }
                },
                itemBuilder: (_) => [
                  PopupMenuItem(
                    value: 'folder',
                    child: Row(
                      children: [
                        const Icon(Icons.create_new_folder_outlined, size: 18),
                        const SizedBox(width: 10),
                        Text(l10n.newFolderAction),
                      ],
                    ),
                  ),
                  const PopupMenuDivider(),
                  PopupMenuItem(
                    value: 'file',
                    child: Row(
                      children: [
                        const Icon(Icons.upload_file_rounded, size: 18),
                        const SizedBox(width: 10),
                        Text(l10n.uploadAction),
                      ],
                    ),
                  ),
                  PopupMenuItem(
                    value: 'upload_folder',
                    child: Row(
                      children: [
                        const Icon(Icons.drive_folder_upload_rounded, size: 18),
                        const SizedBox(width: 10),
                        Text(l10n.uploadFolderAction),
                      ],
                    ),
                  ),
                ],
                child: Material(
                  elevation: 2,
                  shadowColor: Colors.black26,
                  color: scheme.surfaceContainerHigh,
                  borderRadius: BorderRadius.circular(16),
                  child: Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 18,
                      vertical: 14,
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.add_rounded, color: scheme.primary, size: 22),
                        const SizedBox(width: 10),
                        Text(
                          l10n.newAction,
                          style: theme.textTheme.titleSmall?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 10),

              // 1-click quick action buttons (Upload file / Upload folder / New folder)
              Row(
                children: [
                  Expanded(
                    child: IconButton.filledTonal(
                      key: const Key('desktop_upload_button'),
                      tooltip: l10n.uploadAction,
                      onPressed: _pickAndUploadFiles,
                      icon: const Icon(Icons.upload_file_rounded, size: 19),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: IconButton.filledTonal(
                      key: const Key('desktop_upload_folder_button'),
                      tooltip: l10n.uploadFolderAction,
                      onPressed: _pickAndUploadFolder,
                      icon: const Icon(
                        Icons.drive_folder_upload_rounded,
                        size: 19,
                      ),
                    ),
                  ),
                  const SizedBox(width: 6),
                  Expanded(
                    child: IconButton.filledTonal(
                      key: const Key('desktop_new_folder_button'),
                      tooltip: l10n.newFolderAction,
                      onPressed: _promptCreateFolder,
                      icon: const Icon(
                        Icons.create_new_folder_outlined,
                        size: 19,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),

              _SidebarNavTile(
                icon: Icons.folder_rounded,
                label: l10n.navMyVault,
                selected: _selectedNavIndex == 0,
                onTap: () => setState(() => _selectedNavIndex = 0),
              ),
              _SidebarNavTile(
                icon: Icons.schedule_rounded,
                label: l10n.navRecents,
                selected: _selectedNavIndex == 1,
                onTap: () => setState(() => _selectedNavIndex = 1),
              ),
              _SidebarNavTile(
                icon: Icons.settings_rounded,
                label: l10n.navSettings,
                selected: _selectedNavIndex == 2,
                onTap: () => setState(() => _selectedNavIndex = 2),
              ),

              const Spacer(),
              const Divider(),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
                child: Row(
                  children: [
                    Icon(
                      Icons.cloud_done_outlined,
                      size: 16,
                      color: scheme.onSurfaceVariant,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        l10n.storageUsedLabel(
                          totalFiles,
                          _formatBytes(totalBytes),
                        ),
                        style: theme.textTheme.labelSmall?.copyWith(
                          color: scheme.onSurfaceVariant,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              ListTile(
                dense: true,
                leading: const Icon(Icons.lock_outline_rounded),
                title: Text(l10n.lockAction),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(24),
                ),
                onTap: () => widget.controller.lockVault(),
              ),
            ],
          ),
        ),
      ),
      ),
    );
  }

  Widget _buildQuickVaultSwitcher(
    BuildContext context, {
    bool compact = false,
  }) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final active = widget.controller.activeAccount;
    final accounts = widget.controller.accounts;

    return PopupMenuButton<String>(
      key: const Key('quick_vault_switcher'),
      tooltip: l10n.switchAccountAction,
      onSelected: _handleVaultMenuSelected,
      itemBuilder: (ctx) => [
        for (final acc in accounts)
          PopupMenuItem<String>(
            key: Key('quick_switch_account_${acc.id}'),
            value: acc.id,
            child: Row(
              children: [
                Icon(
                  widget.controller.isAccountUnlockedInSession(acc.id)
                      ? Icons.lock_open_rounded
                      : Icons.lock_outline_rounded,
                  size: 18,
                  color: widget.controller.isAccountUnlockedInSession(acc.id)
                      ? Colors.green
                      : scheme.onSurfaceVariant,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    acc.label,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontWeight: acc.id == active?.id
                          ? FontWeight.w700
                          : FontWeight.w400,
                    ),
                  ),
                ),
                if (acc.id == active?.id) ...[
                  const SizedBox(width: 6),
                  Icon(Icons.check_rounded, size: 18, color: scheme.primary),
                ],
              ],
            ),
          ),
        const PopupMenuDivider(),
        PopupMenuItem<String>(
          value: '__manage__',
          child: Row(
            children: [
              const Icon(Icons.add_circle_outline_rounded, size: 18),
              const SizedBox(width: 10),
              Text(l10n.switchAccountAction),
            ],
          ),
        ),
      ],
      child: compact
          ? Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Flexible(
                  child: Text(
                    active?.label ?? l10n.appTitle,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
                const SizedBox(width: 4),
                const Icon(Icons.expand_more_rounded, size: 20),
              ],
            )
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
              decoration: BoxDecoration(
                color: scheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: scheme.outlineVariant),
              ),
              child: Row(
                children: [
                  Icon(
                    switch (active?.providerType) {
                      AccountProviderType.googleDrive =>
                        Icons.add_to_drive_rounded,
                      AccountProviderType.webDav => Icons.dns_rounded,
                      _ => Icons.folder_special_rounded,
                    },
                    size: 18,
                    color: scheme.primary,
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      active?.label ?? l10n.appTitle,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: theme.textTheme.labelLarge?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                  Icon(
                    Icons.unfold_more_rounded,
                    size: 18,
                    color: scheme.onSurfaceVariant,
                  ),
                ],
              ),
            ),
    );
  }

  PreferredSizeWidget _buildMobileAppBar(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppBar(
      title: widget.controller.accounts.isNotEmpty
          ? _buildQuickVaultSwitcher(context, compact: true)
          : Text(l10n.appTitle),
      actions: [
        IconButton(
          tooltip: l10n.syncAction,
          onPressed: widget.controller.isBusy
              ? null
              : () => widget.controller.syncIndex(),
          icon: const Icon(Icons.sync_rounded),
        ),
        IconButton(
          tooltip: l10n.lockAction,
          onPressed: () => widget.controller.lockVault(),
          icon: const Icon(Icons.lock_outline_rounded),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Padding(
      padding: const EdgeInsetsDirectional.fromSTEB(20, 12, 20, 8),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('explorer_search_field'),
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: l10n.searchPlaceholder,
                prefixIcon: const Icon(Icons.search_rounded),
                filled: true,
                fillColor: scheme.surfaceContainerHigh,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide.none,
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(28),
                  borderSide: BorderSide(color: scheme.primary, width: 1.5),
                ),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 12),
              ),
            ),
          ),
          const SizedBox(width: 8),
          IconButton(
            key: const Key('explorer_view_mode_toggle'),
            tooltip: _isGridView ? l10n.listViewTooltip : l10n.gridViewTooltip,
            onPressed: () => setState(() => _isGridView = !_isGridView),
            icon: Icon(
              _isGridView ? Icons.view_list_rounded : Icons.grid_view_rounded,
            ),
          ),
          if (_isDesktopLayout)
            IconButton(
              key: const Key('explorer_inspector_toggle'),
              tooltip: 'Inspecteur / Détails',
              onPressed: () => setState(() => _showInspector = !_showInspector),
              icon: Icon(
                _showInspector ? Icons.info_rounded : Icons.info_outline_rounded,
                color: _showInspector ? scheme.primary : null,
              ),
            ),
          IconButton(
            key: const Key('explorer_multi_sync_button'),
            tooltip: l10n.multiSyncAction,
            onPressed: widget.controller.isBusy
                ? null
                : () => _promptMultiVaultSync(folderId: _currentFolderId),
            icon: const Icon(Icons.cloud_sync_rounded),
          ),
          const SizedBox(width: 4),
          FilledButton.tonalIcon(
            key: const Key('explorer_sync_button'),
            onPressed: widget.controller.isBusy
                ? null
                : () async {
                    await widget.controller.syncIndex();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(l10n.syncedSnackbar),
                          duration: const Duration(seconds: 2),
                        ),
                      );
                    }
                  },
            icon: widget.controller.isBusy
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.sync_rounded, size: 18),
            label: Text(l10n.syncAction),
          ),
        ],
      ),
    );
  }

  bool _isDescendantFolder(
    VaultIndex index, {
    required String ancestorId,
    required String? candidateId,
  }) {
    var cursor = candidateId;
    final visited = <String>{};
    while (cursor != null && visited.add(cursor)) {
      if (cursor == ancestorId) return true;
      final idx = index.folders.indexWhere((f) => f.id == cursor);
      if (idx == -1) break;
      cursor = index.folders[idx].parentId;
    }
    return false;
  }

  bool _canAcceptDragPayload(
    _VaultDragPayload payload, {
    required String? targetFolderId,
    required VaultIndex index,
  }) {
    if (payload.isFolder) {
      final folder = payload.folder!;
      if (folder.id == targetFolderId) return false;
      if (folder.parentId == targetFolderId) return false;
      if (_isDescendantFolder(
        index,
        ancestorId: folder.id,
        candidateId: targetFolderId,
      )) {
        return false;
      }
      return true;
    } else {
      final file = payload.file!;
      return file.folderId != targetFolderId;
    }
  }

  Future<void> _handleInternalMove(
    _VaultDragPayload payload, {
    required String? targetFolderId,
    required String targetLabel,
  }) async {
    try {
      if (payload.isFolder) {
        await widget.controller.moveFolder(
          folderId: payload.folder!.id,
          targetParentId: targetFolderId,
        );
      } else {
        await widget.controller.moveFile(
          fileId: payload.file!.id,
          targetFolderId: targetFolderId,
        );
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('« ${payload.name} » déplacé dans « $targetLabel »'),
            duration: const Duration(seconds: 2),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.toString())),
        );
      }
    }
  }

  Future<void> _promptMoveFolder(
    VaultFolderEntry folder,
    VaultIndex index,
  ) async {
    final l10n = AppLocalizations.of(context);
    final eligibleTargets = index.folders
        .where(
          (f) =>
              f.id != folder.id &&
              !_isDescendantFolder(
                index,
                ancestorId: folder.id,
                candidateId: f.id,
              ),
        )
        .toList()
      ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

    final chosen = await showDialog<String?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text(l10n.moveToTitle(folder.name)),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop('__ROOT__'),
            child: Row(
              children: [
                const Icon(Icons.home_outlined, size: 20),
                const SizedBox(width: 10),
                Text(l10n.vaultRootOption),
              ],
            ),
          ),
          for (final target in eligibleTargets)
            SimpleDialogOption(
              onPressed: () => Navigator.of(ctx).pop(target.id),
              child: Row(
                children: [
                  const Icon(Icons.folder_outlined, size: 20),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(target.name, overflow: TextOverflow.ellipsis),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
    if (chosen == null) return;
    await widget.controller.moveFolder(
      folderId: folder.id,
      targetParentId: chosen == '__ROOT__' ? null : chosen,
    );
  }

  Widget _wrapDraggable(
    BuildContext context, {
    required _VaultDragPayload payload,
    required Widget child,
  }) {
    final scheme = Theme.of(context).colorScheme;
    final feedback = Material(
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: scheme.primaryContainer,
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              payload.isFolder
                  ? Icons.folder_rounded
                  : _iconForFile(payload.file!),
              size: 20,
              color: scheme.onPrimaryContainer,
            ),
            const SizedBox(width: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 220),
              child: Text(
                payload.name,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: Theme.of(context).textTheme.labelLarge?.copyWith(
                      color: scheme.onPrimaryContainer,
                      fontWeight: FontWeight.w600,
                    ),
              ),
            ),
          ],
        ),
      ),
    );

    final isDesktop =
        Platform.isMacOS || Platform.isWindows || Platform.isLinux;
    if (isDesktop) {
      return Draggable<_VaultDragPayload>(
        data: payload,
        dragAnchorStrategy: pointerDragAnchorStrategy,
        feedback: feedback,
        childWhenDragging: Opacity(opacity: 0.4, child: child),
        child: child,
      );
    }

    return LongPressDraggable<_VaultDragPayload>(
      data: payload,
      dragAnchorStrategy: pointerDragAnchorStrategy,
      feedback: feedback,
      childWhenDragging: Opacity(opacity: 0.4, child: child),
      child: child,
    );
  }

  Widget _wrapFolderDropTarget(
    BuildContext context, {
    required String? targetFolderId,
    required String targetLabel,
    required VaultIndex index,
    required Widget child,
    BorderRadius borderRadius = const BorderRadius.all(Radius.circular(14)),
  }) {
    final scheme = Theme.of(context).colorScheme;
    return DragTarget<_VaultDragPayload>(
      onWillAcceptWithDetails: (details) => _canAcceptDragPayload(
        details.data,
        targetFolderId: targetFolderId,
        index: index,
      ),
      onAcceptWithDetails: (details) => _handleInternalMove(
        details.data,
        targetFolderId: targetFolderId,
        targetLabel: targetLabel,
      ),
      builder: (ctx, candidateData, _) {
        final isHovering = candidateData.isNotEmpty;
        return AnimatedContainer(
          duration: const Duration(milliseconds: 120),
          decoration: isHovering
              ? BoxDecoration(
                  borderRadius: borderRadius,
                  border: Border.all(color: scheme.primary, width: 2),
                  color: scheme.primaryContainer.withValues(alpha: 0.35),
                )
              : null,
          child: child,
        );
      },
    );
  }

  Widget _buildDriveView(BuildContext context, VaultIndex index) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);
    final query = _searchQuery.toLowerCase();

    final List<VaultFolderEntry> visibleFolders;
    final List<VaultFileEntry> visibleFiles;

    if (query.isNotEmpty) {
      visibleFolders = index.folders
          .where((f) => f.name.toLowerCase().contains(query))
          .toList();
      visibleFiles = index.files
          .where((f) => f.name.toLowerCase().contains(query))
          .toList();
    } else if (_selectedNavIndex == 1) {
      visibleFolders = const [];
      visibleFiles = [...index.files];
    } else {
      visibleFolders = index.folders
          .where((f) => f.parentId == _currentFolderId)
          .toList();
      visibleFiles = index.files
          .where((f) => f.folderId == _currentFolderId)
          .toList();
    }

    // Apply quick type filter (images, PDF, videos, documents).
    if (_typeFilter != _ExplorerTypeFilter.all) {
      visibleFiles.retainWhere((f) => _matchesTypeFilter(f, _typeFilter));
    }

    // Apply user-selected sorting.
    int compareFolders(VaultFolderEntry a, VaultFolderEntry b) =>
        switch (_sortMode) {
          _ExplorerSortMode.nameAsc =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          _ExplorerSortMode.nameDesc =>
            b.name.toLowerCase().compareTo(a.name.toLowerCase()),
          _ExplorerSortMode.dateDesc => b.modifiedAt.compareTo(a.modifiedAt),
          _ExplorerSortMode.sizeDesc =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        };

    int compareFiles(VaultFileEntry a, VaultFileEntry b) => switch (_sortMode) {
          _ExplorerSortMode.nameAsc =>
            a.name.toLowerCase().compareTo(b.name.toLowerCase()),
          _ExplorerSortMode.nameDesc =>
            b.name.toLowerCase().compareTo(a.name.toLowerCase()),
          _ExplorerSortMode.dateDesc => b.modifiedAt.compareTo(a.modifiedAt),
          _ExplorerSortMode.sizeDesc => b.size.compareTo(a.size),
        };

    if (visibleFolders.isNotEmpty) {
      visibleFolders.sort(compareFolders);
    }
    if (_selectedNavIndex == 1 && _sortMode == _ExplorerSortMode.nameAsc) {
      visibleFiles.sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    } else {
      visibleFiles.sort(compareFiles);
    }

    final breadcrumbs = _buildBreadcrumbs(index);

    final driveContent = Stack(
      children: [
        Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            if (!_isDesktopLayout) _buildTopBar(context),

            if (_selectedNavIndex == 0 && query.isEmpty)
              Padding(
                padding: const EdgeInsetsDirectional.symmetric(
                  horizontal: 20,
                  vertical: 6,
                ),
                child: SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(
                    children: [
                      _wrapFolderDropTarget(
                        context,
                        targetFolderId: null,
                        targetLabel: l10n.navMyVault,
                        index: index,
                        borderRadius: BorderRadius.circular(10),
                        child: ActionChip(
                          avatar: const Icon(Icons.home_outlined, size: 16),
                          label: Text(l10n.navMyVault),
                          onPressed: () =>
                              setState(() => _currentFolderId = null),
                        ),
                      ),
                      for (final crumb in breadcrumbs) ...[
                        const Padding(
                          padding: EdgeInsets.symmetric(horizontal: 4),
                          child: Icon(Icons.chevron_right_rounded, size: 18),
                        ),
                        _wrapFolderDropTarget(
                          context,
                          targetFolderId: crumb.id,
                          targetLabel: crumb.name,
                          index: index,
                          borderRadius: BorderRadius.circular(10),
                          child: ActionChip(
                            label: Text(crumb.name),
                            onPressed: () =>
                                setState(() => _currentFolderId = crumb.id),
                          ),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

            // Quick type filter chips + Sort selector
            Padding(
              padding: const EdgeInsetsDirectional.fromSTEB(20, 2, 20, 6),
              child: Row(
                children: [
                  Expanded(
                    child: SingleChildScrollView(
                      scrollDirection: Axis.horizontal,
                      child: Row(
                        children: [
                          for (final f in const [
                            (val: _ExplorerTypeFilter.all, label: 'Tout'),
                            (val: _ExplorerTypeFilter.images, label: 'Images'),
                            (val: _ExplorerTypeFilter.pdf, label: 'PDF'),
                            (val: _ExplorerTypeFilter.videos, label: 'Vidéos'),
                            (
                              val: _ExplorerTypeFilter.documents,
                              label: 'Documents',
                            ),
                          ])
                            Padding(
                              padding: const EdgeInsetsDirectional.only(end: 6),
                              child: FilterChip(
                                label: Text(f.label),
                                selected: _typeFilter == f.val,
                                visualDensity: VisualDensity.compact,
                                onSelected: (_) =>
                                    setState(() => _typeFilter = f.val),
                              ),
                            ),
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 8),
                  PopupMenuButton<_ExplorerSortMode>(
                    tooltip: 'Trier',
                    initialValue: _sortMode,
                    onSelected: (mode) => setState(() => _sortMode = mode),
                    itemBuilder: (_) => const [
                      PopupMenuItem(
                        value: _ExplorerSortMode.nameAsc,
                        child: Text('Nom (A → Z)'),
                      ),
                      PopupMenuItem(
                        value: _ExplorerSortMode.nameDesc,
                        child: Text('Nom (Z → A)'),
                      ),
                      PopupMenuItem(
                        value: _ExplorerSortMode.dateDesc,
                        child: Text('Plus récents'),
                      ),
                      PopupMenuItem(
                        value: _ExplorerSortMode.sizeDesc,
                        child: Text('Plus lourds'),
                      ),
                    ],
                    child: Chip(
                      avatar: const Icon(Icons.sort_rounded, size: 16),
                      label: Text(
                        switch (_sortMode) {
                          _ExplorerSortMode.nameAsc => 'A → Z',
                          _ExplorerSortMode.nameDesc => 'Z → A',
                          _ExplorerSortMode.dateDesc => 'Récents',
                          _ExplorerSortMode.sizeDesc => 'Taille',
                        },
                      ),
                      visualDensity: VisualDensity.compact,
                    ),
                  ),
                ],
              ),
            ),

            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: visibleFolders.isEmpty && visibleFiles.isEmpty
                        ? _buildEmptyState(context, isSearch: query.isNotEmpty)
                        : ListView(
                            padding: const EdgeInsetsDirectional.fromSTEB(
                              20,
                              6,
                              20,
                              88,
                            ),
                            children: [
                              if (visibleFolders.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                    l10n.foldersSectionLabel,
                                    style:
                                        theme.textTheme.labelLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_isGridView)
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      for (final folder in visibleFolders)
                                        _wrapFolderDropTarget(
                                          context,
                                          targetFolderId: folder.id,
                                          targetLabel: folder.name,
                                          index: index,
                                          child: _wrapDraggable(
                                            context,
                                            payload:
                                                _VaultDragPayload.folder(folder),
                                            child: _buildDriveFolderCard(
                                              context,
                                              folder,
                                              index,
                                            ),
                                          ),
                                        ),
                                    ],
                                  )
                                else
                                  for (final folder in visibleFolders)
                                    _wrapFolderDropTarget(
                                      context,
                                      targetFolderId: folder.id,
                                      targetLabel: folder.name,
                                      index: index,
                                      borderRadius: BorderRadius.circular(10),
                                      child: _wrapDraggable(
                                        context,
                                        payload:
                                            _VaultDragPayload.folder(folder),
                                        child: _buildDriveFolderListTile(
                                          context,
                                          folder,
                                          index,
                                        ),
                                      ),
                                    ),
                                const SizedBox(height: 20),
                              ],
                              if (visibleFiles.isNotEmpty) ...[
                                Padding(
                                  padding: const EdgeInsets.only(bottom: 10),
                                  child: Text(
                                    l10n.filesSectionLabel,
                                    style:
                                        theme.textTheme.labelLarge?.copyWith(
                                      color: scheme.onSurfaceVariant,
                                      fontWeight: FontWeight.w600,
                                    ),
                                  ),
                                ),
                                if (_isGridView)
                                  Wrap(
                                    spacing: 12,
                                    runSpacing: 12,
                                    children: [
                                      for (final file in visibleFiles)
                                        _wrapDraggable(
                                          context,
                                          payload: _VaultDragPayload.file(file),
                                          child: _buildDriveFileCard(
                                            context,
                                            file,
                                            index,
                                          ),
                                        ),
                                    ],
                                  )
                                else
                                  for (final file in visibleFiles)
                                    _wrapDraggable(
                                      context,
                                      payload: _VaultDragPayload.file(file),
                                      child: _buildDriveFileListTile(
                                        context,
                                        file,
                                        index,
                                      ),
                                    ),
                              ],
                            ],
                          ),
                  ),
                  if (_isDesktopLayout && _showInspector)
                    _buildInspectorPanel(context, index),
                ],
              ),
            ),
          ],
        ),

        if (_isDragging)
          Positioned.fill(
            child: Container(
              margin: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: scheme.primaryContainer.withValues(alpha: 0.92),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: scheme.primary, width: 2.5),
              ),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      Icons.cloud_upload_rounded,
                      size: 56,
                      color: scheme.onPrimaryContainer,
                    ),
                    const SizedBox(height: 12),
                    Text(
                      l10n.dropOverlayText,
                      textAlign: TextAlign.center,
                      style: theme.textTheme.titleMedium?.copyWith(
                        color: scheme.onPrimaryContainer,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
      ],
    );

    final isDesktopPlatform =
        Platform.isMacOS || Platform.isWindows || Platform.isLinux;
    if (!widget.enableDesktopDrop || !isDesktopPlatform) {
      return driveContent;
    }

    return DropTarget(
      onDragEntered: (_) => setState(() => _isDragging = true),
      onDragExited: (_) => setState(() => _isDragging = false),
      onDragDone: _handleDroppedFiles,
      child: driveContent,
    );
  }

  Widget _buildFolderMenu(
    BuildContext context,
    VaultFolderEntry folder,
    VaultIndex index,
  ) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      iconSize: 20,
      onSelected: (action) {
        if (action == 'download_folder') {
          _downloadFolder(folder, index);
        } else if (action == 'details') {
          setState(() {
            _inspectedFolder = folder;
            _inspectedFile = null;
            _showInspector = true;
          });
        } else if (action == 'verify_resume') {
          _verifyOrResumeFolder(folder);
        } else if (action == 'multi_sync') {
          _promptMultiVaultSync(folderId: folder.id);
        } else if (action == 'move') {
          _promptMoveFolder(folder, index);
        } else if (action == 'rename') {
          _promptRename(
            initialName: folder.name,
            onConfirm: (n) => widget.controller.renameFolder(
              folderId: folder.id,
              newName: n,
            ),
          );
        } else if (action == 'delete') {
          _confirmDelete(
            label: folder.name,
            onDelete: () => widget.controller.deleteFolder(folder.id),
          );
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(
          value: 'download_folder',
          child: Row(
            children: [
              const Icon(Icons.download_rounded, size: 18),
              const SizedBox(width: 8),
              Text(l10n.actionDownload),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'details',
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18),
              SizedBox(width: 8),
              Text('Détails'),
            ],
          ),
        ),
        const PopupMenuItem(
          value: 'verify_resume',
          child: Row(
            children: [
              Icon(Icons.fact_check_outlined, size: 18),
              SizedBox(width: 8),
              Text('Vérifier / Compléter (100 %)'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'multi_sync',
          child: Row(
            children: [
              const Icon(Icons.cloud_sync_rounded, size: 18),
              const SizedBox(width: 8),
              Text(l10n.multiSyncAction),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'rename', child: Text(l10n.actionRename)),
        PopupMenuItem(value: 'move', child: Text(l10n.actionMove)),
        PopupMenuItem(value: 'delete', child: Text(l10n.actionDelete)),
      ],
    );
  }

  Widget _buildFileMenu(
    BuildContext context,
    VaultFileEntry file,
    VaultIndex index,
  ) {
    final l10n = AppLocalizations.of(context);
    return PopupMenuButton<String>(
      iconSize: 20,
      onSelected: (action) {
        if (action == 'details') {
          setState(() {
            _inspectedFile = file;
            _inspectedFolder = null;
            _showInspector = true;
          });
        } else if (action == 'preview') {
          _openViewer(file);
        } else if (action == 'download') {
          _downloadAndSaveFile(file);
        } else if (action == 'multi_sync') {
          _promptMultiVaultSync(file: file);
        } else if (action == 'rename') {
          _promptRename(
            initialName: file.name,
            onConfirm: (n) => widget.controller.renameFile(
              fileId: file.id,
              newName: n,
            ),
          );
        } else if (action == 'move') {
          _promptMoveFile(file, index);
        } else if (action == 'delete') {
          _confirmDelete(
            label: file.name,
            onDelete: () => widget.controller.deleteFile(file.id),
          );
        }
      },
      itemBuilder: (_) => [
        PopupMenuItem(value: 'preview', child: Text(l10n.actionPreview)),
        PopupMenuItem(value: 'download', child: Text(l10n.actionDownload)),
        const PopupMenuItem(
          value: 'details',
          child: Row(
            children: [
              Icon(Icons.info_outline_rounded, size: 18),
              SizedBox(width: 8),
              Text('Détails'),
            ],
          ),
        ),
        PopupMenuItem(
          value: 'multi_sync',
          child: Row(
            children: [
              const Icon(Icons.cloud_sync_rounded, size: 18),
              const SizedBox(width: 8),
              Text(l10n.multiSyncAction),
            ],
          ),
        ),
        const PopupMenuDivider(),
        PopupMenuItem(value: 'rename', child: Text(l10n.actionRename)),
        PopupMenuItem(value: 'move', child: Text(l10n.actionMove)),
        PopupMenuItem(value: 'delete', child: Text(l10n.actionDelete)),
      ],
    );
  }

  bool _matchesTypeFilter(VaultFileEntry file, _ExplorerTypeFilter filter) {
    final mime = file.mimeType.toLowerCase();
    final name = file.name.toLowerCase();
    return switch (filter) {
      _ExplorerTypeFilter.all => true,
      _ExplorerTypeFilter.images => mime.startsWith('image/') ||
          name.endsWith('.jpg') ||
          name.endsWith('.jpeg') ||
          name.endsWith('.png') ||
          name.endsWith('.webp') ||
          name.endsWith('.gif') ||
          name.endsWith('.heic'),
      _ExplorerTypeFilter.pdf =>
        mime == 'application/pdf' || name.endsWith('.pdf'),
      _ExplorerTypeFilter.videos => mime.startsWith('video/') ||
          name.endsWith('.mp4') ||
          name.endsWith('.mov') ||
          name.endsWith('.mkv') ||
          name.endsWith('.avi') ||
          name.endsWith('.webm'),
      _ExplorerTypeFilter.documents => mime.startsWith('text/') ||
          name.endsWith('.txt') ||
          name.endsWith('.md') ||
          name.endsWith('.doc') ||
          name.endsWith('.docx') ||
          name.endsWith('.xls') ||
          name.endsWith('.xlsx') ||
          name.endsWith('.csv') ||
          name.endsWith('.json') ||
          name.endsWith('.pptx'),
    };
  }

  Widget _buildInspectorPanel(BuildContext context, VaultIndex index) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final l10n = AppLocalizations.of(context);

    // Resolve live references in case the item was renamed or deleted.
    final file = _inspectedFile == null
        ? null
        : index.files.cast<VaultFileEntry?>().firstWhere(
              (f) => f?.id == _inspectedFile!.id,
              orElse: () => null,
            );
    final folder = _inspectedFolder == null
        ? null
        : index.folders.cast<VaultFolderEntry?>().firstWhere(
              (f) => f?.id == _inspectedFolder!.id,
              orElse: () => null,
            );

    Widget detailRow(String label, String value) => Padding(
          padding: const EdgeInsets.only(bottom: 10),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                label,
                style: theme.textTheme.labelSmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
              const SizedBox(height: 2),
              SelectableText(
                value,
                style: theme.textTheme.bodySmall?.copyWith(
                  fontWeight: FontWeight.w500,
                ),
              ),
            ],
          ),
        );

    return Container(
      width: 280,
      decoration: BoxDecoration(
        color: scheme.surfaceContainerLow,
        border: Border(left: BorderSide(color: scheme.outlineVariant)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 8, 8),
            child: Row(
              children: [
                Icon(Icons.info_outline_rounded, size: 18, color: scheme.primary),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Détails',
                    style: theme.textTheme.titleSmall?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.close_rounded, size: 18),
                  onPressed: () => setState(() => _showInspector = false),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Expanded(
            child: file != null
                ? ListView(
                    padding: const EdgeInsets.all(16),
                    children: [
                      Center(
                        child: Container(
                          width: 64,
                          height: 64,
                          decoration: BoxDecoration(
                            color: scheme.primaryContainer,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: Icon(
                            _iconForFile(file),
                            size: 32,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        file.name,
                        textAlign: TextAlign.center,
                        style: theme.textTheme.titleSmall?.copyWith(
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                      const SizedBox(height: 16),
                      detailRow('Taille', _formatBytes(file.size)),
                      detailRow('Type MIME', file.mimeType),
                      detailRow('Modifié le', _formatDate(file.modifiedAt)),
                      detailRow('Créé le', _formatDate(file.createdAt)),
                      if (file.ciphertextSha256 != null)
                        detailRow(
                          'Empreinte chiffrée (SHA-256)',
                          '${file.ciphertextSha256!.substring(0, 16)}…',
                        ),
                      const SizedBox(height: 8),
                      FilledButton.tonalIcon(
                        onPressed: () => _openViewer(file),
                        icon: const Icon(Icons.visibility_outlined, size: 18),
                        label: Text(l10n.actionPreview),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _downloadAndSaveFile(file),
                        icon: const Icon(Icons.download_rounded, size: 18),
                        label: Text(l10n.actionDownload),
                      ),
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                        onPressed: () => _promptMoveFile(file, index),
                        icon: const Icon(Icons.drive_file_move_outlined, size: 18),
                        label: Text(l10n.actionMove),
                      ),
                    ],
                  )
                : folder != null
                    ? ListView(
                        padding: const EdgeInsets.all(16),
                        children: [
                          Center(
                            child: Container(
                              width: 64,
                              height: 64,
                              decoration: BoxDecoration(
                                color: scheme.primaryContainer,
                                borderRadius: BorderRadius.circular(16),
                              ),
                              child: Icon(
                                Icons.folder_rounded,
                                size: 34,
                                color: scheme.onPrimaryContainer,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Text(
                            folder.name,
                            textAlign: TextAlign.center,
                            style: theme.textTheme.titleSmall?.copyWith(
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          const SizedBox(height: 16),
                          detailRow(
                            'Contenu direct',
                            '${index.folders.where((f) => f.parentId == folder.id).length} dossier(s), '
                                '${index.files.where((f) => f.folderId == folder.id).length} fichier(s)',
                          ),
                          detailRow('Modifié le', _formatDate(folder.modifiedAt)),
                          detailRow('Créé le', _formatDate(folder.createdAt)),
                          const SizedBox(height: 8),
                          FilledButton.icon(
                            onPressed: () => _downloadFolder(folder, index),
                            icon: const Icon(Icons.download_rounded, size: 18),
                            label: Text(l10n.actionDownload),
                          ),
                          const SizedBox(height: 8),
                          FilledButton.tonalIcon(
                            onPressed: () => _verifyOrResumeFolder(folder),
                            icon: const Icon(Icons.fact_check_outlined, size: 18),
                            label: const Text('Vérifier / Compléter (100 %)'),
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: () => _promptMoveFolder(folder, index),
                            icon: const Icon(
                              Icons.drive_file_move_outlined,
                              size: 18,
                            ),
                            label: Text(l10n.actionMove),
                          ),
                        ],
                      )
                    : Center(
                        child: Padding(
                          padding: const EdgeInsets.all(20),
                          child: Text(
                            'Faites un clic droit ou ouvrez le menu ⋮ → Détails sur un fichier ou un dossier pour afficher ses informations.',
                            textAlign: TextAlign.center,
                            style: theme.textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
          ),
        ],
      ),
    );
  }

  Widget _buildDriveFolderCard(
    BuildContext context,
    VaultFolderEntry folder,
    VaultIndex index,
  ) {
    final scheme = Theme.of(context).colorScheme;
    return SizedBox(
      width: 224,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => setState(() {
            _searchQuery = '';
            _searchController.clear();
            _selectedNavIndex = 0;
            _currentFolderId = folder.id;
          }),
          child: Padding(
            padding: const EdgeInsetsDirectional.fromSTEB(14, 6, 4, 6),
            child: Row(
              children: [
                Icon(Icons.folder_rounded, color: scheme.primary, size: 24),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    folder.name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                ),
                _buildFolderMenu(context, folder, index),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDriveFolderListTile(
    BuildContext context,
    VaultFolderEntry folder,
    VaultIndex index,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(Icons.folder_rounded, color: scheme.primary, size: 28),
        title: Text(
          folder.name,
          style: const TextStyle(fontWeight: FontWeight.w600),
        ),
        subtitle: Text('${l10n.folderLabel} • ${_formatDate(folder.modifiedAt)}'),
        onTap: () => setState(() {
          _searchQuery = '';
          _searchController.clear();
          _selectedNavIndex = 0;
          _currentFolderId = folder.id;
        }),
        trailing: _buildFolderMenu(context, folder, index),
      ),
    );
  }

  Widget _buildDriveFileCard(
    BuildContext context,
    VaultFileEntry file,
    VaultIndex index,
  ) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final accent = _accentColorForFile(file, scheme);

    return SizedBox(
      width: 224,
      height: 176,
      child: Material(
        color: scheme.surfaceContainerHigh,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: () => _openViewer(file),
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Icon(_iconForFile(file), color: accent, size: 18),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        file.name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodyMedium?.copyWith(
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                    SizedBox(
                      width: 28,
                      height: 28,
                      child: _buildFileMenu(context, file, index),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Container(
                    decoration: BoxDecoration(
                      color: scheme.surfaceContainerLowest,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Center(
                      child: Icon(
                        _iconForFile(file),
                        size: 44,
                        color: accent.withValues(alpha: 0.85),
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  '${_formatBytes(file.size)} • ${_formatDate(file.modifiedAt)}',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: theme.textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDriveFileListTile(
    BuildContext context,
    VaultFileEntry file,
    VaultIndex index,
  ) {
    final scheme = Theme.of(context).colorScheme;
    final accent = _accentColorForFile(file, scheme);
    return Card(
      margin: const EdgeInsets.only(bottom: 6),
      child: ListTile(
        leading: Icon(_iconForFile(file), color: accent, size: 26),
        title: Text(
          file.name,
          style: const TextStyle(fontWeight: FontWeight.w500),
        ),
        subtitle: Text(
          '${_formatBytes(file.size)} • ${_formatDate(file.modifiedAt)}',
        ),
        onTap: () => _openViewer(file),
        trailing: _buildFileMenu(context, file, index),
      ),
    );
  }

  Color _accentColorForFile(VaultFileEntry file, ColorScheme scheme) {
    final lower = file.name.toLowerCase();
    if (file.mimeType == 'application/pdf' || lower.endsWith('.pdf')) {
      return Colors.redAccent;
    }
    if (file.mimeType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.webp')) {
      return Colors.teal;
    }
    if (file.mimeType.startsWith('text/') ||
        lower.endsWith('.txt') ||
        lower.endsWith('.md') ||
        lower.endsWith('.json')) {
      return Colors.blueAccent;
    }
    return scheme.secondary;
  }

  Widget _buildEmptyState(BuildContext context, {required bool isSearch}) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(
              isSearch
                  ? Icons.search_off_rounded
                  : Icons.enhanced_encryption_outlined,
              size: 56,
              color: scheme.onSurfaceVariant.withValues(alpha: 0.55),
            ),
            const SizedBox(height: 14),
            Text(
              isSearch
                  ? l10n.emptySearchTitle(_searchQuery)
                  : l10n.emptyFolderTitle,
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              isSearch ? l10n.emptySearchSubtitle : l10n.emptyFolderSubtitle,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.bodySmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForFile(VaultFileEntry file) {
    final lower = file.name.toLowerCase();
    if (file.mimeType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg')) {
      return Icons.image_outlined;
    }
    if (file.mimeType == 'application/pdf' || lower.endsWith('.pdf')) {
      return Icons.picture_as_pdf_outlined;
    }
    if (file.mimeType.startsWith('text/') ||
        lower.endsWith('.txt') ||
        lower.endsWith('.md') ||
        lower.endsWith('.json')) {
      return Icons.description_outlined;
    }
    return Icons.insert_drive_file_outlined;
  }

  String _guessMimeType(String filename) {
    final lower = filename.toLowerCase();
    if (lower.endsWith('.png')) return 'image/png';
    if (lower.endsWith('.jpg') || lower.endsWith('.jpeg')) return 'image/jpeg';
    if (lower.endsWith('.gif')) return 'image/gif';
    if (lower.endsWith('.webp')) return 'image/webp';
    if (lower.endsWith('.pdf')) return 'application/pdf';
    if (lower.endsWith('.txt') || lower.endsWith('.md')) return 'text/plain';
    if (lower.endsWith('.json')) return 'application/json';
    return 'application/octet-stream';
  }

  String _formatBytes(int bytes) => _formatByteSize(bytes);

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '${local.year}-$m-$d $h:$min';
  }
}

class _VaultDragPayload {
  const _VaultDragPayload.folder(this.folder) : file = null;
  const _VaultDragPayload.file(this.file) : folder = null;

  final VaultFolderEntry? folder;
  final VaultFileEntry? file;

  bool get isFolder => folder != null;
  String get name => folder?.name ?? file!.name;
}

String _formatByteSize(int bytes) {
  if (bytes < 1024) return '$bytes B';
  if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
  if (bytes < 1024 * 1024 * 1024) {
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }
  return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
}

class _SidebarNavTile extends StatelessWidget {
  const _SidebarNavTile({
    required this.icon,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return ListTile(
      dense: true,
      selected: selected,
      selectedTileColor: scheme.secondaryContainer,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
      leading: Icon(icon),
      title: Text(label),
      onTap: onTap,
    );
  }
}

class _TransferProgressBanner extends StatelessWidget {
  const _TransferProgressBanner({
    required this.progress,
    this.onOpenFolder,
  });

  final TransferProgress progress;
  final VoidCallback? onOpenFolder;

  static String _formatSpeed(double bps) {
    if (bps < 1024) return '${bps.round()} B/s';
    if (bps < 1024 * 1024) return '${(bps / 1024).toStringAsFixed(1)} KB/s';
    return '${(bps / (1024 * 1024)).toStringAsFixed(1)} MB/s';
  }

  static String _formatEta(Duration eta) {
    if (eta.inSeconds <= 1) return '< 1 s';
    if (eta.inSeconds < 60) return '~${eta.inSeconds} s';
    final mins = eta.inMinutes;
    final secs = eta.inSeconds % 60;
    if (mins < 60) return '~$mins min ${secs.toString().padLeft(2, '0')} s';
    final hours = eta.inHours;
    final remMins = mins % 60;
    return '~$hours h ${remMins.toString().padLeft(2, '0')} min';
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);
    final filePercent = (progress.fraction * 100).round();
    final batchPercent = (progress.batchFraction * 100).round();

    final isPrepPhase =
        progress.statusDetail != null && progress.statusDetail!.isNotEmpty;

    final primaryLabel = isPrepPhase
        ? progress.statusDetail!
        : (progress.isBatch
            ? '${progress.batchLabel} — ${progress.batchCompletedFiles ?? 0}/${progress.batchTotalFiles} fichiers • $batchPercent %'
                '${(progress.batchTotalBytes ?? 0) > 0 ? ' (${_formatByteSize(progress.batchBytesProcessed ?? 0)} / ${_formatByteSize(progress.batchTotalBytes ?? 0)})' : ''}'
            : (progress.isUpload
                ? l10n.transferUploading(progress.fileName, filePercent)
                : l10n.transferDownloading(progress.fileName, filePercent)));

    final speedEtaParts = <String>[];
    if (!isPrepPhase && progress.bytesPerSecond != null) {
      speedEtaParts.add(_formatSpeed(progress.bytesPerSecond!));
    }
    if (!isPrepPhase && progress.estimatedRemaining != null) {
      speedEtaParts.add('${_formatEta(progress.estimatedRemaining!)} restant');
    }
    final speedEtaText = speedEtaParts.join(' • ');

    final canJumpToFolder = onOpenFolder != null &&
        (progress.targetFolderId != null || progress.targetAccountId != null);

    final double? barValue = progress.isIndeterminate
        ? null
        : (isPrepPhase
            ? progress.fraction
            : (progress.isBatch ? progress.batchFraction : progress.fraction));

    return Container(
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                isPrepPhase
                    ? Icons.create_new_folder_outlined
                    : (progress.isBatch
                        ? Icons.drive_folder_upload_rounded
                        : (progress.isUpload
                            ? Icons.lock_clock_outlined
                            : Icons.downloading_rounded)),
                size: 18,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      primaryLabel,
                      overflow: TextOverflow.ellipsis,
                      style: Theme.of(context).textTheme.labelMedium?.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                    ),
                    if (!isPrepPhase &&
                        (progress.isBatch || speedEtaText.isNotEmpty))
                      Text(
                        [
                          if (progress.isBatch)
                            progress.isUpload
                                ? l10n.transferUploading(
                                    progress.fileName,
                                    filePercent,
                                  )
                                : l10n.transferDownloading(
                                    progress.fileName,
                                    filePercent,
                                  ),
                          if (speedEtaText.isNotEmpty) speedEtaText,
                        ].join('  •  '),
                        overflow: TextOverflow.ellipsis,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              color: scheme.onSurfaceVariant,
                            ),
                      ),
                  ],
                ),
              ),
              if (canJumpToFolder) ...[
                const SizedBox(width: 8),
                TextButton.icon(
                  key: const Key('transfer_open_folder_button'),
                  onPressed: onOpenFolder,
                  icon: const Icon(Icons.folder_open_rounded, size: 16),
                  label: const Text('Aller au dossier'),
                  style: TextButton.styleFrom(
                    visualDensity: VisualDensity.compact,
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 4,
                    ),
                  ),
                ),
              ],
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: barValue),
        ],
      ),
    );
  }
}

class _TextPromptDialog extends StatefulWidget {
  const _TextPromptDialog({
    required this.title,
    required this.labelText,
    required this.confirmLabel,
    required this.cancelLabel,
    this.hintText,
    this.initialValue = '',
    this.fieldKey,
    this.confirmKey,
  });

  final String title;
  final String labelText;
  final String confirmLabel;
  final String cancelLabel;
  final String? hintText;
  final String initialValue;
  final Key? fieldKey;
  final Key? confirmKey;

  @override
  State<_TextPromptDialog> createState() => _TextPromptDialogState();
}

class _TextPromptDialogState extends State<_TextPromptDialog> {
  late final TextEditingController _controller;

  @override
  void initState() {
    super.initState();
    _controller = TextEditingController(text: widget.initialValue);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AlertDialog(
      title: Text(widget.title),
      content: TextField(
        key: widget.fieldKey,
        controller: _controller,
        autofocus: true,
        decoration: InputDecoration(
          labelText: widget.labelText,
          hintText: widget.hintText,
        ),
        onSubmitted: (val) => Navigator.of(context).pop(val.trim()),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(widget.cancelLabel),
        ),
        FilledButton(
          key: widget.confirmKey,
          onPressed: () => Navigator.of(context).pop(_controller.text.trim()),
          child: Text(widget.confirmLabel),
        ),
      ],
    );
  }
}

class _RootSentinel {
  const _RootSentinel._();
  static const instance = _RootSentinel._();
}

class _MultiVaultSyncDialog extends StatefulWidget {
  const _MultiVaultSyncDialog({
    required this.controller,
    required this.otherAccounts,
  });

  final VaultAppController controller;
  final List<AccountProfile> otherAccounts;

  @override
  State<_MultiVaultSyncDialog> createState() => _MultiVaultSyncDialogState();
}

class _MultiVaultSyncDialogState extends State<_MultiVaultSyncDialog> {
  final Set<String> _selected = {};
  bool _enableAutoMirror = false;

  @override
  void initState() {
    super.initState();
    final existingAuto = widget.controller.activeAutoMirrorTargets;
    for (final acc in widget.otherAccounts) {
      if (widget.controller.isAccountUnlockedInSession(acc.id)) {
        _selected.add(acc.id);
      }
    }
    _enableAutoMirror = existingAuto.isNotEmpty;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final scheme = Theme.of(context).colorScheme;

    return AlertDialog(
      title: Text(l10n.multiSyncDialogTitle),
      content: SizedBox(
        width: 420,
        child: widget.otherAccounts.isEmpty
            ? Text(l10n.multiSyncNoOtherVaults)
            : SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text(
                      l10n.multiSyncDialogSubtitle,
                      style: Theme.of(context).textTheme.bodySmall?.copyWith(
                            color: scheme.onSurfaceVariant,
                          ),
                    ),
                    const SizedBox(height: 12),
                    for (final acc in widget.otherAccounts) ...[
                      Builder(
                        builder: (_) {
                          final unlocked = widget.controller
                              .isAccountUnlockedInSession(acc.id);
                          return CheckboxListTile(
                            value: unlocked && _selected.contains(acc.id),
                            onChanged: unlocked
                                ? (checked) => setState(() {
                                      if (checked == true) {
                                        _selected.add(acc.id);
                                      } else {
                                        _selected.remove(acc.id);
                                      }
                                    })
                                : null,
                            secondary: Icon(
                              unlocked
                                  ? Icons.lock_open_rounded
                                  : Icons.lock_outline_rounded,
                              color: unlocked
                                  ? Colors.green
                                  : scheme.onSurfaceVariant,
                            ),
                            title: Text(acc.label),
                            subtitle: Text(
                              unlocked
                                  ? switch (acc.providerType) {
                                      AccountProviderType.googleDrive =>
                                        'Google Drive',
                                      AccountProviderType.webDav =>
                                        acc.webDavUrl ?? 'WebDAV / Nextcloud',
                                      AccountProviderType.localFolder =>
                                        l10n.localVaultTitle,
                                    }
                                  : l10n.multiSyncLockedHint,
                            ),
                          );
                        },
                      ),
                    ],
                    const Divider(),
                    CheckboxListTile(
                      contentPadding: EdgeInsets.zero,
                      value: _enableAutoMirror,
                      onChanged: (v) =>
                          setState(() => _enableAutoMirror = v ?? false),
                      title: Text(
                        l10n.autoMirrorToggleInDialog,
                        style: Theme.of(context).textTheme.bodySmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                      ),
                    ),
                  ],
                ),
              ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.of(context).pop(),
          child: Text(l10n.cancelAction),
        ),
        if (widget.otherAccounts.isNotEmpty)
          FilledButton.icon(
            key: const Key('confirm_multi_sync_button'),
            onPressed: _selected.isEmpty
                ? null
                : () => Navigator.of(context).pop((
                      targetIds: _selected.toList(),
                      enableAuto: _enableAutoMirror,
                    )),
            icon: const Icon(Icons.cloud_sync_rounded, size: 18),
            label: Text(l10n.multiSyncStartButton(_selected.length)),
          ),
      ],
    );
  }
}
