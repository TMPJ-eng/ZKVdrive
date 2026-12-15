import 'dart:convert';
import 'dart:math' as math;
import 'dart:typed_data';

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';

/// Parsed 3D triangle mesh (normalized around origin) for in-memory preview of
/// `.stl` (binary & ASCII) and `.obj` files.
class ParsedMesh3D {
  const ParsedMesh3D({
    required this.triangles,
    required this.originalTriangleCount,
    required this.sizeX,
    required this.sizeY,
    required this.sizeZ,
  });

  /// Flattened `[ax, ay, az, bx, by, bz, cx, cy, cz, ...]` normalized to fit
  /// within a unit sphere (`radius <= 1.0`).
  final Float32List triangles;
  final int originalTriangleCount;
  final double sizeX;
  final double sizeY;
  final double sizeZ;

  int get renderedTriangleCount => triangles.length ~/ 9;

  /// Parses a binary or ASCII `.stl` byte buffer into a [ParsedMesh3D].
  static ParsedMesh3D parseStl(Uint8List bytes, {int maxTriangles = 24000}) {
    if (bytes.length >= 84) {
      final bd = ByteData.sublistView(bytes);
      final triCount = bd.getUint32(80, Endian.little);
      final expectedBinaryLen = 84 + triCount * 50;
      if (triCount > 0 &&
          expectedBinaryLen <= bytes.length &&
          (bytes.length - expectedBinaryLen) <= 64) {
        return _parseBinaryStl(bd, triCount, maxTriangles: maxTriangles);
      }
    }
    return _parseAsciiStl(bytes, maxTriangles: maxTriangles);
  }

  static ParsedMesh3D _parseBinaryStl(
    ByteData bd,
    int triCount, {
    required int maxTriangles,
  }) {
    final stride = triCount > maxTriangles ? (triCount / maxTriangles).ceil() : 1;
    final outCount = (triCount + stride - 1) ~/ stride;
    final raw = Float32List(outCount * 9);

    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    var minZ = double.infinity, maxZ = double.negativeInfinity;

    var writeIdx = 0;
    for (var i = 0; i < triCount; i += stride) {
      final base = 84 + i * 50 + 12; // skip 12-byte normal
      for (var v = 0; v < 3; v++) {
        final vOff = base + v * 12;
        final x = bd.getFloat32(vOff, Endian.little);
        final y = bd.getFloat32(vOff + 4, Endian.little);
        final z = bd.getFloat32(vOff + 8, Endian.little);
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (z < minZ) minZ = z;
        if (z > maxZ) maxZ = z;
        raw[writeIdx++] = x;
        raw[writeIdx++] = y;
        raw[writeIdx++] = z;
      }
    }

    return _normalize(
      raw.sublist(0, writeIdx),
      originalTriangleCount: triCount,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      minZ: minZ,
      maxZ: maxZ,
    );
  }

  static ParsedMesh3D _parseAsciiStl(
    Uint8List bytes, {
    required int maxTriangles,
  }) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final vertexRegex = RegExp(
      r'vertex\s+([-+]?\d*\.?\d+(?:[eE][-+]?\d+)?)\s+([-+]?\d*\.?\d+(?:[eE][-+]?\d+)?)\s+([-+]?\d*\.?\d+(?:[eE][-+]?\d+)?)',
    );
    final coords = <double>[];
    for (final m in vertexRegex.allMatches(text)) {
      coords.add(double.parse(m.group(1)!));
      coords.add(double.parse(m.group(2)!));
      coords.add(double.parse(m.group(3)!));
    }
    final triCount = coords.length ~/ 9;
    if (triCount == 0) {
      throw const FormatException('No valid 3D triangles found in STL file.');
    }

    final stride = triCount > maxTriangles ? (triCount / maxTriangles).ceil() : 1;
    final out = <double>[];
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    var minZ = double.infinity, maxZ = double.negativeInfinity;

    for (var t = 0; t < triCount; t += stride) {
      final base = t * 9;
      for (var k = 0; k < 9; k += 3) {
        final x = coords[base + k];
        final y = coords[base + k + 1];
        final z = coords[base + k + 2];
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (z < minZ) minZ = z;
        if (z > maxZ) maxZ = z;
        out..add(x)..add(y)..add(z);
      }
    }

    return _normalize(
      Float32List.fromList(out),
      originalTriangleCount: triCount,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      minZ: minZ,
      maxZ: maxZ,
    );
  }

  /// Parses a Wavefront `.obj` text file into a [ParsedMesh3D].
  static ParsedMesh3D parseObj(Uint8List bytes, {int maxTriangles = 24000}) {
    final text = utf8.decode(bytes, allowMalformed: true);
    final vertices = <double>[];
    final faceIndices = <int>[];

    for (final rawLine in text.split('\n')) {
      final line = rawLine.trim();
      if (line.startsWith('v ')) {
        final parts = line.split(RegExp(r'\s+'));
        if (parts.length >= 4) {
          final x = double.tryParse(parts[1]);
          final y = double.tryParse(parts[2]);
          final z = double.tryParse(parts[3]);
          if (x != null && y != null && z != null) {
            vertices..add(x)..add(y)..add(z);
          }
        }
      } else if (line.startsWith('f ')) {
        final parts = line.split(RegExp(r'\s+')).skip(1).toList();
        final vCount = vertices.length ~/ 3;
        final poly = <int>[];
        for (final token in parts) {
          final idxStr = token.split('/').first;
          final rawIdx = int.tryParse(idxStr);
          if (rawIdx == null || rawIdx == 0) continue;
          final resolved = rawIdx > 0 ? rawIdx - 1 : vCount + rawIdx;
          if (resolved >= 0 && resolved < vCount) {
            poly.add(resolved);
          }
        }
        // Fan triangulation for triangles, quads, and polygons.
        for (var i = 1; i + 1 < poly.length; i++) {
          faceIndices..add(poly[0])..add(poly[i])..add(poly[i + 1]);
        }
      }
    }

    final triCount = faceIndices.length ~/ 3;
    if (triCount == 0) {
      throw const FormatException('No valid 3D faces found in OBJ file.');
    }

    final stride = triCount > maxTriangles ? (triCount / maxTriangles).ceil() : 1;
    final out = <double>[];
    var minX = double.infinity, maxX = double.negativeInfinity;
    var minY = double.infinity, maxY = double.negativeInfinity;
    var minZ = double.infinity, maxZ = double.negativeInfinity;

    for (var t = 0; t < triCount; t += stride) {
      for (var k = 0; k < 3; k++) {
        final vi = faceIndices[t * 3 + k] * 3;
        final x = vertices[vi];
        final y = vertices[vi + 1];
        final z = vertices[vi + 2];
        if (x < minX) minX = x;
        if (x > maxX) maxX = x;
        if (y < minY) minY = y;
        if (y > maxY) maxY = y;
        if (z < minZ) minZ = z;
        if (z > maxZ) maxZ = z;
        out..add(x)..add(y)..add(z);
      }
    }

    return _normalize(
      Float32List.fromList(out),
      originalTriangleCount: triCount,
      minX: minX,
      maxX: maxX,
      minY: minY,
      maxY: maxY,
      minZ: minZ,
      maxZ: maxZ,
    );
  }

  static ParsedMesh3D _normalize(
    Float32List raw, {
    required int originalTriangleCount,
    required double minX,
    required double maxX,
    required double minY,
    required double maxY,
    required double minZ,
    required double maxZ,
  }) {
    final sx = (maxX - minX).abs();
    final sy = (maxY - minY).abs();
    final sz = (maxZ - minZ).abs();
    final cx = (minX + maxX) / 2.0;
    final cy = (minY + maxY) / 2.0;
    final cz = (minZ + maxZ) / 2.0;
    final maxExtent = math.max(sx, math.max(sy, sz));
    final invScale = maxExtent > 1e-9 ? 2.0 / maxExtent : 1.0;

    for (var i = 0; i < raw.length; i += 3) {
      raw[i] = (raw[i] - cx) * invScale;
      raw[i + 1] = (raw[i + 1] - cy) * invScale;
      raw[i + 2] = (raw[i + 2] - cz) * invScale;
    }

    return ParsedMesh3D(
      triangles: raw,
      originalTriangleCount: originalTriangleCount,
      sizeX: sx,
      sizeY: sy,
      sizeZ: sz,
    );
  }
}

/// Pure-Dart interactive 3D viewer for `.stl` and `.obj` files decrypted in RAM.
class Model3DViewer extends StatefulWidget {
  const Model3DViewer({
    super.key,
    required this.bytes,
    required this.isObj,
  });

  final Uint8List bytes;
  final bool isObj;

  @override
  State<Model3DViewer> createState() => _Model3DViewerState();
}

class _Model3DViewerState extends State<Model3DViewer> {
  ParsedMesh3D? _mesh;
  String? _parseError;
  double _rotX = -0.55;
  double _rotY = 0.65;
  double _zoom = 1.0;
  bool _wireframe = false;

  @override
  void initState() {
    super.initState();
    try {
      _mesh = widget.isObj
          ? ParsedMesh3D.parseObj(widget.bytes)
          : ParsedMesh3D.parseStl(widget.bytes);
    } catch (e) {
      _parseError = e.toString();
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    if (_parseError != null || _mesh == null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Text(
            'Impossible de lire le modèle 3D : ${_parseError ?? ''}',
            textAlign: TextAlign.center,
            style: TextStyle(color: scheme.error),
          ),
        ),
      );
    }

    final mesh = _mesh!;
    return Stack(
      children: [
        Listener(
          onPointerSignal: (event) {
            if (event is PointerScrollEvent) {
              setState(() {
                final delta = event.scrollDelta.dy > 0 ? 0.9 : 1.1;
                _zoom = (_zoom * delta).clamp(0.3, 5.0);
              });
            }
          },
          child: GestureDetector(
            onScaleUpdate: (details) {
              setState(() {
                _rotY += details.focalPointDelta.dx * 0.012;
                _rotX += details.focalPointDelta.dy * 0.012;
                if (details.scale != 1.0) {
                  _zoom = (_zoom * (1 + (details.scale - 1) * 0.15))
                      .clamp(0.3, 5.0);
                }
              });
            },
            child: CustomPaint(
              painter: _Mesh3DPainter(
                mesh: mesh,
                rotX: _rotX,
                rotY: _rotY,
                zoom: _zoom,
                wireframe: _wireframe,
                baseColor: scheme.primary,
                wireColor: scheme.onSurface,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        // Model stats overlay (triangles + dimensions)
        Positioned(
          top: 12,
          left: 12,
          child: Card(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.9),
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Text(
                '${mesh.originalTriangleCount} triangles  •  '
                '${mesh.sizeX.toStringAsFixed(1)} × '
                '${mesh.sizeY.toStringAsFixed(1)} × '
                '${mesh.sizeZ.toStringAsFixed(1)}',
                style: Theme.of(context).textTheme.labelMedium,
              ),
            ),
          ),
        ),
        // Interactive controls (wireframe, zoom, reset)
        Positioned(
          bottom: 16,
          right: 16,
          child: Card(
            color: scheme.surfaceContainerHighest.withValues(alpha: 0.92),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                IconButton(
                  tooltip: _wireframe ? 'Rendu plein' : 'Fil de fer',
                  onPressed: () => setState(() => _wireframe = !_wireframe),
                  icon: Icon(
                    _wireframe
                        ? Icons.view_in_ar_rounded
                        : Icons.grid_4x4_rounded,
                  ),
                ),
                IconButton(
                  tooltip: 'Zoom -',
                  onPressed: () =>
                      setState(() => _zoom = (_zoom * 0.8).clamp(0.3, 5.0)),
                  icon: const Icon(Icons.zoom_out_rounded),
                ),
                IconButton(
                  tooltip: 'Zoom +',
                  onPressed: () =>
                      setState(() => _zoom = (_zoom * 1.25).clamp(0.3, 5.0)),
                  icon: const Icon(Icons.zoom_in_rounded),
                ),
                IconButton(
                  tooltip: 'Réinitialiser la vue',
                  onPressed: () => setState(() {
                    _rotX = -0.55;
                    _rotY = 0.65;
                    _zoom = 1.0;
                  }),
                  icon: const Icon(Icons.refresh_rounded),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class _ProjectedTri {
  _ProjectedTri(
    this.ax,
    this.ay,
    this.bx,
    this.by,
    this.cx,
    this.cy,
    this.depth,
    this.shade,
  );
  final double ax, ay, bx, by, cx, cy, depth, shade;
}

class _Mesh3DPainter extends CustomPainter {
  _Mesh3DPainter({
    required this.mesh,
    required this.rotX,
    required this.rotY,
    required this.zoom,
    required this.wireframe,
    required this.baseColor,
    required this.wireColor,
  });

  final ParsedMesh3D mesh;
  final double rotX;
  final double rotY;
  final double zoom;
  final bool wireframe;
  final Color baseColor;
  final Color wireColor;

  @override
  void paint(Canvas canvas, Size size) {
    final cx = size.width / 2;
    final cy = size.height / 2;
    final scale = math.min(size.width, size.height) * 0.36 * zoom;

    final cosX = math.cos(rotX), sinX = math.sin(rotX);
    final cosY = math.cos(rotY), sinY = math.sin(rotY);

    final tris = mesh.triangles;
    final count = tris.length ~/ 9;
    final projected = <_ProjectedTri>[];

    for (var i = 0; i < count; i++) {
      final base = i * 9;

      // Rotate all 3 vertices (Y then X)
      final x0 = tris[base], y0 = tris[base + 1], z0 = tris[base + 2];
      final rx0 = x0 * cosY + z0 * sinY;
      final rz0 = -x0 * sinY + z0 * cosY;
      final ry0 = y0 * cosX - rz0 * sinX;
      final fz0 = y0 * sinX + rz0 * cosX;

      final x1 = tris[base + 3], y1 = tris[base + 4], z1 = tris[base + 5];
      final rx1 = x1 * cosY + z1 * sinY;
      final rz1 = -x1 * sinY + z1 * cosY;
      final ry1 = y1 * cosX - rz1 * sinX;
      final fz1 = y1 * sinX + rz1 * cosX;

      final x2 = tris[base + 6], y2 = tris[base + 7], z2 = tris[base + 8];
      final rx2 = x2 * cosY + z2 * sinY;
      final rz2 = -x2 * sinY + z2 * cosY;
      final ry2 = y2 * cosX - rz2 * sinX;
      final fz2 = y2 * sinX + rz2 * cosX;

      // Face normal for Lambert lighting
      final ux = rx1 - rx0, uy = ry1 - ry0, uz = fz1 - fz0;
      final vx = rx2 - rx0, vy = ry2 - ry0, vz = fz2 - fz0;
      final nx = uy * vz - uz * vy;
      final ny = uz * vx - ux * vz;
      final nz = ux * vy - uy * vx;
      final nLen = math.sqrt(nx * nx + ny * ny + nz * nz);
      final light = nLen > 1e-9
          ? ((nx * 0.35 + ny * -0.45 + nz * 0.82).abs() / nLen)
          : 0.5;
      final shade = 0.25 + 0.75 * light;

      const camDist = 4.2;
      final p0 = camDist / (camDist - fz0).clamp(0.5, 20.0);
      final p1 = camDist / (camDist - fz1).clamp(0.5, 20.0);
      final p2 = camDist / (camDist - fz2).clamp(0.5, 20.0);

      projected.add(
        _ProjectedTri(
          cx + rx0 * p0 * scale,
          cy - ry0 * p0 * scale,
          cx + rx1 * p1 * scale,
          cy - ry1 * p1 * scale,
          cx + rx2 * p2 * scale,
          cy - ry2 * p2 * scale,
          (fz0 + fz1 + fz2) / 3.0,
          shade,
        ),
      );
    }

    projected.sort((a, b) => a.depth.compareTo(b.depth));

    if (wireframe) {
      final stroke = Paint()
        ..color = wireColor.withValues(alpha: 0.7)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.8;
      for (final t in projected) {
        final path = Path()
          ..moveTo(t.ax, t.ay)
          ..lineTo(t.bx, t.by)
          ..lineTo(t.cx, t.cy)
          ..close();
        canvas.drawPath(path, stroke);
      }
    } else {
      final fill = Paint()..style = PaintingStyle.fill;
      final r = (baseColor.r * 255.0).round();
      final g = (baseColor.g * 255.0).round();
      final b = (baseColor.b * 255.0).round();
      for (final t in projected) {
        fill.color = Color.fromARGB(
          255,
          (r * t.shade).round().clamp(0, 255),
          (g * t.shade).round().clamp(0, 255),
          (b * t.shade).round().clamp(0, 255),
        );
        final path = Path()
          ..moveTo(t.ax, t.ay)
          ..lineTo(t.bx, t.by)
          ..lineTo(t.cx, t.cy)
          ..close();
        canvas.drawPath(path, fill);
      }
    }
  }

  @override
  bool shouldRepaint(covariant _Mesh3DPainter old) =>
      old.rotX != rotX ||
      old.rotY != rotY ||
      old.zoom != zoom ||
      old.wireframe != wireframe ||
      old.mesh != mesh;
}
