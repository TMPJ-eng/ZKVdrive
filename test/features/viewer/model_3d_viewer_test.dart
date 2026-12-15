import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter_test/flutter_test.dart';
import 'package:zkvdrive/features/viewer/model_3d_viewer.dart';

void main() {
  group('ParsedMesh3D (.stl & .obj)', () {
    test('parses binary STL accurately and computes bounding box', () {
      // 80-byte header + 4-byte triangle count (1) + 50-byte triangle
      final bytes = Uint8List(84 + 50);
      final bd = ByteData.sublistView(bytes);
      bd.setUint32(80, 1, Endian.little);
      // Normal = (0,0,1)
      bd.setFloat32(84 + 8, 1.0, Endian.little);
      // Vertex 0: (0, 0, 0)
      // Vertex 1: (10, 0, 0)
      bd.setFloat32(84 + 24, 10.0, Endian.little);
      // Vertex 2: (0, 20, 5)
      bd.setFloat32(84 + 36 + 4, 20.0, Endian.little);
      bd.setFloat32(84 + 36 + 8, 5.0, Endian.little);

      final mesh = ParsedMesh3D.parseStl(bytes);
      expect(mesh.originalTriangleCount, equals(1));
      expect(mesh.renderedTriangleCount, equals(1));
      expect(mesh.sizeX, closeTo(10.0, 1e-4));
      expect(mesh.sizeY, closeTo(20.0, 1e-4));
      expect(mesh.sizeZ, closeTo(5.0, 1e-4));
    });

    test('parses ASCII STL accurately', () {
      const asciiStl = '''
solid demo
  facet normal 0 0 1
    outer loop
      vertex 0 0 0
      vertex 4 0 0
      vertex 0 4 2
    endloop
  endfacet
endsolid demo
''';
      final mesh = ParsedMesh3D.parseStl(Uint8List.fromList(utf8.encode(asciiStl)));
      expect(mesh.originalTriangleCount, equals(1));
      expect(mesh.sizeX, closeTo(4.0, 1e-4));
      expect(mesh.sizeY, closeTo(4.0, 1e-4));
      expect(mesh.sizeZ, closeTo(2.0, 1e-4));
    });

    test('parses Wavefront OBJ quads via fan triangulation', () {
      const obj = '''
v 0 0 0
v 10 0 0
v 10 10 0
v 0 10 0
f 1 2 3 4
''';
      final mesh = ParsedMesh3D.parseObj(Uint8List.fromList(utf8.encode(obj)));
      expect(mesh.originalTriangleCount, equals(2));
      expect(mesh.sizeX, closeTo(10.0, 1e-4));
      expect(mesh.sizeY, closeTo(10.0, 1e-4));
    });
  });
}
