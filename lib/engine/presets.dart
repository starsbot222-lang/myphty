// Starting points only — every value remains fully editable afterwards.

import 'package:flutter/material.dart';

import '../model/project.dart';

class ParticlePreset {
  final String id;
  final String label;
  final IconData icon;
  final ParticleConfig Function() build;
  const ParticlePreset(this.id, this.label, this.icon, this.build);
}

const _pinks = [Color(0xFFFF4F8B), Color(0xFFFF9EC4), Color(0xFFFFD1E3)];
const _warm = [Color(0xFFFFE6A8), Color(0xFFFFC46B), Color(0xFFFFF4D6)];
const _party = [
  Color(0xFFFF4F8B),
  Color(0xFFFFD36F),
  Color(0xFF3FD0FF),
  Color(0xFF7B5CFF),
  Color(0xFF4FE3A1),
];

final particlePresets = <ParticlePreset>[
  ParticlePreset('glow', 'Glowing', Icons.blur_on, () => ParticleConfig(sprites: ['glow'], size: 16, glow: 0.6, speed: 22, turbulence: 0.4, count: 500)),
  ParticlePreset('pixel', 'Pixel', Icons.grid_4x4, () => ParticleConfig(sprites: ['pixel'], size: 7, glow: 0, speed: 26, additive: false, twinkle: 0.3, colors: [const Color(0xFF7CF5FF), const Color(0xFFFF6BD6), const Color(0xFFFFF36B)])),
  ParticlePreset('floating', 'Floating', Icons.bubble_chart, () => ParticleConfig(sprites: ['circle'], size: 8, speed: 22, emitter: 'bottom', spread: 50, turbulence: 0.7, lifetime: 10, glow: 0.4)),
  ParticlePreset('dust', 'Dust', Icons.grain, () => ParticleConfig(sprites: ['glow'], size: 4, count: 1400, speed: 7, turbulence: 0.15, opacity: 0.7, twinkle: 0.4, colors: _warm, glow: 0.2)),
  ParticlePreset('star', 'Stars', Icons.star, () => ParticleConfig(sprites: ['star'], size: 12, count: 300, speed: 5, twinkle: 0.85, rotationSpeed: 20, glow: 0.5, colors: [Colors.white, const Color(0xFFFFF3B0)])),
  ParticlePreset('heart', 'Hearts', Icons.favorite, () => ParticleConfig(sprites: ['heart'], size: 22, count: 160, speed: 45, emitter: 'bottom', spread: 40, turbulence: 0.5, rotationSpeed: 20, lifetime: 9, colors: _pinks, glow: 0.3)),
  ParticlePreset('flower', 'Flowers', Icons.local_florist, () => ParticleConfig(sprites: ['flower'], size: 24, count: 90, speed: 35, emitter: 'top', direction: 90, spread: 30, rotationSpeed: 60, turbulence: 0.5, lifetime: 14, colors: [const Color(0xFFFF8FC0), const Color(0xFFFFFFFF), const Color(0xFFFFC2E0)], additive: false, glow: 0)),
  ParticlePreset('firefly', 'Fireflies', Icons.lightbulb, () => ParticleConfig(sprites: ['firefly'], size: 14, count: 140, speed: 14, turbulence: 1.1, twinkle: 0.9, glow: 0.9, colors: [const Color(0xFFE8FF6B), const Color(0xFFFFE36B)], lifetime: 12)),
  ParticlePreset('sparkle', 'Sparkles', Icons.auto_awesome, () => ParticleConfig(sprites: ['sparkle'], size: 16, count: 220, speed: 10, twinkle: 1, rotationSpeed: 90, glow: 0.7, colors: [Colors.white, const Color(0xFFFFF3B0), const Color(0xFFB3E5FF)])),
  ParticlePreset('smoke', 'Smoke', Icons.cloud, () => ParticleConfig(sprites: ['smoke'], size: 110, count: 110, speed: 30, emitter: 'bottom', spread: 30, turbulence: 0.8, sizeOverLife: 'grow', opacity: 0.4, additive: false, glow: 0, lifetime: 8, colors: [const Color(0xFFB8B8C8), const Color(0xFFDADAE8)])),
  ParticlePreset('liquid', 'Liquid', Icons.water_drop, () => ParticleConfig(sprites: ['droplet'], size: 14, count: 260, speed: 40, emitter: 'top', direction: 90, spread: 10, gravity: 520, bounce: 0.45, additive: false, glow: 0.2, lifetime: 4, colors: [const Color(0xFF3FD0FF), const Color(0xFF7BE0FF), const Color(0xFF2A7BFF)])),
  ParticlePreset('geometric', 'Geometric', Icons.change_history, () => ParticleConfig(sprites: ['triangle', 'hexagon', 'ring', 'diamond', 'square'], size: 18, count: 200, speed: 20, rotationSpeed: 60, glow: 0.2, additive: false, colors: _party)),
  ParticlePreset('3d', '3D spheres', Icons.public, () => ParticleConfig(sprites: ['sphere'], size: 14, count: 700, speed: 10, depth: 0.8, spin3d: 20, tilt3d: 15, glow: 0, additive: false, colors: [const Color(0xFF8F7BFF), const Color(0xFFFF6FA8), const Color(0xFF6FE3FF)])),
  ParticlePreset('cubes3d', '3D cubes', Icons.view_in_ar, () => ParticleConfig(sprites: ['cube'], size: 16, count: 300, speed: 12, depth: 0.9, spin3d: 15, rotationSpeed: 40, glow: 0, additive: false, colors: _party)),
  ParticlePreset('snow', 'Snow', Icons.ac_unit, () => ParticleConfig(sprites: ['snowflake', 'circle'], size: 10, count: 450, speed: 45, emitter: 'top', direction: 90, spread: 30, turbulence: 0.5, rotationSpeed: 40, lifetime: 16, glow: 0.2, colors: [Colors.white, const Color(0xFFE3F2FF)])),
  ParticlePreset('rain', 'Rain', Icons.grain, () => ParticleConfig(sprites: ['streak'], size: 28, count: 500, speed: 750, speedVar: 0.3, emitter: 'top', direction: 100, spread: 3, turbulence: 0, lifetime: 2, opacity: 0.55, glow: 0, colors: [const Color(0xFFAFCBFF), Colors.white])),
  ParticlePreset('petals', 'Petals', Icons.spa, () => ParticleConfig(sprites: ['petal'], size: 18, count: 160, speed: 60, emitter: 'top', direction: 100, spread: 40, turbulence: 0.7, rotationSpeed: 120, lifetime: 12, additive: false, glow: 0, colors: _pinks)),
  ParticlePreset('confetti', 'Confetti', Icons.celebration, () => ParticleConfig(sprites: ['confetti'], size: 12, count: 300, speed: 120, emitter: 'top', direction: 90, spread: 40, gravity: 40, rotationSpeed: 300, turbulence: 0.6, lifetime: 9, additive: false, glow: 0, colors: _party)),
  ParticlePreset('bokeh', 'Bokeh', Icons.lens_blur, () => ParticleConfig(sprites: ['bokeh'], size: 70, sizeVar: 0.7, count: 50, speed: 10, opacity: 0.45, glow: 0.2, lifetime: 12, colors: [const Color(0xFFFFB3D9), const Color(0xFFB3C7FF), const Color(0xFFFFF0B3)])),
  ParticlePreset('embers', 'Embers', Icons.local_fire_department, () => ParticleConfig(sprites: ['glow'], size: 7, count: 300, speed: 70, emitter: 'bottom', spread: 40, turbulence: 0.9, sizeOverLife: 'shrink', glow: 0.8, lifetime: 5, colors: [const Color(0xFFFF7A2E), const Color(0xFFFFC23B), const Color(0xFFFF3B3B)])),
  ParticlePreset('bubbles', 'Bubbles', Icons.circle_outlined, () => ParticleConfig(sprites: ['ring'], size: 20, sizeVar: 0.7, count: 120, speed: 50, emitter: 'bottom', spread: 30, turbulence: 0.4, lifetime: 10, glow: 0.2, colors: [const Color(0xFF9FF3FF), Colors.white])),
  ParticlePreset('butterflies', 'Butterflies', Icons.flutter_dash, () => ParticleConfig(sprites: ['butterfly'], size: 52, sizeVar: 0.3, count: 28, speed: 30, turbulence: 1.2, lifetime: 14, additive: false, glow: 0, colors: [const Color(0xFF7B5CFF), const Color(0xFFFF6FA8), const Color(0xFF3FD0FF)])),
  ParticlePreset('roses', 'Falling roses', Icons.yard, () => ParticleConfig(sprites: ['rose'], size: 34, count: 40, speed: 50, emitter: 'top', direction: 90, spread: 30, rotationSpeed: 40, turbulence: 0.4, lifetime: 14, additive: false, glow: 0, colors: [const Color(0xFFFF2E63), const Color(0xFFFF6F91)])),
];

ParticleConfig particlePreset(String id) =>
    (particlePresets.firstWhere((p) => p.id == id, orElse: () => particlePresets.first)).build();

/// Applies a preset's look & motion while keeping count and morph steps.
void applyPresetKeepMorphs(ParticleConfig target, String presetId) {
  final p = particlePreset(presetId);
  final morphs = target.morphs;
  final j = p.toJson()..remove('morphs');
  final n = ParticleConfig.fromJson(j);
  target
    ..sprites = n.sprites
    ..size = n.size
    ..sizeVar = n.sizeVar
    ..colors = n.colors
    ..opacity = n.opacity
    ..speed = n.speed
    ..speedVar = n.speedVar
    ..direction = n.direction
    ..spread = n.spread
    ..gravity = n.gravity
    ..turbulence = n.turbulence
    ..swirl = n.swirl
    ..rotationSpeed = n.rotationSpeed
    ..glow = n.glow
    ..lifetime = n.lifetime
    ..lifeVar = n.lifeVar
    ..twinkle = n.twinkle
    ..depth = n.depth
    ..spin3d = n.spin3d
    ..tilt3d = n.tilt3d
    ..bounce = n.bounce
    ..emitter = n.emitter
    ..sizeOverLife = n.sizeOverLife
    ..additive = n.additive
    ..morphs = morphs;
}

// ---------------------------------------------------------------------------
// Background effects
// ---------------------------------------------------------------------------

class BgEffectInfo {
  final String id;
  final String label;
  final IconData icon;
  final bool particleBased;
  const BgEffectInfo(this.id, this.label, this.icon, this.particleBased);
}

const bgEffects = <BgEffectInfo>[
  BgEffectInfo('stars', 'Star field', Icons.star_border, true),
  BgEffectInfo('galaxy', 'Galaxy', Icons.blur_circular, true),
  BgEffectInfo('fluid', 'Fluid colors', Icons.waves, false),
  BgEffectInfo('aurora', 'Aurora', Icons.gradient, false),
  BgEffectInfo('flowers', 'Floating flowers', Icons.local_florist, true),
  BgEffectInfo('petals', 'Falling petals', Icons.spa, true),
  BgEffectInfo('snow', 'Snow', Icons.ac_unit, true),
  BgEffectInfo('rain', 'Rain', Icons.water_drop, true),
  BgEffectInfo('fireflies', 'Fireflies', Icons.lightbulb_outline, true),
  BgEffectInfo('bokeh', 'Bokeh lights', Icons.lens_blur, true),
  BgEffectInfo('hearts', 'Rising hearts', Icons.favorite_border, true),
  BgEffectInfo('confetti', 'Confetti', Icons.celebration, true),
  BgEffectInfo('particles', 'Custom particles', Icons.scatter_plot, true),
];

BackgroundEffect makeBgEffect(String type) {
  ParticleConfig? p;
  switch (type) {
    case 'stars':
      p = ParticleConfig(sprites: ['glow', 'star', 'circle'], size: 4, sizeVar: 0.7, count: 450, speed: 2, turbulence: 0, twinkle: 0.9, glow: 0.4, lifetime: 40, interaction: 0.4, colors: [Colors.white, const Color(0xFFCFE0FF), const Color(0xFFFFF1C1)]);
    case 'galaxy':
      p = ParticleConfig(sprites: ['glow'], size: 4, sizeVar: 0.6, count: 4000, speed: 2, glow: 0.35, formationSpin: 6, formationJitter: 0.4, tilt3d: 50, twinkle: 0.3, interaction: 0.6, colors: [Colors.white], morphs: [
        MorphStep(time: 0, duration: 0.01, transition: 'morph', stagger: 0, useTargetColors: true, target: MorphTarget(kind: 'galaxy', scale: 1.1)),
      ]);
    case 'flowers':
      p = particlePreset('flower')..emitter = 'bottom'..direction = -90..speed = 25..count = 50;
    case 'petals':
      p = particlePreset('petals');
    case 'snow':
      p = particlePreset('snow');
    case 'rain':
      p = particlePreset('rain');
    case 'fireflies':
      p = particlePreset('firefly');
    case 'bokeh':
      p = particlePreset('bokeh');
    case 'hearts':
      p = particlePreset('heart');
    case 'confetti':
      p = particlePreset('confetti');
    case 'particles':
      p = particlePreset('glow');
  }
  if (p != null) p.interaction = p.interaction.clamp(0, 0.8);
  return BackgroundEffect(type: type, particles: p);
}

// ---------------------------------------------------------------------------
// Interaction (tap / trail) effects
// ---------------------------------------------------------------------------

const tapEffects = ['none', 'hearts', 'petals', 'sparkles', 'confetti', 'stars', 'fireworks', 'bubbles', 'roses', 'butterflies'];
const trailEffects = ['none', 'sparkles', 'hearts', 'glow', 'stars', 'petals'];

ParticleConfig fxConfig(String effect, List<Color> colors) {
  ParticleConfig c;
  switch (effect) {
    case 'hearts':
      c = ParticleConfig(sprites: ['heart'], size: 22, speed: 260, gravity: -60, lifetime: 1.6, rotationSpeed: 40, glow: 0.3);
    case 'petals':
      c = ParticleConfig(sprites: ['petal'], size: 18, speed: 240, gravity: 140, lifetime: 2.6, rotationSpeed: 220, turbulence: 0.6, glow: 0, additive: false);
    case 'sparkles':
      c = ParticleConfig(sprites: ['sparkle', 'star'], size: 16, speed: 320, lifetime: 1.1, glow: 0.8, rotationSpeed: 120);
    case 'confetti':
      c = ParticleConfig(sprites: ['confetti'], size: 12, speed: 650, direction: -90, spread: 110, gravity: 700, rotationSpeed: 600, lifetime: 2.6, glow: 0, additive: false);
    case 'stars':
      c = ParticleConfig(sprites: ['star'], size: 18, speed: 280, lifetime: 1.3, rotationSpeed: 180, glow: 0.6);
    case 'fireworks':
      c = ParticleConfig(sprites: ['glow'], size: 7, speed: 460, gravity: 160, lifetime: 1.7, glow: 1);
    case 'bubbles':
      c = ParticleConfig(sprites: ['ring'], size: 20, speed: 150, gravity: -90, lifetime: 2.2, glow: 0.2);
    case 'roses':
      c = ParticleConfig(sprites: ['rose'], size: 30, speed: 220, gravity: 160, lifetime: 2.4, rotationSpeed: 120, glow: 0, additive: false);
    case 'butterflies':
      c = ParticleConfig(sprites: ['butterfly'], size: 30, speed: 200, gravity: -40, turbulence: 1.5, lifetime: 2.6, glow: 0, additive: false);
    case 'smoke':
      c = ParticleConfig(sprites: ['smoke'], size: 50, speed: 30, direction: -90, spread: 40, gravity: -25, lifetime: 2.4, sizeOverLife: 'grow', opacity: 0.6, glow: 0, additive: false);
    case 'glow':
      c = ParticleConfig(sprites: ['glow'], size: 22, speed: 30, lifetime: 0.9, glow: 0.6);
    default:
      c = ParticleConfig(sprites: ['sparkle'], size: 14, speed: 60, lifetime: 0.8, glow: 0.6);
  }
  c
    ..count = 900
    ..spread = c.spread == 360 ? 360 : c.spread
    ..turbulence = c.turbulence == 0.3 ? 0 : c.turbulence
    ..interaction = 0
    ..colors = effect == 'smoke' ? [const Color(0xFFCCCCD6), const Color(0xFF9A9AA8)] : List.of(colors);
  return c;
}
