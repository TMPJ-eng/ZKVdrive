import 'dart:io';

import 'package:desktop_drop/desktop_drop.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import '../settings/settings_screen.dart';
import '../viewer/secure_viewer_screen.dart';

/// Adaptive Google Drive-style encrypted file explorer.
///
/// - Desktop (width >= 840): persistent sidebar + drag & drop upload zone.
/// - Mobile (width < 840): bottom NavigationBar + FAB action sheet.
class ExplorerScreen extends StatefulWidget {
  const ExplorerScreen({
    super.key,
    required this.controller,
    this.enableDesktopDrop = true,
  });

  final VaultAppController controller;
  final bool enableDesktopDrop;

  @override
  State<ExplorerScreen> createState() => _ExplorerScreenState();
}

class _ExplorerScreenState extends State<ExplorerScreen> {
  int _selectedNavIndex = 0; // 0 = Mon Coffre, 1 = Récents, 2 = Paramètres
  String? _currentFolderId;
  String _searchQuery = '';
  bool _isDragging = false;
  final _searchController = TextEditingController();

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
    final result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      withReadStream: true,
    );
    if (result == null) return;

    for (final picked in result.files) {
      Stream<List<int>>? stream = picked.readStream;
      if (stream == null && picked.path != null) {
        stream = File(picked.path!).openRead();
      } else if (stream == null && picked.bytes != null) {
        stream = Stream.value(picked.bytes!);
      }
      if (stream == null) continue;

      await widget.controller.uploadFile(
        name: picked.name,
        plaintextStream: stream,
        plaintextSize: picked.size,
        mimeType: _guessMimeType(picked.name),
        folderId: _currentFolderId,
      );
    }
  }

  Future<void> _handleDroppedFiles(DropDetails details) async {
    setState(() => _isDragging = false);
    for (final item in details.items) {
      if (item is! DropFileItem) continue;
      final length = (await item.file.length()) ?? 0;
      await widget.controller.uploadFile(
        name: item.name,
        plaintextStream: item.file.openRead(),
        plaintextSize: length,
        mimeType: item.mimeType ?? _guessMimeType(item.name),
        folderId: _currentFolderId,
      );
    }
  }

  Future<void> _promptCreateFolder() async {
    final name = await showDialog<String>(
      context: context,
      builder: (_) => const _TextPromptDialog(
        title: 'Nouveau dossier',
        labelText: 'Nom du dossier',
        hintText: 'Ex. Documents fiscaux',
        confirmLabel: 'Créer',
        fieldKey: Key('new_folder_name_field'),
        confirmKey: Key('confirm_create_folder_button'),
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
    final newName = await showDialog<String>(
      context: context,
      builder: (_) => _TextPromptDialog(
        title: 'Renommer',
        labelText: 'Nouveau nom',
        initialValue: initialName,
        confirmLabel: 'Enregistrer',
      ),
    );
    if (newName == null || newName.isEmpty || newName == initialName) return;
    await onConfirm(newName);
  }

  Future<void> _promptMoveFile(VaultFileEntry file, VaultIndex index) async {
    final targetId = await showDialog<Object?>(
      context: context,
      builder: (ctx) => SimpleDialog(
        title: Text('Déplacer "${file.name}" vers'),
        children: [
          SimpleDialogOption(
            onPressed: () => Navigator.of(ctx).pop(_RootSentinel.instance),
            child: const ListTile(
              leading: Icon(Icons.home_outlined),
              title: Text('Mon Coffre (racine)'),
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Supprimer définitivement ?'),
        content: Text('"$label" sera supprimé du coffre chiffré et du cloud.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Annuler'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: Theme.of(ctx).colorScheme.error,
              foregroundColor: Theme.of(ctx).colorScheme.onError,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Supprimer'),
          ),
        ],
      ),
    );
    if (confirmed == true) {
      await onDelete();
    }
  }

  Future<void> _downloadAndSaveFile(VaultFileEntry file) async {
    final bytes = await widget.controller.downloadFileBytes(file);
    try {
      final savePath = await FilePicker.platform.saveFile(
        dialogTitle: 'Enregistrer le fichier déchiffré',
        fileName: file.name,
      );
      if (savePath != null) {
        await File(savePath).writeAsBytes(bytes, flush: true);
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Téléchargé et déchiffré : ${file.name}')),
          );
        }
      }
    } finally {
      bytes.fillRange(0, bytes.length, 0);
    }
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
    showModalBottomSheet<void>(
      context: context,
      builder: (ctx) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            ListTile(
              leading: const Icon(Icons.upload_file_rounded),
              title: const Text('Importer des fichiers'),
              onTap: () {
                Navigator.of(ctx).pop();
                _pickAndUploadFiles();
              },
            ),
            ListTile(
              leading: const Icon(Icons.create_new_folder_outlined),
              title: const Text('Nouveau dossier'),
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
    final index = widget.controller.currentIndex;
    if (index == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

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
                  _buildTopBar(context, showTitle: false),
                  if (widget.controller.activeTransfer != null)
                    _TransferProgressBanner(
                      progress: widget.controller.activeTransfer!,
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
            ),
          Expanded(child: mainContent),
        ],
      ),
      floatingActionButton: _selectedNavIndex == 0
          ? FloatingActionButton.extended(
              onPressed: _showMobileAddSheet,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Nouveau'),
            )
          : null,
      bottomNavigationBar: NavigationBar(
        selectedIndex: _selectedNavIndex,
        onDestinationSelected: (idx) => setState(() => _selectedNavIndex = idx),
        destinations: const [
          NavigationDestination(
            icon: Icon(Icons.folder_outlined),
            selectedIcon: Icon(Icons.folder_rounded),
            label: 'Mon Coffre',
          ),
          NavigationDestination(
            icon: Icon(Icons.schedule_outlined),
            selectedIcon: Icon(Icons.schedule_rounded),
            label: 'Récents',
          ),
          NavigationDestination(
            icon: Icon(Icons.settings_outlined),
            selectedIcon: Icon(Icons.settings_rounded),
            label: 'Paramètres',
          ),
        ],
      ),
    );
  }

  Widget _buildDesktopSidebar(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return SizedBox(
      width: 248,
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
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
                    'ZKVdrive',
                    style: theme.textTheme.titleLarge?.copyWith(
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),

              FilledButton.icon(
                key: const Key('desktop_upload_button'),
                onPressed: _pickAndUploadFiles,
                icon: const Icon(Icons.upload_file_rounded),
                label: const Text('Importer'),
                style: FilledButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 14),
                ),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                key: const Key('desktop_new_folder_button'),
                onPressed: _promptCreateFolder,
                icon: const Icon(Icons.create_new_folder_outlined),
                label: const Text('Nouveau dossier'),
                style: OutlinedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(vertical: 12),
                ),
              ),
              const SizedBox(height: 20),

              _SidebarNavTile(
                icon: Icons.folder_rounded,
                label: 'Mon Coffre',
                selected: _selectedNavIndex == 0,
                onTap: () => setState(() => _selectedNavIndex = 0),
              ),
              _SidebarNavTile(
                icon: Icons.schedule_rounded,
                label: 'Récents',
                selected: _selectedNavIndex == 1,
                onTap: () => setState(() => _selectedNavIndex = 1),
              ),
              _SidebarNavTile(
                icon: Icons.settings_rounded,
                label: 'Paramètres',
                selected: _selectedNavIndex == 2,
                onTap: () => setState(() => _selectedNavIndex = 2),
              ),

              const Spacer(),
              const Divider(),
              ListTile(
                dense: true,
                leading: const Icon(Icons.lock_outline_rounded),
                title: const Text('Verrouiller'),
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
                onTap: () => widget.controller.lockVault(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  PreferredSizeWidget _buildMobileAppBar(BuildContext context) {
    return AppBar(
      title: const Text('ZKVdrive'),
      actions: [
        IconButton(
          tooltip: 'Synchroniser',
          onPressed: widget.controller.isBusy
              ? null
              : () => widget.controller.syncIndex(),
          icon: const Icon(Icons.sync_rounded),
        ),
        IconButton(
          tooltip: 'Verrouiller',
          onPressed: () => widget.controller.lockVault(),
          icon: const Icon(Icons.lock_outline_rounded),
        ),
      ],
    );
  }

  Widget _buildTopBar(BuildContext context, {required bool showTitle}) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 14, 20, 10),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              key: const Key('explorer_search_field'),
              controller: _searchController,
              onChanged: (val) => setState(() => _searchQuery = val.trim()),
              decoration: InputDecoration(
                hintText: 'Rechercher dans le coffre (recherche 100 % locale)...',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _searchQuery.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.clear_rounded),
                        onPressed: () {
                          _searchController.clear();
                          setState(() => _searchQuery = '');
                        },
                      )
                    : null,
                contentPadding: const EdgeInsets.symmetric(vertical: 10),
              ),
            ),
          ),
          const SizedBox(width: 12),
          FilledButton.tonalIcon(
            key: const Key('explorer_sync_button'),
            onPressed: widget.controller.isBusy
                ? null
                : () async {
                    await widget.controller.syncIndex();
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text('Coffre synchronisé avec le cloud.'),
                          duration: Duration(seconds: 2),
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
            label: const Text('Synchroniser'),
          ),
        ],
      ),
    );
  }

  Widget _buildDriveView(BuildContext context, VaultIndex index) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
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
      visibleFiles = [...index.files]
        ..sort((a, b) => b.modifiedAt.compareTo(a.modifiedAt));
    } else {
      visibleFolders = index.folders
          .where((f) => f.parentId == _currentFolderId)
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
      visibleFiles = index.files
          .where((f) => f.folderId == _currentFolderId)
          .toList()
        ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));
    }

    final breadcrumbs = _buildBreadcrumbs(index);

    final driveContent = Stack(
      children: [
          Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              // Mobile search bar
              if (!_isDesktopLayout) _buildTopBar(context, showTitle: false),

              // Breadcrumbs (Fil d'Ariane)
              if (_selectedNavIndex == 0 && query.isEmpty)
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 20,
                    vertical: 6,
                  ),
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      children: [
                        ActionChip(
                          avatar: const Icon(Icons.home_outlined, size: 16),
                          label: const Text('Mon Coffre'),
                          onPressed: () =>
                              setState(() => _currentFolderId = null),
                        ),
                        for (final crumb in breadcrumbs) ...[
                          const Padding(
                            padding: EdgeInsets.symmetric(horizontal: 4),
                            child: Icon(Icons.chevron_right_rounded, size: 18),
                          ),
                          ActionChip(
                            label: Text(crumb.name),
                            onPressed: () =>
                                setState(() => _currentFolderId = crumb.id),
                          ),
                        ],
                      ],
                    ),
                  ),
                ),

              // File & Folder List
              Expanded(
                child: visibleFolders.isEmpty && visibleFiles.isEmpty
                    ? _buildEmptyState(context, isSearch: query.isNotEmpty)
                    : ListView(
                        padding: const EdgeInsets.fromLTRB(16, 4, 16, 88),
                        children: [
                          for (final folder in visibleFolders)
                            Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(
                                  Icons.folder_rounded,
                                  color: scheme.primary,
                                  size: 32,
                                ),
                                title: Text(
                                  folder.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                subtitle: Text(
                                  'Dossier • ${_formatDate(folder.modifiedAt)}',
                                ),
                                onTap: () => setState(() {
                                  _searchQuery = '';
                                  _searchController.clear();
                                  _selectedNavIndex = 0;
                                  _currentFolderId = folder.id;
                                }),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (action) {
                                    if (action == 'rename') {
                                      _promptRename(
                                        initialName: folder.name,
                                        onConfirm: (n) => widget.controller
                                            .renameFolder(
                                          folderId: folder.id,
                                          newName: n,
                                        ),
                                      );
                                    } else if (action == 'delete') {
                                      _confirmDelete(
                                        label: folder.name,
                                        onDelete: () => widget.controller
                                            .deleteFolder(folder.id),
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Renommer'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Supprimer'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          for (final file in visibleFiles)
                            Card(
                              margin: const EdgeInsets.only(bottom: 8),
                              child: ListTile(
                                leading: Icon(
                                  _iconForFile(file),
                                  color: scheme.secondary,
                                  size: 30,
                                ),
                                title: Text(
                                  file.name,
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w500,
                                  ),
                                ),
                                subtitle: Text(
                                  '${_formatBytes(file.size)} • ${_formatDate(file.modifiedAt)}',
                                ),
                                onTap: () => _openViewer(file),
                                trailing: PopupMenuButton<String>(
                                  onSelected: (action) {
                                    if (action == 'preview') {
                                      _openViewer(file);
                                    } else if (action == 'download') {
                                      _downloadAndSaveFile(file);
                                    } else if (action == 'rename') {
                                      _promptRename(
                                        initialName: file.name,
                                        onConfirm: (n) =>
                                            widget.controller.renameFile(
                                          fileId: file.id,
                                          newName: n,
                                        ),
                                      );
                                    } else if (action == 'move') {
                                      _promptMoveFile(file, index);
                                    } else if (action == 'delete') {
                                      _confirmDelete(
                                        label: file.name,
                                        onDelete: () => widget.controller
                                            .deleteFile(file.id),
                                      );
                                    }
                                  },
                                  itemBuilder: (_) => const [
                                    PopupMenuItem(
                                      value: 'preview',
                                      child: Text('Aperçu sécurisé'),
                                    ),
                                    PopupMenuItem(
                                      value: 'download',
                                      child: Text('Télécharger'),
                                    ),
                                    PopupMenuItem(
                                      value: 'rename',
                                      child: Text('Renommer'),
                                    ),
                                    PopupMenuItem(
                                      value: 'move',
                                      child: Text('Déplacer'),
                                    ),
                                    PopupMenuItem(
                                      value: 'delete',
                                      child: Text('Supprimer'),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                        ],
                      ),
              ),
            ],
          ),

          // Desktop Drag & Drop Overlay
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
                        'Déposez vos fichiers pour les chiffrer et les envoyer',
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

    if (!widget.enableDesktopDrop || !_isDesktopLayout) {
      return driveContent;
    }

    return DropTarget(
      acceptedKinds: const {DropItemKind.file},
      onEnter: (_) => setState(() => _isDragging = true),
      onLeave: () => setState(() => _isDragging = false),
      onDrop: _handleDroppedFiles,
      child: driveContent,
    );
  }

  Widget _buildEmptyState(BuildContext context, {required bool isSearch}) {
    final scheme = Theme.of(context).colorScheme;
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
                  ? 'Aucun résultat pour "$_searchQuery"'
                  : 'Ce dossier est vide',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            const SizedBox(height: 6),
            Text(
              isSearch
                  ? 'La recherche s\'effectue localement sur votre index déchiffré.'
                  : 'Glissez-déposez des fichiers ici ou cliquez sur Importer.',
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

  String _formatBytes(int bytes) {
    if (bytes < 1024) return '$bytes o';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} Ko';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} Mo';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} Go';
  }

  String _formatDate(DateTime dt) {
    final local = dt.toLocal();
    final d = local.day.toString().padLeft(2, '0');
    final m = local.month.toString().padLeft(2, '0');
    final h = local.hour.toString().padLeft(2, '0');
    final min = local.minute.toString().padLeft(2, '0');
    return '$d/$m/${local.year} $h:$min';
  }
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10)),
      leading: Icon(icon),
      title: Text(label),
      onTap: onTap,
    );
  }
}

class _TransferProgressBanner extends StatelessWidget {
  const _TransferProgressBanner({required this.progress});

  final TransferProgress progress;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final percent = (progress.fraction * 100).round();
    final label = progress.isUpload
        ? 'Chiffrement & envoi de ${progress.fileName} ($percent %)'
        : 'Téléchargement & déchiffrement de ${progress.fileName} ($percent %)';

    return Container(
      color: scheme.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                progress.isUpload
                    ? Icons.lock_clock_outlined
                    : Icons.downloading_rounded,
                size: 16,
                color: scheme.primary,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  label,
                  overflow: TextOverflow.ellipsis,
                  style: Theme.of(context).textTheme.labelMedium,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          LinearProgressIndicator(value: progress.fraction),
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
    this.hintText,
    this.initialValue = '',
    this.fieldKey,
    this.confirmKey,
  });

  final String title;
  final String labelText;
  final String confirmLabel;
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
          child: const Text('Annuler'),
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
