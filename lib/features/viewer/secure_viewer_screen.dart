import 'dart:convert';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:file_picker/file_picker.dart';
import 'package:material_ui/material_ui.dart';
import 'package:pdfrx/pdfrx.dart';

import '../../app/vault_app_controller.dart';
import '../../core/vault/vault.dart';
import '../../l10n/app_localizations.dart';
import 'model_3d_viewer.dart';

/// Integrated zero-knowledge secure file previewer.
///
/// All previews are decrypted strictly in RAM and zeroed immediately on screen
/// disposal or vault lock (no plaintext preview files are written to disk).
///
/// Supported formats:
/// - **PDF** (`.pdf`) via native in-memory `pdfrx` (`PdfViewer.data`)
/// - **3D Models** (`.stl` binary/ASCII, `.obj`) via pure-Dart [Model3DViewer]
/// - **Images** (`.png`, `.jpg`, `.jpeg`, `.gif`, `.webp`, `.bmp`, `.ico`)
///   with zoom & 90° rotation
/// - **Spreadsheets** (`.csv`, `.tsv`) as scrollable tables
/// - **Office documents** (`.docx`, `.odt`) via in-memory XML text extraction
/// - **Archives** (`.zip`, `.tar`, `.tar.gz`, `.tgz`, `.3mf`) via in-memory
///   archive inspector
/// - **JSON / Markdown / Code / G-Code / Logs / UTF-8 text**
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
  String? _error;
  bool _loading = true;
  int _imageQuarterTurns = 0;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onControllerChanged);
    Future.microtask(_loadAndDecrypt);
  }

  void _onControllerChanged() {
    if (widget.controller.stage != AppStage.unlocked && mounted) {
      _wipeDecryptedBytes();
      Navigator.of(context).maybePop();
    }
  }

  void _wipeDecryptedBytes() {
    final bytes = _decryptedBytes;
    if (bytes != null) {
      bytes.fillRange(0, bytes.length, 0);
      _decryptedBytes = null;
    }
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onControllerChanged);
    _wipeDecryptedBytes();
    super.dispose();
  }

  Future<void> _loadAndDecrypt() async {
    try {
      final bytes = await widget.controller.downloadFileBytes(widget.file);
      if (!mounted || widget.controller.stage != AppStage.unlocked) {
        bytes.fillRange(0, bytes.length, 0);
        return;
      }
      setState(() {
        _decryptedBytes = bytes;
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
    final savedUri = await FilePicker.saveFile(
      dialogTitle: l10n.saveDecryptedTitle,
      fileName: widget.file.name,
      bytes: bytes,
      mimeType: widget.file.mimeType,
    );
    if (savedUri == null || !mounted) return;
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
          if (_decryptedBytes != null && _isImage(widget.file))
            IconButton(
              tooltip: 'Pivoter 90°',
              onPressed: () =>
                  setState(() => _imageQuarterTurns = (_imageQuarterTurns + 1) % 4),
              icon: const Icon(Icons.rotate_right_rounded),
            ),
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

    // 1. Images (zoom + 90° rotation)
    if (_isImage(widget.file)) {
      return Center(
        child: InteractiveViewer(
          minScale: 0.3,
          maxScale: 6.0,
          child: RotatedBox(
            quarterTurns: _imageQuarterTurns,
            child: Image.memory(bytes),
          ),
        ),
      );
    }

    // 2. Native in-memory PDF viewer (pdfrx — zero temp files on disk)
    if (_isPdf(widget.file)) {
      return PdfViewer.data(
        bytes,
        sourceName: widget.file.name,
      );
    }

    // 3. Interactive 3D Models (.stl binary/ASCII & .obj)
    if (_is3dModel(widget.file)) {
      return Model3DViewer(
        bytes: bytes,
        isObj: widget.file.name.toLowerCase().endsWith('.obj'),
      );
    }

    // 4. CSV / TSV tables
    if (_isDelimitedTable(widget.file)) {
      return _buildTablePreview(context, bytes);
    }

    // 5. Office documents (.docx / .odt) — in-memory XML text extraction
    if (_isOfficeDoc(widget.file)) {
      return _buildOfficeDocPreview(context, bytes);
    }

    // 6. Archives (.zip, .tar, .tar.gz, .tgz, .3mf) — in-memory content browser
    if (_isArchive(widget.file)) {
      return _buildArchivePreview(context, bytes);
    }

    // 7. JSON (pretty-printed), Markdown, Code, G-Code, Logs, or valid UTF-8 text
    if (_isText(widget.file) || _looksLikeUtf8Text(bytes)) {
      return _buildTextPreview(bytes);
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

  Widget _buildTextPreview(Uint8List bytes) {
    var content = utf8.decode(bytes, allowMalformed: true);
    if (widget.file.name.toLowerCase().endsWith('.json')) {
      try {
        final decoded = jsonDecode(content);
        content = const JsonEncoder.withIndent('  ').convert(decoded);
      } catch (_) {}
    }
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

  Widget _buildTablePreview(BuildContext context, Uint8List bytes) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final isTsv = widget.file.name.toLowerCase().endsWith('.tsv');
    final delimiter = isTsv ? '\t' : ',';
    final lines = text
        .split(RegExp(r'\r?\n'))
        .where((l) => l.trim().isNotEmpty)
        .take(501)
        .toList();
    if (lines.isEmpty) {
      return const Center(child: Text('Fichier vide'));
    }

    final rows = lines.map((l) => _splitCsvLine(l, delimiter)).toList();
    final colCount = rows.fold<int>(
      0,
      (maxC, r) => r.length > maxC ? r.length : maxC,
    );
    if (colCount == 0) return _buildTextPreview(bytes);

    final headers = List<String>.generate(
      colCount,
      (i) => i < rows.first.length ? rows.first[i] : 'Col ${i + 1}',
    );
    final dataRows = rows.skip(1).toList();

    return Scrollbar(
      child: SingleChildScrollView(
        scrollDirection: Axis.vertical,
        child: SingleChildScrollView(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.all(16),
          child: DataTable(
            columns: [
              for (final h in headers)
                DataColumn(
                  label: Text(
                    h,
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
            ],
            rows: [
              for (final r in dataRows)
                DataRow(
                  cells: [
                    for (var i = 0; i < colCount; i++)
                      DataCell(
                        SelectableText(i < r.length ? r[i] : ''),
                      ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }

  List<String> _splitCsvLine(String line, String delimiter) {
    if (delimiter == '\t') return line.split('\t');
    final cells = <String>[];
    final buf = StringBuffer();
    var inQuotes = false;
    for (var i = 0; i < line.length; i++) {
      final ch = line[i];
      if (ch == '"') {
        if (inQuotes && i + 1 < line.length && line[i + 1] == '"') {
          buf.write('"');
          i++;
        } else {
          inQuotes = !inQuotes;
        }
      } else if (ch == delimiter && !inQuotes) {
        cells.add(buf.toString().trim());
        buf.clear();
      } else {
        buf.write(ch);
      }
    }
    cells.add(buf.toString().trim());
    return cells;
  }

  Widget _buildOfficeDocPreview(BuildContext context, Uint8List bytes) {
    try {
      final archive = ZipDecoder().decodeBytes(bytes);
      final isOdt = widget.file.name.toLowerCase().endsWith('.odt');
      final targetPath = isOdt ? 'content.xml' : 'word/document.xml';
      final xmlFile = archive.findFile(targetPath);
      if (xmlFile == null) {
        return _buildArchivePreview(context, bytes);
      }
      final xmlContent = utf8.decode(
        xmlFile.content as List<int>,
        allowMalformed: true,
      );
      // Extract clean readable paragraphs from DOCX (<w:p>) or ODT (<text:p>).
      final paraBreak = isOdt
          ? RegExp(r'</text:p>|</text:h>', caseSensitive: false)
          : RegExp(r'</w:p>', caseSensitive: false);
      final plain = xmlContent
          .replaceAll(paraBreak, '\n\n')
          .replaceAll(RegExp(r'<[^>]+>'), '')
          .replaceAll('&amp;', '&')
          .replaceAll('&lt;', '<')
          .replaceAll('&gt;', '>')
          .replaceAll('&quot;', '"')
          .replaceAll('&apos;', "'")
          .replaceAll(RegExp(r'\n{3,}'), '\n\n')
          .trim();

      return SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 760),
            child: SelectableText(
              plain.isEmpty ? '(Document sans texte)' : plain,
              style: Theme.of(context).textTheme.bodyLarge?.copyWith(
                    height: 1.6,
                  ),
            ),
          ),
        ),
      );
    } catch (_) {
      return _buildArchivePreview(context, bytes);
    }
  }

  Widget _buildArchivePreview(BuildContext context, Uint8List bytes) {
    final lower = widget.file.name.toLowerCase();
    try {
      final Archive archive;
      if (lower.endsWith('.tar.gz') || lower.endsWith('.tgz')) {
        final tarBytes = GZipDecoder().decodeBytes(bytes);
        archive = TarDecoder().decodeBytes(tarBytes);
      } else if (lower.endsWith('.tar')) {
        archive = TarDecoder().decodeBytes(bytes);
      } else {
        archive = ZipDecoder().decodeBytes(bytes);
      }

      final entries = archive.files.toList()
        ..sort((a, b) => a.name.compareTo(b.name));
      final totalUncompressed = entries.fold<int>(
        0,
        (sum, e) => sum + (e.isFile ? e.size : 0),
      );

      return Column(
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 12),
            color: Theme.of(context).colorScheme.surfaceContainerHighest,
            child: Text(
              '${entries.length} élément(s) dans l\'archive  •  '
              'Taille décompressée : ${_formatSize(totalUncompressed)}',
              style: Theme.of(context).textTheme.labelMedium?.copyWith(
                    fontWeight: FontWeight.w600,
                  ),
            ),
          ),
          Expanded(
            child: ListView.separated(
              itemCount: entries.length,
              separatorBuilder: (_, _) => const Divider(height: 1),
              itemBuilder: (ctx, i) {
                final entry = entries[i];
                return ListTile(
                  dense: true,
                  leading: Icon(
                    entry.isFile
                        ? Icons.insert_drive_file_outlined
                        : Icons.folder_outlined,
                    size: 20,
                  ),
                  title: Text(
                    entry.name,
                    style: const TextStyle(fontFamily: 'monospace', fontSize: 13),
                  ),
                  trailing: entry.isFile
                      ? Text(
                          _formatSize(entry.size),
                          style: Theme.of(ctx).textTheme.bodySmall,
                        )
                      : null,
                );
              },
            ),
          ),
        ],
      );
    } catch (e) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text('Impossible de lire l\'archive : $e'),
        ),
      );
    }
  }

  String _formatSize(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).toStringAsFixed(1)} KB';
    if (bytes < 1024 * 1024 * 1024) {
      return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
    }
    return '${(bytes / (1024 * 1024 * 1024)).toStringAsFixed(2)} GB';
  }

  bool _isImage(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return f.mimeType.startsWith('image/') ||
        lower.endsWith('.png') ||
        lower.endsWith('.jpg') ||
        lower.endsWith('.jpeg') ||
        lower.endsWith('.gif') ||
        lower.endsWith('.webp') ||
        lower.endsWith('.bmp') ||
        lower.endsWith('.ico');
  }

  bool _isPdf(VaultFileEntry f) =>
      f.mimeType == 'application/pdf' || f.name.toLowerCase().endsWith('.pdf');

  bool _is3dModel(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return lower.endsWith('.stl') || lower.endsWith('.obj');
  }

  bool _isDelimitedTable(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return lower.endsWith('.csv') || lower.endsWith('.tsv');
  }

  bool _isOfficeDoc(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return lower.endsWith('.docx') || lower.endsWith('.odt');
  }

  bool _isArchive(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    return lower.endsWith('.zip') ||
        lower.endsWith('.tar') ||
        lower.endsWith('.tar.gz') ||
        lower.endsWith('.tgz') ||
        lower.endsWith('.3mf');
  }

  bool _isText(VaultFileEntry f) {
    final lower = f.name.toLowerCase();
    const exts = [
      '.txt', '.md', '.markdown', '.json', '.yaml', '.yml', '.xml', '.svg',
      '.html', '.htm', '.css', '.js', '.ts', '.tsx', '.jsx', '.dart', '.py',
      '.c', '.cpp', '.cc', '.h', '.hpp', '.rs', '.go', '.java', '.kt', '.swift',
      '.sh', '.bash', '.zsh', '.sql', '.ini', '.toml', '.conf', '.cfg', '.log',
      '.gcode', '.nc', '.env', '.gitignore', '.dockerfile',
    ];
    return f.mimeType.startsWith('text/') ||
        f.mimeType == 'application/json' ||
        exts.any(lower.endsWith);
  }

  /// Heuristic fallback: if an unknown file is <= 2 MiB and contains no NUL
  /// bytes and decodes as valid UTF-8, display it as plain text.
  bool _looksLikeUtf8Text(Uint8List bytes) {
    if (bytes.isEmpty || bytes.length > 2 * 1024 * 1024) return false;
    final sampleLen = bytes.length < 4096 ? bytes.length : 4096;
    for (var i = 0; i < sampleLen; i++) {
      if (bytes[i] == 0) return false;
    }
    try {
      utf8.decode(bytes.sublist(0, sampleLen));
      return true;
    } catch (_) {
      return false;
    }
  }
}
