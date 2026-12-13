import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:sayt/editor/editor_controller.dart';
import 'package:sayt/editor/editor_screen.dart';
import 'package:sayt/engine/particle_engine.dart';
import 'package:sayt/engine/presets.dart';
import 'package:sayt/engine/shapes.dart';
import 'package:sayt/engine/targets.dart';
import 'package:sayt/model/animation_eval.dart';
import 'package:sayt/model/easing.dart';
import 'package:sayt/model/factory.dart';
import 'package:sayt/model/project.dart';
import 'package:sayt/model/templates.dart';
import 'package:sayt/scene/scene_view.dart';

void main() {
  group('model', () {
    test('every template survives a JSON round trip', () {
      for (final t in templates) {
        final p = t.build();
        final a = jsonEncode(p.toJson());
        final b = jsonEncode(Project.fromJson(jsonDecode(a) as Map).toJson());
        expect(b, a, reason: t.id);
      }
    });

    test('assets are embedded on export and restored on import', () {
      final p = Project();
      final id = p.addAsset(Uint8List.fromList([1, 2, 3]));
      final m = jsonDecode(jsonEncode(p.toJson(includeAssets: true))) as Map;
      expect(Project.fromJson(m).assets[id], [1, 2, 3]);
    });

    test('duplicate gives fresh ids', () {
      final l = newMorphLayer(MorphTarget(kind: 'heart'), w: 1000, h: 1000);
      final d = l.duplicate();
      expect(d.id, isNot(l.id));
      expect(d.particles!.morphs.first.id, isNot(l.particles!.morphs.first.id));
    });
  });

  group('timeline', () {
    test('custom cubic easing parses and named easings hit endpoints', () {
      expect(parseEasing('cubic(0.2, 0.8, 0.2, 1)'), isA<Cubic>());
      for (final e in easingNames) {
        expect(ease(e, 0), 0);
        expect(ease(e, 1), 1);
      }
    });

    test('keyframes interpolate and clips shape the state', () {
      final l = Layer(name: 't', type: LayerType.shape, shape: ShapeData());
      l.tracks['x'] = [Keyframe(time: 0, value: 0, easing: 'linear'), Keyframe(time: 2, value: 100)];
      expect(evalLayer(l, 1).x, closeTo(50, 0.001));
      expect(evalLayer(l, 5).x, 100);
      l.clips.add(AnimClip(effect: 'fadeIn', start: 1, duration: 1, easing: 'linear'));
      expect(evalLayer(l, 0.5).opacity, 0);
      expect(evalLayer(l, 1.5).opacity, closeTo(0.5, 0.001));
      expect(evalLayer(l, 3).opacity, 1);
    });

    test('editor setProp writes keyframes once a property is animated', () {
      final c = EditorController(Project());
      final l = newShapeLayer('heart');
      c.addLayer(l);
      c.setProp(l, 'x', 10);
      expect(l.x, 10);
      c.toggleKeyframe(l, 'x');
      c.clock.seek(2);
      c.setProp(l, 'x', 300);
      c.commit(); // UI commits at the end of every drag / slider gesture
      expect(l.tracks['x']!.length, 2);
      expect(c.valueAt(l, 'x'), 300);
      c.undo();
      expect(c.project.layerById(l.id)!.tracks['x']!.length, 1);
    });

    test('layer-local conversion round trips', () {
      final st = LayerState()
        ..x = 300
        ..y = 200
        ..rotation = 37
        ..scale = 1.7;
      const p = Offset(345, 123);
      final back = fromLayerLocal(toLayerLocal(p, st, 200, 100), st, 200, 100);
      expect((back - p).distance, lessThan(1e-6));
    });
  });

  group('vector', () {
    test('SVG path data with arcs, smooth curves and implicit commands', () {
      final p = parseSvg('M10 10 h80 v80 H10z m20 20 a10 10 0 1 0 20 0 c5 5 10 5 15 0 s10-5 15 0 q5 5 10 0 t10 0 l5 5 5 5');
      expect(p, isNotNull);
      expect(p!.getBounds().width, greaterThan(70));
    });

    test('SVG markup primitives are parsed', () {
      final p = parseSvg('<svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="40"/><rect x="0" y="0" width="10" height="10"/><polygon points="0,0 10,0 5,8"/></svg>');
      expect(p, isNotNull);
      expect(p!.getBounds().right, closeTo(90, 0.5));
    });

    test('every shape kind builds non-empty geometry', () {
      for (final k in shapeKinds) {
        final parts = buildShape(k.id, const Rect.fromLTWH(0, 0, 100, 100), svg: 'M0 0 L10 10');
        expect(parts, isNotEmpty, reason: k.id);
      }
    });
  });

  group('particles', () {
    test('free simulation respects quantity and adaptive quality', () {
      final e = ParticleEngine();
      final cfg = particlePreset('snow')..count = 500;
      for (var i = 0; i < 30; i++) {
        e.update(1 / 60, i / 60, cfg, 800, 600);
      }
      expect(e.cap, 500);
      e.update(1 / 60, 0.5, cfg, 800, 600, quality: 0.5);
      expect(e.active, 250);
    });

    test('particles assemble into a 3D target', () async {
      final target = MorphTarget(kind: 'sphere', scale: 1);
      final cfg = ParticleConfig(count: 400, morphs: [MorphStep(time: 0, duration: 1, stagger: 0, transition: 'morph', target: target)]);
      final e = ParticleEngine();
      TargetLibrary.get(target, const {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (var i = 0; i <= 90; i++) {
        e.update(1 / 60, i / 60, cfg, 500, 500);
      }
      var maxErr = 0.0;
      for (var i = 0; i < e.active; i++) {
        final d = Offset(e.rx[i] - e.tx[i], e.ry[i] - e.ty[i]).distance;
        if (d > maxErr) maxErr = d;
      }
      // Within jitter range of the formation.
      expect(maxErr, lessThan(cfg.formationJitter * 2 + 0.5));
    });

    test('every transition finishes on target', () async {
      final target = MorphTarget(kind: 'torus');
      TargetLibrary.get(target, const {});
      await Future<void>.delayed(const Duration(milliseconds: 50));
      for (final tr in transitions) {
        final cfg = ParticleConfig(count: 200, formationJitter: 0, morphs: [MorphStep(time: 0.1, duration: 1, transition: tr, target: target)]);
        final e = ParticleEngine();
        for (var i = 0; i <= 100; i++) {
          e.update(1 / 60, i / 60, cfg, 400, 400);
        }
        for (var i = 0; i < e.active; i++) {
          expect(Offset(e.rx[i] - e.tx[i], e.ry[i] - e.ty[i]).distance, lessThan(0.01), reason: tr);
        }
      }
    });

    test('burst engines only emit on demand', () {
      final e = ParticleEngine(burstOnly: true);
      final cfg = fxConfig('hearts', const [Colors.pink]);
      e.update(1 / 60, 0, cfg, 500, 500);
      expect(e.drawnCount, 0);
      e.burst(250, 250, 30, cfg);
      e.update(1 / 60, 0, cfg, 500, 500);
      expect(e.drawnCount, 30);
    });
  });

  testWidgets('editor renders an empty canvas and live particle layers', (tester) async {
    tester.view.physicalSize = const Size(1600, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = Project(background: BackgroundConfig(effects: [makeBgEffect('stars')]));
    p.layers.add(newParticleLayer('heart', w: 1080, h: 1080));
    p.layers.add(newObject3D('torus'));
    p.layers.add(newShapeLayer('rose'));
    p.layers.add(newCandlesLayer());
    await tester.pumpWidget(MaterialApp(home: EditorScreen(project: p)));
    for (var i = 0; i < 10; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(find.text('Insert'), findsOneWidget);
    expect(find.text('Timeline'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('visitors can open envelopes, scratch reveals, blow candles and tap bursts', (tester) async {
    tester.view.physicalSize = const Size(1000, 1000);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.reset);
    final p = Project(width: 1000, height: 1000, background: BackgroundConfig(effects: []));
    final env = newEnvelopeLayer()
      ..x = 250
      ..y = 250
      ..clips = [];
    final rev = newRevealLayer()
      ..x = 500
      ..y = 800
      ..clips = [];
    final cake = newCandlesLayer()
      ..x = 780
      ..y = 300
      ..width = 300
      ..height = 300
      ..clips = [];
    cake.candles!.useMic = false;
    p.layers.addAll([env, rev, cake]);
    p.interactions.tapEffect = 'hearts';
    final key = GlobalKey<GreetingViewerState>();
    await tester.pumpWidget(MaterialApp(home: Scaffold(body: GreetingViewer(key: key, project: p))));
    await tester.pump(const Duration(milliseconds: 16));
    final rt = key.currentState!.runtime;

    await tester.tapAt(const Offset(250, 300));
    await tester.pump(const Duration(milliseconds: 16));
    expect(rt.envelopes[env.id]?.open, isTrue);

    // Swipe back and forth across the scratch card.
    for (var row = 0; row < 7; row++) {
      final y = 670.0 + row * 42;
      await tester.dragFrom(Offset(230, y), const Offset(540, 0));
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(rt.reveals[rev.id]!.coverage, greaterThan(0.5));
    expect(rt.reveals[rev.id]!.done, isTrue);

    await tester.tapAt(const Offset(780, 320));
    await tester.pump(const Duration(milliseconds: 16));
    expect(rt.candles[cake.id]?.out, isTrue);

    await tester.tapAt(const Offset(500, 450));
    await tester.pump(const Duration(milliseconds: 16));
    expect(rt.particleCount, greaterThan(0));
    expect(tester.takeException(), isNull);
  });
}
