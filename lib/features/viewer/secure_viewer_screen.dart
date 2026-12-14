import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';

/// Integrated zero-knowledge secure file previewer.
///
/// Decrypts the file on the fly into memory (or an ephemeral [SecureTempCache]
/// file for PDF inspection) and automatically zeros memory + wipes temporary
/// files on close or vault lock.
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
    // Zero decrypted bytes in RAM immediately when closing the viewer.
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
    final bytes = _decryptedBytes;
    if (bytes == null) return;
    final savePath = await FilePicker.platform.saveFile(
      dialogTitle: 'Enregistrer le fichier déchiffré',
      fileName: widget.file.name,
    );
    if (savePath == null) return;
    await File(savePath).writeAsBytes(bytes, flush: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Fichier enregistré : ${widget.file.name}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.file.name, overflow: TextOverflow.ellipsis),
            Text(
              'Aperçu déchiffré en mémoire • Effacé à la fermeture',
              style: Theme.of(context).textTheme.labelSmall?.copyWith(
                    color: scheme.onSurfaceVariant,
                  ),
            ),
          ],
        ),
        actions: [
          if (_decryptedBytes != null)
            IconButton(
              tooltip: 'Enregistrer une copie déchiffrée',
              onPressed: _saveDecryptedCopy,
              icon: const Icon(Icons.download_rounded),
            ),
        ],
      ),
      body: _buildBody(context),
    );
  }

  Widget _buildBody(BuildContext context) {
    if (_loading) {
      return const Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircularProgressIndicator(),
            SizedBox(height: 16),
            Text('Déchiffrement sécurisé en cours...'),
          ],
        ),
      );
    }

    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Impossible de déchiffrer l\'aperçu :\n$_error',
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
          child: Image.memory(
            bytes,
            errorBuilder: (_, _, _) => const Text('Image corrompue ou format non supporté.'),
          ),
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
      return _buildPdfPreview(context, bytes);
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
                  'Aperçu intégré non disponible pour ce type (${widget.file.mimeType}). '
                  'Le fichier a été déchiffré et vérifié avec succès (${bytes.length} octets).',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _saveDecryptedCopy,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Enregistrer sur l\'appareil'),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildPdfPreview(BuildContext context, Uint8List bytes) {
    final header = bytes.length >= 5
        ? latin1.decode(bytes.sublist(0, 5), allowInvalid: true)
        : '';
    final isValidPdfHeader = header.startsWith('%PDF-');
    final rawLatin1 = latin1.decode(bytes, allowInvalid: true);
    final pageCount = RegExp(r'/Type\s*/Page\b').allMatches(rawLatin1).length;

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
                  isValidPdfHeader
                      ? 'Document PDF vérifié • ${pageCount > 0 ? '$pageCount page(s) détectée(s)' : 'PDF valide'} • ${bytes.length} octets'
                      : 'Fichier PDF déchiffré (${bytes.length} octets)',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodyMedium?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 12),
                Text(
                  'Un cache temporaire chiffré-à-la-volée a été isolé et sera '
                  'automatiquement écrasé par des zéros et supprimé dès la fermeture.',
                  textAlign: TextAlign.center,
                  style: Theme.of(context).textTheme.bodySmall?.copyWith(
                        color: Theme.of(context).colorScheme.onSurfaceVariant,
                      ),
                ),
                const SizedBox(height: 20),
                FilledButton.icon(
                  onPressed: _saveDecryptedCopy,
                  icon: const Icon(Icons.download_rounded),
                  label: const Text('Exporter le PDF déchiffré'),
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
