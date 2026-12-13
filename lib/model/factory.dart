// Factories for new layers. They only provide sensible starting values.

import 'package:flutter/material.dart';

import '../engine/presets.dart';
import 'project.dart';

Layer newTextLayer({String text = 'Your text', double size = 72, String font = 'Poppins', List<Color>? colors}) => Layer(
      name: 'Text',
      type: LayerType.text,
      width: 620,
      height: 140,
      text: TextData(text: text, size: size, font: font, colors: colors),
      clips: [AnimClip(effect: 'slideUp', start: 0.2, duration: 0.9, easing: 'easeOutBack')],
    );

Layer newImageLayer(String assetId) => Layer(
      name: 'Image',
      type: LayerType.image,
      width: 420,
      height: 420,
      image: ImageData(assetId: assetId),
      clips: [AnimClip(effect: 'zoomIn', start: 0.1, duration: 0.8, easing: 'easeOutCubic')],
    );

Layer newShapeLayer(String kind, {String? svg}) {
  const nice = {
    'heart': [Color(0xFFFF2E63), Color(0xFFFF7AA2)],
    'star': [Color(0xFFFFD36F), Color(0xFFFFA63B)],
    'flower': [Color(0xFFFF8FC0)],
    'rose': [Color(0xFFE0234E)],
    'butterfly': [Color(0xFF7B5CFF), Color(0xFF3FD0FF)],
    'cake': [Color(0xFFF58AB0)],
    'crown': [Color(0xFFFFC93C), Color(0xFFFFE89A)],
    'balloon': [Color(0xFFFF4F8B)],
    'moon': [Color(0xFFFFE9A8)],
    'sparkle': [Color(0xFFFFF3B0)],
    'cloud': [Color(0xFFF2F6FF)],
    'gift': [Color(0xFF7B5CFF)],
    'petal': [Color(0xFFFF8FC0)],
    'leaf': [Color(0xFF3FAE5A)],
    'music': [Color(0xFF3FD0FF)],
  };
  final accent = switch (kind) {
    'flower' => const Color(0xFFFFC93C),
    'butterfly' => const Color(0xFFFFD36F),
    'cake' => const Color(0xFFFFF4E6),
    'crown' => const Color(0xFFE0234E),
    'gift' => const Color(0xFFFFC93C),
    'balloon' => const Color(0x66FFFFFF),
    _ => const Color(0xFF2E9B4F),
  };
  return Layer(
    name: kind == 'svg' ? 'SVG' : '${kind[0].toUpperCase()}${kind.substring(1)}',
    type: LayerType.shape,
    width: 300,
    height: 300,
    shape: ShapeData(kind: kind, fill: List.of(nice[kind] ?? const [Color(0xFFFF4F8B), Color(0xFF7B5CFF)]), accent: accent, svg: svg ?? '', sides: kind == 'flower' ? 6 : 5),
    clips: [AnimClip(effect: 'pop', start: 0.1, duration: 0.7, easing: 'easeOutBack')],
  );
}

/// Shapes with a built-in looping animation.
Layer newDecoration(String kind) {
  final l = newShapeLayer(kind);
  final loop = switch (kind) {
    'heart' => 'heartbeat',
    'flower' || 'sparkle' => 'spin',
    'butterfly' => 'float',
    'balloon' => 'float',
    'rose' => 'swing',
    'star' => 'pulse',
    _ => 'float',
  };
  l.clips = [
    AnimClip(effect: 'bloom', start: 0.1, duration: 1.0, easing: 'easeOutBack'),
    AnimClip(effect: loop, start: 1.1, duration: loop == 'spin' ? 8 : 2.2, easing: 'linear', loop: true, intensity: loop == 'spin' ? 1 : 1),
  ];
  l.name = '${l.name} (animated)';
  return l;
}

Layer newObject3D(String mesh) => Layer(
      name: '3D ${mesh[0].toUpperCase()}${mesh.substring(1)}',
      type: LayerType.object3d,
      width: 320,
      height: 320,
      obj3d: Object3DData(mesh: mesh, mode: mesh == 'knot' ? 'glow' : 'solid'),
      clips: [AnimClip(effect: 'zoomIn', start: 0, duration: 0.8, easing: 'easeOutBack')],
    );

Layer newParticleLayer(String preset, {required double w, required double h}) {
  final p = particlePresets.firstWhere((e) => e.id == preset, orElse: () => particlePresets.first);
  return Layer(
    name: '${p.label} particles',
    type: LayerType.particles,
    width: w,
    height: h,
    particles: p.build(),
  );
}

/// Particles that assemble into a target, e.g. a name, heart or rose.
Layer newMorphLayer(MorphTarget target, {required double w, required double h, String label = 'Particle morph'}) {
  final cfg = ParticleConfig(
    sprites: ['glow'],
    count: 2600,
    size: 6,
    sizeVar: 0.4,
    glow: 0.5,
    speed: 25,
    turbulence: 0.5,
    colors: [const Color(0xFFFF6FA8), const Color(0xFFFFD36F), const Color(0xFFFFFFFF)],
    morphs: [
      MorphStep(time: 0.8, duration: 2.6, transition: 'assemble', target: target, useTargetColors: target.kind == 'image'),
    ],
  );
  if (target.kind == 'image') {
    cfg
      ..sprites = ['circle']
      ..count = 5000
      ..size = 4
      ..glow = 0.1
      ..additive = false;
  }
  return Layer(name: label, type: LayerType.particles, width: w * 0.86, height: h * 0.6, particles: cfg);
}

Layer newRevealLayer() => Layer(
      name: 'Swipe to reveal',
      type: LayerType.reveal,
      width: 560,
      height: 300,
      reveal: RevealData(),
      clips: [AnimClip(effect: 'pop', start: 0.2, duration: 0.7, easing: 'easeOutBack')],
    );

Layer newEnvelopeLayer() => Layer(
      name: 'Envelope',
      type: LayerType.envelope,
      width: 460,
      height: 520,
      envelope: EnvelopeData(),
      clips: [AnimClip(effect: 'drop', start: 0.1, duration: 1.1, easing: 'bounceOut')],
    );

Layer newCandlesLayer() => Layer(
      name: 'Birthday cake',
      type: LayerType.candles,
      width: 520,
      height: 520,
      candles: CandleData(),
      clips: [AnimClip(effect: 'zoomIn', start: 0.1, duration: 0.9, easing: 'easeOutBack')],
    );
