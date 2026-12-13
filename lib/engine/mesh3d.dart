// Lightweight real-time 3D renderer for objects on the canvas: procedural
// meshes, flat shading with painter's-algorithm depth sorting, wireframe,
// point-cloud and glow render modes.

import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../model/project.dart';

const meshKinds = <(String, String)>[
  ('cube', 'Cube'),
  ('sphere', 'Sphere'),
  ('torus', 'Torus'),
  ('pyramid', 'Pyramid'),
  ('cylinder', 'Cylinder'),
  ('gem', 'Gem'),
  ('heart', '3D Heart'),
  ('star', '3D Star'),
  ('knot', 'Torus knot'),
  ('ring', 'Ring'),
];

const meshModes = ['solid', 'wire', 'points', 'glow'];

class Mesh {
  final List<double> v; // xyz
  final List<List<int>> faces;
  late final List<(int, int)> edges = _edges();
  Mesh(this.v, this.faces);

  int get vertexCount => v.length ~/ 3;

  List<(int, int)> _edges() {
    final set = <int>{};
    final out = <(int, int)>[];
    for (final f in faces) {
      for (var i = 0; i < f.length; i++) {
        final a = f[i], b = f[(i + 1) % f.length];
        final k = a < b ? a * 100000 + b : b * 100000 + a;
        if (set.add(k)) out.add((a, b));
      }
    }
    return out;
  }
}

final Map<String, Mesh> _meshCache = {};

Mesh meshFor(String kind) => _meshCache.putIfAbsent(kind, () => _build(kind));

Mesh _grid(int nu, int nv, (double, double, double) Function(double u, double v) f, {bool wrapV = true}) {
  final v = <double>[];
  final faces = <List<int>>[];
  final rows = wrapV ? nv : nv + 1;
  for (var i = 0; i < nu; i++) {
    for (var j = 0; j < rows; j++) {
      final p = f(i / nu, j / nv);
      v.addAll([p.$1, p.$2, p.$3]);
    }
  }
  int idx(int i, int j) => (i % nu) * rows + (wrapV ? j % nv : j);
  for (var i = 0; i < nu; i++) {
    for (var j = 0; j < nv; j++) {
      faces.add([idx(i, j), idx(i + 1, j), idx(i + 1, j + 1), idx(i, j + 1)]);
    }
  }
  return Mesh(v, faces);
}

Mesh _extrude(List<Offset> outline, double depth) {
  // outline in -1..1, counter-clockwise; fan triangulation from centroid.
  final n = outline.length;
  final v = <double>[];
  var cx = 0.0, cy = 0.0;
  for (final p in outline) {
    cx += p.dx;
    cy += p.dy;
  }
  cx /= n;
  cy /= n;
  for (final z in [-depth, depth]) {
    for (final p in outline) {
      v.addAll([p.dx, p.dy, z]);
    }
    v.addAll([cx, cy, z]);
  }
  final faces = <List<int>>[];
  final back = 0, front = n + 1;
  for (var i = 0; i < n; i++) {
    final j = (i + 1) % n;
    faces.add([back + j, back + i, back + n]);
    faces.add([front + i, front + j, front + n]);
    faces.add([back + i, back + j, front + j, front + i]);
  }
  return Mesh(v, faces);
}

Mesh _build(String kind) {
  const pi = math.pi;
  switch (kind) {
    case 'sphere':
      return _grid(24, 14, (u, v) {
        final th = u * 2 * pi, ph = v * pi;
        return (math.sin(ph) * math.cos(th), -math.cos(ph), math.sin(ph) * math.sin(th));
      }, wrapV: false);
    case 'torus':
      return _grid(28, 14, (u, v) {
        final a = u * 2 * pi, b = v * 2 * pi;
        return ((0.7 + 0.3 * math.cos(b)) * math.cos(a), 0.3 * math.sin(b), (0.7 + 0.3 * math.cos(b)) * math.sin(a));
      });
    case 'ring':
      return _grid(40, 6, (u, v) {
        final a = u * 2 * pi, b = v * 2 * pi;
        return ((0.85 + 0.1 * math.cos(b)) * math.cos(a), 0.1 * math.sin(b), (0.85 + 0.1 * math.cos(b)) * math.sin(a));
      });
    case 'knot':
      // (2,3) torus knot tube.
      (double, double, double) curve(double t) {
        final r = 0.55 + 0.22 * math.cos(3 * t);
        return (r * math.cos(2 * t), 0.22 * math.sin(3 * t), r * math.sin(2 * t));
      }
      return _grid(140, 8, (u, v) {
        final t = u * 2 * pi;
        final p = curve(t), q = curve(t + 0.01);
        var tx = q.$1 - p.$1, ty = q.$2 - p.$2, tz = q.$3 - p.$3;
        final tl = math.sqrt(tx * tx + ty * ty + tz * tz);
        tx /= tl;
        ty /= tl;
        tz /= tl;
        // Normal from cross(tangent, up), binormal from cross(t, n).
        var nx = ty * 0 - tz * 1, ny = tz * 0 - tx * 0, nz = tx * 1 - ty * 0;
        final nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-6;
        nx /= nl;
        ny /= nl;
        nz /= nl;
        final bx = ty * nz - tz * ny, by = tz * nx - tx * nz, bz = tx * ny - ty * nx;
        final a = v * 2 * pi;
        const r = 0.12;
        return (
          p.$1 + r * (math.cos(a) * nx + math.sin(a) * bx),
          p.$2 + r * (math.cos(a) * ny + math.sin(a) * by),
          p.$3 + r * (math.cos(a) * nz + math.sin(a) * bz),
        );
      });
    case 'cylinder':
      final m = _grid(24, 1, (u, v) {
        final a = u * 2 * pi;
        return (0.6 * math.cos(a), v * 1.6 - 0.8, 0.6 * math.sin(a));
      }, wrapV: false);
      final base = m.vertexCount;
      final v = List<double>.of(m.v)..addAll([0, -0.8, 0, 0, 0.8, 0]);
      final faces = List<List<int>>.of(m.faces);
      for (var i = 0; i < 24; i++) {
        final j = (i + 1) % 24;
        faces.add([i * 2, j * 2, base]);
        faces.add([j * 2 + 1, i * 2 + 1, base + 1]);
      }
      return Mesh(v, faces);
    case 'pyramid':
      return Mesh([0, -0.9, 0, -0.8, 0.6, -0.8, 0.8, 0.6, -0.8, 0.8, 0.6, 0.8, -0.8, 0.6, 0.8], [
        [0, 2, 1],
        [0, 3, 2],
        [0, 4, 3],
        [0, 1, 4],
        [1, 2, 3, 4],
      ]);
    case 'gem':
      final v = <double>[0, -0.95, 0, 0, 0.95, 0];
      const n = 8;
      for (var i = 0; i < n; i++) {
        final a = i * 2 * pi / n;
        v.addAll([0.7 * math.cos(a), -0.15, 0.7 * math.sin(a)]);
      }
      final faces = <List<int>>[];
      for (var i = 0; i < n; i++) {
        final a = 2 + i, b = 2 + (i + 1) % n;
        faces.add([0, b, a]);
        faces.add([1, a, b]);
      }
      return Mesh(v, faces);
    case 'heart':
      final pts = <Offset>[];
      for (var i = 0; i < 48; i++) {
        final t = i / 48 * 2 * pi;
        final x = 16 * math.pow(math.sin(t), 3) / 17;
        final y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t)) / 17;
        pts.add(Offset(x.toDouble(), y + 0.15));
      }
      return _extrude(pts, 0.28);
    case 'star':
      final pts = <Offset>[];
      for (var i = 0; i < 10; i++) {
        final r = i.isEven ? 1.0 : 0.45;
        final a = -pi / 2 + i * pi / 5;
        pts.add(Offset(r * math.cos(a), r * math.sin(a)));
      }
      return _extrude(pts, 0.22);
    default: // cube
      return Mesh([
        -0.7, -0.7, -0.7, 0.7, -0.7, -0.7, 0.7, 0.7, -0.7, -0.7, 0.7, -0.7, //
        -0.7, -0.7, 0.7, 0.7, -0.7, 0.7, 0.7, 0.7, 0.7, -0.7, 0.7, 0.7,
      ], [
        [0, 1, 2, 3],
        [5, 4, 7, 6],
        [4, 0, 3, 7],
        [1, 5, 6, 2],
        [4, 5, 1, 0],
        [3, 2, 6, 7],
      ]);
  }
}

void paintMesh(Canvas canvas, Size size, Object3DData d, double t) {
  final mesh = meshFor(d.mesh);
  final deg = math.pi / 180;
  final ax = (d.tiltX + d.spinX * t) * deg, ay = (d.tiltY + d.spinY * t) * deg, az = d.spinZ * t * deg;
  final cxa = math.cos(ax), sxa = math.sin(ax), cya = math.cos(ay), sya = math.sin(ay);
  final cza = math.cos(az), sza = math.sin(az);
  final n = mesh.vertexCount;
  final px = List<double>.filled(n, 0), py = List<double>.filled(n, 0), pz = List<double>.filled(n, 0);
  final sx = List<double>.filled(n, 0), sy = List<double>.filled(n, 0);
  final scale = size.shortestSide * 0.45;
  const cam = 3.4;
  final c = size.center(Offset.zero);
  for (var i = 0; i < n; i++) {
    var x = mesh.v[i * 3], y = mesh.v[i * 3 + 1], z = mesh.v[i * 3 + 2];
    // Z, then X, then Y rotation.
    var x1 = x * cza - y * sza, y1 = x * sza + y * cza;
    x = x1;
    y = y1;
    y1 = y * cxa - z * sxa;
    var z1 = y * sxa + z * cxa;
    y = y1;
    z = z1;
    x1 = x * cya + z * sya;
    z1 = -x * sya + z * cya;
    x = x1;
    z = z1;
    px[i] = x;
    py[i] = y;
    pz[i] = z;
    final p = cam / (cam + z);
    sx[i] = c.dx + x * p * scale;
    sy[i] = c.dy + y * p * scale;
  }

  final hsl = HSLColor.fromColor(d.color);
  if (d.mode == 'solid') {
    final order = <(double, int)>[];
    for (var f = 0; f < mesh.faces.length; f++) {
      final face = mesh.faces[f];
      var z = 0.0;
      for (final i in face) {
        z += pz[i];
      }
      order.add((z / face.length, f));
    }
    order.sort((a, b) => b.$1.compareTo(a.$1));
    const lx = -0.4, ly = -0.6, lz = -0.7;
    final ll = math.sqrt(lx * lx + ly * ly + lz * lz);
    final paint = Paint()..isAntiAlias = true;
    for (final (_, f) in order) {
      final face = mesh.faces[f];
      final a = face[0], b = face[1], cc = face[2];
      final ux = px[b] - px[a], uy = py[b] - py[a], uz = pz[b] - pz[a];
      final vx = px[cc] - px[a], vy = py[cc] - py[a], vz = pz[cc] - pz[a];
      var nx = uy * vz - uz * vy, ny = uz * vx - ux * vz, nz = ux * vy - uy * vx;
      final nl = math.sqrt(nx * nx + ny * ny + nz * nz) + 1e-9;
      nx /= nl;
      ny /= nl;
      nz /= nl;
      final facing = nz < 0 ? 1.0 : -1.0; // treat both sides (double-sided)
      final dot = facing * (nx * lx + ny * ly + nz * lz) / ll;
      final light = (0.3 + 0.7 * dot.clamp(0.0, 1.0) * d.light).clamp(0.0, 1.0);
      final shade = hsl.withLightness((hsl.lightness * (0.35 + light * 0.9)).clamp(0.0, 0.95)).toColor();
      final path = Path()..moveTo(sx[face[0]], sy[face[0]]);
      for (var k = 1; k < face.length; k++) {
        path.lineTo(sx[face[k]], sy[face[k]]);
      }
      path.close();
      paint
        ..color = shade
        ..style = PaintingStyle.fill;
      canvas.drawPath(path, paint);
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = 0.6;
      canvas.drawPath(path, paint);
    }
    return;
  }
  if (d.mode == 'wire' || d.mode == 'glow') {
    final glow = d.mode == 'glow';
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = glow ? 1.6 : 1.4;
    final path = Path();
    for (final (a, b) in mesh.edges) {
      path.moveTo(sx[a], sy[a]);
      path.lineTo(sx[b], sy[b]);
    }
    if (glow) {
      canvas.drawPath(
          path,
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = 6
            ..color = d.color2.withValues(alpha: 0.5)
            ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 6)
            ..blendMode = BlendMode.plus);
    }
    canvas.drawPath(path, paint..color = glow ? Colors.white.withValues(alpha: 0.9) : d.color);
  }
  if (d.mode == 'points' || d.mode == 'glow') {
    final paint = Paint();
    for (var i = 0; i < n; i++) {
      final depth = (1.2 - pz[i]) / 2.4;
      paint.color = Color.lerp(d.color, d.color2, depth.clamp(0.0, 1.0))!;
      canvas.drawCircle(Offset(sx[i], sy[i]), 1.5 + 2.5 * depth.clamp(0.0, 1.0), paint);
    }
  }
}

/// Small helper used by 2D shapes painter for glow halos.
Paint glowPaint(Color c, double radius) => Paint()
  ..color = c
  ..maskFilter = MaskFilter.blur(BlurStyle.normal, radius);

