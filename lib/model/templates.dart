// Ready-made starting points for Easy Mode. Every template is built from the
// same primitives users have in Advanced Mode, so all of it stays editable.

import 'package:flutter/material.dart';

import '../engine/presets.dart';
import 'factory.dart';
import 'project.dart';

class GreetingTemplate {
  final String id;
  final String title;
  final String subtitle;
  final List<Color> preview;
  final Project Function() build;
  const GreetingTemplate(this.id, this.title, this.subtitle, this.preview, this.build);
}

final templates = <GreetingTemplate>[
  GreetingTemplate('birthday', 'Birthday Surprise', 'Name in particles, a cake you can blow out',
      const [Color(0xFF2B0B4F), Color(0xFFFF4F8B)], _birthday),
  GreetingTemplate('rose', 'Love Rose', 'Thousands of particles bloom into a rose',
      const [Color(0xFF2A0010), Color(0xFFE0234E)], _rose),
  GreetingTemplate('galaxy', 'Galaxy Wish', '3D particles, a spinning galaxy, your wish',
      const [Color(0xFF050818), Color(0xFF7B5CFF)], _galaxy),
  GreetingTemplate('letter', 'Secret Letter', 'Tap to open the envelope, swipe to reveal',
      const [Color(0xFFFFD6E6), Color(0xFFFF8FC0)], _letter),
  GreetingTemplate('thanks', 'Thank You Bloom', 'Animated flowers, butterflies and petals',
      const [Color(0xFF0F3D2E), Color(0xFFFFC93C)], _thanks),
];

Project _birthday() {
  final p = Project(name: 'Birthday Surprise', width: 1080, height: 1350, duration: 15);
  p.background = BackgroundConfig(
    colors: const [Color(0xFF1A0633), Color(0xFF3B0D63), Color(0xFF0E1B4D)],
    animate: 'flow',
    effects: [makeBgEffect('stars'), makeBgEffect('confetti')..intensity = 0.35],
  );
  p.interactions = InteractionConfig(
    tapEffect: 'confetti',
    tapCount: 40,
    trailEffect: 'sparkles',
    startMode: 'tap',
    startLabel: 'Tap to open your surprise 🎁',
  );
  final title = newTextLayer(text: 'Happy Birthday', size: 96, font: 'Pacifico', colors: const [Color(0xFFFFD36F), Color(0xFFFF6FA8)])
    ..x = 540
    ..y = 170
    ..width = 860
    ..height = 170
    ..easyLabel = 'Headline';
  title.text!.glow = 18;
  title.text!.glowColor = const Color(0xFFFF4F8B);
  title.clips = [
    AnimClip(effect: 'drop', start: 0.2, duration: 1.2, easing: 'bounceOut'),
    AnimClip(effect: 'pulse', start: 1.6, duration: 2.4, easing: 'linear', loop: true, intensity: 0.6),
  ];
  final morph = newMorphLayer(MorphTarget(kind: 'text', text: 'Sara', font: 'Pacifico', weight: 400),
      w: 1080, h: 1350, label: 'Name in particles')
    ..x = 540
    ..y = 560
    ..width = 980
    ..height = 420
    ..easyLabel = 'Recipient name';
  morph.particles!.morphs.addAll([
    MorphStep(time: 5.5, duration: 2.2, transition: 'explode', target: MorphTarget(kind: 'cake'), useTargetColors: true),
    MorphStep(time: 9.0, duration: 2.0, transition: 'spiral', target: MorphTarget(kind: 'heart')),
    MorphStep(time: 12.0, duration: 2.2, transition: 'wave', target: MorphTarget(kind: 'text', text: 'Sara', font: 'Pacifico', weight: 400)),
  ]);
  final cake = newCandlesLayer()
    ..x = 540
    ..y = 1070
    ..width = 470
    ..height = 470
    ..inTime = 0;
  cake.clips = [AnimClip(effect: 'slideUp', start: 1.2, duration: 1.0, easing: 'easeOutBack')];
  p.layers.addAll([title, morph, cake]);
  return p;
}

Project _rose() {
  final p = Project(name: 'Love Rose', width: 1080, height: 1080, duration: 14);
  p.background = BackgroundConfig(
    colors: const [Color(0xFF3A0016), Color(0xFF0D0006)],
    gradient: 'radial',
    animate: 'pulse',
    effects: [makeBgEffect('petals')..intensity = 0.6, makeBgEffect('fireflies')..intensity = 0.5],
  );
  p.interactions = InteractionConfig(tapEffect: 'hearts', trailEffect: 'hearts', trailColors: const [Color(0xFFFF4F8B), Color(0xFFFFB3D9)]);
  final morph = newMorphLayer(MorphTarget(kind: 'rose', scale: 0.95), w: 1080, h: 1080, label: 'Rose of particles')
    ..x = 540
    ..y = 470
    ..width = 820
    ..height = 760;
  morph.particles!
    ..count = 4200
    ..size = 5
    ..colors = const [Color(0xFFFF2E63), Color(0xFFFF6F91), Color(0xFFFFC2D1)]
    ..morphs = [
      MorphStep(time: 0.5, duration: 3.2, transition: 'assemble', target: MorphTarget(kind: 'rose', scale: 0.95), useTargetColors: true),
      MorphStep(time: 6.0, duration: 2.0, transition: 'morph', target: MorphTarget(kind: 'heart', scale: 0.8)),
      MorphStep(time: 9.5, duration: 2.0, transition: 'dissolve', target: MorphTarget(kind: 'text', text: 'Forever yours', font: 'Great Vibes', weight: 400)),
    ];
  morph.easyLabel = 'Message in particles';
  final text = newTextLayer(text: 'I love you', size: 84, font: 'Great Vibes', colors: const [Color(0xFFFFD1DC)])
    ..x = 540
    ..y = 960
    ..width = 620
    ..height = 130
    ..easyLabel = 'Love note';
  text.text!.glow = 14;
  text.clips = [
    AnimClip(effect: 'fadeIn', start: 3.0, duration: 1.5, easing: 'easeOut'),
    AnimClip(effect: 'heartbeat', start: 4.5, duration: 1.4, easing: 'linear', loop: true),
  ];
  p.layers.addAll([morph, text]);
  return p;
}

Project _galaxy() {
  final p = Project(name: 'Galaxy Wish', width: 1920, height: 1080, duration: 14, fit: 'cover');
  p.background = BackgroundConfig(
    colors: const [Color(0xFF02030A), Color(0xFF0A0F2E), Color(0xFF1A0B33)],
    effects: [makeBgEffect('stars'), makeBgEffect('galaxy')..intensity = 0.8, BackgroundEffect(type: 'aurora', intensity: 0.5, colors: const [Color(0xFF3FD0FF), Color(0xFF7B5CFF), Color(0xFF4FE3A1)])],
  );
  p.interactions = InteractionConfig(tapEffect: 'fireworks', tapColors: const [Color(0xFF7B9CFF), Color(0xFFFF6FD8), Color(0xFFFFF1C1)], trailEffect: 'stars');
  final morph = newMorphLayer(MorphTarget(kind: 'sphere'), w: 1920, h: 1080, label: '3D particle wish')
    ..x = 960
    ..y = 520
    ..width = 1400
    ..height = 640;
  morph.particles!
    ..count = 3500
    ..sprites = ['sphere', 'glow']
    ..size = 6
    ..spin3d = 25
    ..tilt3d = 12
    ..colors = const [Color(0xFF8FA8FF), Color(0xFFFF8FE0), Color(0xFFFFFFFF)]
    ..morphs = [
      MorphStep(time: 0.3, duration: 2.2, transition: 'implode', target: MorphTarget(kind: 'sphere', scale: 0.7)),
      MorphStep(time: 4.5, duration: 2.2, transition: 'explode', target: MorphTarget(kind: 'text', text: 'Make a wish', font: 'Cinzel', weight: 700)),
      MorphStep(time: 9.0, duration: 2.4, transition: 'wave', target: MorphTarget(kind: 'helix', scale: 0.9)),
    ];
  morph.easyLabel = 'Wish text';
  final knot = newObject3D('knot')
    ..x = 1700
    ..y = 200
    ..width = 260
    ..height = 260;
  knot.obj3d!
    ..color = const Color(0xFF7B9CFF)
    ..color2 = const Color(0xFFFF6FD8);
  final text = newTextLayer(text: 'Dream big, Alex', size: 64, font: 'Cinzel', colors: const [Color(0xFFE8ECFF), Color(0xFFB8A8FF)])
    ..x = 960
    ..y = 950
    ..width = 900
    ..height = 110
    ..easyLabel = 'Caption';
  text.clips = [AnimClip(effect: 'typewriter', start: 2.5, duration: 2.0, easing: 'linear')];
  p.layers.addAll([morph, knot, text]);
  return p;
}

Project _letter() {
  final p = Project(name: 'Secret Letter', width: 1080, height: 1350, duration: 10, loop: false);
  p.background = BackgroundConfig(
    colors: const [Color(0xFFFFE3EE), Color(0xFFFFC1D9), Color(0xFFE9D5FF)],
    animate: 'flow',
    effects: [makeBgEffect('bokeh'), makeBgEffect('hearts')..intensity = 0.4],
  );
  p.interactions = InteractionConfig(tapEffect: 'hearts', trailEffect: 'sparkles');
  final title = newTextLayer(text: 'A little something for you', size: 60, font: 'Dancing Script', colors: const [Color(0xFF9A1450)])
    ..x = 540
    ..y = 150
    ..width = 900
    ..height = 110
    ..easyLabel = 'Headline';
  final env = newEnvelopeLayer()
    ..x = 540
    ..y = 610
    ..easyLabel = 'Letter';
  final reveal = newRevealLayer()
    ..x = 540
    ..y = 1110
    ..easyLabel = 'Hidden message';
  p.layers.addAll([title, env, reveal]);
  return p;
}

Project _thanks() {
  final p = Project(name: 'Thank You Bloom', width: 1080, height: 1080, duration: 12);
  p.background = BackgroundConfig(
    colors: const [Color(0xFF0C2E24), Color(0xFF1C5B45), Color(0xFF0B2233)],
    effects: [BackgroundEffect(type: 'fluid', intensity: 0.45, colors: const [Color(0xFF4FE3A1), Color(0xFFFFC93C), Color(0xFF3FD0FF)]), makeBgEffect('petals')..intensity = 0.5],
  );
  p.interactions = InteractionConfig(tapEffect: 'petals', trailEffect: 'petals', tapColors: const [Color(0xFFFF8FC0), Color(0xFFFFFFFF), Color(0xFFFFC93C)]);
  final text = newTextLayer(text: 'Thank you!', size: 120, font: 'Lobster', colors: const [Color(0xFFFFF4D6), Color(0xFFFFC93C)])
    ..x = 540
    ..y = 520
    ..width = 820
    ..height = 220
    ..easyLabel = 'Headline';
  text.text!.glow = 20;
  text.text!.glowColor = const Color(0xFFFFC93C);
  text.clips = [
    AnimClip(effect: 'zoomIn', start: 0.6, duration: 1.2, easing: 'elasticOut'),
    AnimClip(effect: 'float', start: 1.8, duration: 3, easing: 'linear', loop: true),
  ];
  final sub = newTextLayer(text: 'for being wonderful', size: 54, font: 'Dancing Script', colors: const [Color(0xFFFFFFFF)])
    ..x = 540
    ..y = 680
    ..width = 620
    ..height = 90
    ..easyLabel = 'Subtitle';
  sub.clips = [AnimClip(effect: 'fadeIn', start: 1.6, duration: 1.2)];
  final flowers = <Layer>[];
  final spots = [(170.0, 190.0, 0.0), (910.0, 210.0, 0.3), (160.0, 880.0, 0.6), (920.0, 870.0, 0.9)];
  for (final (x, y, d) in spots) {
    final f = newDecoration('flower')
      ..x = x
      ..y = y
      ..width = 220
      ..height = 220;
    f.clips.first.start = d;
    flowers.add(f);
  }
  final butterflies = newParticleLayer('butterflies', w: 1080, h: 1080)
    ..x = 540
    ..y = 540;
  butterflies.particles!.count = 14;
  p.layers.addAll([...flowers, butterflies, text, sub]);
  return p;
}
