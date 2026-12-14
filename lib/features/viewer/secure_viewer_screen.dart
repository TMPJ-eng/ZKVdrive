import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import '../../l10n/app_localizations.dart';

/// Integrated zero-knowledge secure file previewer.
class SecureViewerScreen extends StatefulWidget {
  const SecureViewerScreen({
    super.key,
    required this.controller,
    required this.file,
  });

  final VaultAppController controller;
  final VaultFileEntry file;

  @override
  State<SecureViewerScreen> createState() => _SecureViewerScreenState();
}

class _SecureViewerScreenState extends State<SecureViewerScreen> {
  Uint8List? _decryptedBytes;
  File? _ephemeralPdfFile;
  String? _error;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    Future.microtask(_loadAndDecrypt);
  }

  @override
  void dispose() {
    final bytes = _decryptedBytes;
    if (bytes != null) {
      bytes.fillRange(0, bytes.length, 0);
      _decryptedBytes = null;
    }
    final tempFile = _ephemeralPdfFile;
    if (tempFile != null) {
      widget.controller.tempCache.wipeFile(tempFile);
      _ephemeralPdfFile = null;
    }
    super.dispose();
  }

  Future<void> _loadAndDecrypt() async {
    try {
      final bytes = await widget.controller.downloadFileBytes(widget.file);
      File? pdfTemp;
      if (_isPdf(widget.file)) {
        pdfTemp = await widget.controller.tempCache.writeEphemeral(
          widget.file.name,
          bytes,
        );
      }
      if (!mounted) {
        bytes.fillRange(0, bytes.length, 0);
        if (pdfTemp != null) {
          await widget.controller.tempCache.wipeFile(pdfTemp);
        }
        return;
      }
      setState(() {
        _decryptedBytes = bytes;
        _ephemeralPdfFile = pdfTemp;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _saveDecryptedCopy() async {
    final l10n = AppLocalizations.of(context);
    final bytes = _decryptedBytes;
    if (bytes == null) return;
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: l10n.saveDecryptedTitle,
      fileName: widget.file.name,
    );
    if (savePath == null) return;
    await File(savePath).writeAsBytes(bytes, flush: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(l10n.downloadedSnackbar(widget.file.name))),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final l10n = AppLocalizations.of(context);

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.file.name, overflow: TextOverflow.ellipsis),
            Text(
              l10n.viewerSubtitle,
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          if (_decryptedBytes != null)
            IconButton(
              tooltip: l10n.actionDownload,
              onPressed: _saveDecryptedCopy,
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    final l10n = AppLocalizations.of(context);

    if (_loading) {
      return Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text(l10n.viewerDecrypting),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            l10n.viewerError(_error!),
            textAlign: TextAlign.center,
            style: TextStyle(color: Theme.of(context).colorScheme.error),
          ),
        ),
      );
    }

    final bytes = _decryptedBytes!;
    if (_isImage(widget.file)) {
      return Center(
        child: InteractiveViewer(
          minScale: 0.5,
          maxScale: 5.0,
          child: Image.memory(bytes),
        ),
      );
    }

    if (_isText(widget.file)) {
      final content = utf8.decode(bytes, allowMalformed: true);
      return SingleChildScrollView(
        padding: const EdgeInsets.all(20),
        child: SelectableText(
          content,
          key: const Key('viewer_text_content'),
          style: const TextStyle(
            fontFamily: 'monospace',
            fontSize: 13.5,
            height: 1.5,
          ),
        ),
      );
    }

    if (_isPdf(widget.file)) {
      return Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 480),
          child: Card(
            margin: const EdgeInsets.all(24),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Icon(
                    Icons.picture_as_pdf_rounded,
                    size: 56,
                    color: Theme.of(context).colorScheme.error,
                  ),
                  const SizedBox(height: 14),
                  Text(
                    widget.file.name,
                    style: Theme.of(context).textTheme.titleLarge,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: 8),
                  Text(
                    l10n.viewerPdfVerified(bytes.length),
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 12),
                  Text(
                    l10n.viewerPdfTempNote,
                    textAlign: TextAlign.center,
                    style: Theme.of(context).textTheme.bodySmall?.copyWith(
                          color: Theme.of(context).colorScheme.onSurfaceVariant,
                        ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    onPressed: _saveDecryptedCopy,
                    icon: const Icon(Icons.download_rounded),
                    label: Text(l10n.viewerExportPdf),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    }

    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 420),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.insert_drive_file_outlined, size: 52),
                const SizedBox(height: 12),
                Text(
                  widget.file.name,
                  style: Theme.of(context).textTheme.titleMedium,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  l10n.viewerNoPreview(widget.file.mimeType, bytes.length),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saveDecryptedCopy,
                  icon: const Icon(Icons.download_rounded),
                  label: Text(l10n.viewerSaveToDevice),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  bool _isImage(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return f.mimeType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp');
  }

  bool _isPdf(VaultFileEntry f) =>
      f.mimeType == 'application/pdf' || f.name.toLowerCase().endsWith('.pdf');

  bool _isText(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return f.mimeType.startsWith('text/') ||
        f.mimeType == 'application/json' ||
        lower.endsWith('.txt') ||
        lower.endsWith('.md') ||
        lower.endsWith('.json') ||
        lower.endsWith('.yaml') ||
        lower.endsWith('.yml') ||
        lower.endsWith('.csv') ||
        lower.endsWith('.xml') ||
        lower.endsWith('.dart') ||
        lower.endsWith('.log');
  }
}
