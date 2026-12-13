// Core data model for the creative editor.
//
// Everything a user can build is described by plain mutable objects that
// serialise to JSON. The JSON form is used for undo/redo snapshots, export,
// import and templates. Binary assets (images) live in [Project.assets] and
// are referenced by id so history snapshots stay small.

import 'dart:convert';
import 'dart:math';
import 'dart:typed_data';

import 'package:flutter/material.dart';

final _rng = Random();

String newId() =>
    '${DateTime.now().microsecondsSinceEpoch.toRadixString(36)}${_rng.nextInt(1 << 30).toRadixString(36)}';

// ---------------------------------------------------------------------------
// JSON helpers
// ---------------------------------------------------------------------------

double jd(Map m, String k, double d) => (m[k] as num?)?.toDouble() ?? d;
double? jdn(Map m, String k) => (m[k] as num?)?.toDouble();
int ji(Map m, String k, int d) => (m[k] as num?)?.toInt() ?? d;
bool jb(Map m, String k, bool d) => m[k] as bool? ?? d;
String js(Map m, String k, String d) => m[k] as String? ?? d;
Color jc(Map m, String k, Color d) => m[k] is int ? Color(m[k] as int) : d;
List<Color> jcl(Map m, String k, List<Color> d) =>
    (m[k] as List?)?.map((e) => Color(e as int)).toList() ?? List.of(d);
List<int> cl2j(List<Color> l) => l.map((c) => c.toARGB32()).toList();
List<String> jsl(Map m, String k, List<String> d) =>
    (m[k] as List?)?.map((e) => e as String).toList() ?? List.of(d);

// ---------------------------------------------------------------------------
// Animation primitives
// ---------------------------------------------------------------------------

/// Properties that support keyframes.
const animatableProps = ['x', 'y', 'scale', 'rotation', 'opacity'];

class Keyframe {
  double time;
  double value;

  /// Easing of the segment that *leaves* this keyframe.
  String easing;

  Keyframe({required this.time, required this.value, this.easing = 'easeInOut'});

  Map<String, dynamic> toJson() => {'t': time, 'v': value, 'e': easing};
  factory Keyframe.fromJson(Map m) =>
      Keyframe(time: jd(m, 't', 0), value: jd(m, 'v', 0), easing: js(m, 'e', 'easeInOut'));
}

/// A GSAP-like tween clip: a named effect over a time range.
class AnimClip {
  String id;
  String effect;
  double start;
  double duration;
  String easing;
  double intensity;

  /// Emphasis effects keep repeating until the layer leaves the stage.
  bool loop;

  AnimClip({
    String? id,
    required this.effect,
    this.start = 0,
    this.duration = 1,
    this.easing = 'easeOut',
    this.intensity = 1,
    this.loop = false,
  }) : id = id ?? newId();

  double get end => start + duration;

  Map<String, dynamic> toJson() => {
        'id': id,
        'effect': effect,
        'start': start,
        'dur': duration,
        'easing': easing,
        'int': intensity,
        'loop': loop,
      };
  factory AnimClip.fromJson(Map m) => AnimClip(
        id: js(m, 'id', newId()),
        effect: js(m, 'effect', 'fadeIn'),
        start: jd(m, 'start', 0),
        duration: jd(m, 'dur', 1),
        easing: js(m, 'easing', 'easeOut'),
        intensity: jd(m, 'int', 1),
        loop: jb(m, 'loop', false),
      );
}

// ---------------------------------------------------------------------------
// Particles
// ---------------------------------------------------------------------------

class MorphTarget {
  /// none (release), text, image, svg, a shape kind (heart, rose, ...) or a
  /// 3D form (sphere, torus, helix, cube, heart3d, galaxy).
  String kind;
  String text;
  String font;
  int weight;
  String? assetId;
  String svg;
  bool outline;
  double threshold;
  bool invert;
  double scale;

  MorphTarget({
    this.kind = 'heart',
    this.text = 'Hello',
    this.font = 'Poppins',
    this.weight = 800,
    this.assetId,
    this.svg = '',
    this.outline = false,
    this.threshold = 0.5,
    this.invert = false,
    this.scale = 0.9,
  });

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'text': text,
        'font': font,
        'weight': weight,
        'asset': assetId,
        'svg': svg,
        'outline': outline,
        'thr': threshold,
        'inv': invert,
        'scale': scale,
      };
  factory MorphTarget.fromJson(Map m) => MorphTarget(
        kind: js(m, 'kind', 'heart'),
        text: js(m, 'text', 'Hello'),
        font: js(m, 'font', 'Poppins'),
        weight: ji(m, 'weight', 800),
        assetId: m['asset'] as String?,
        svg: js(m, 'svg', ''),
        outline: jb(m, 'outline', false),
        threshold: jd(m, 'thr', 0.5),
        invert: jb(m, 'inv', false),
        scale: jd(m, 'scale', 0.9),
      );

  /// Cache key for sampled point clouds (scale is applied at render time).
  String get cacheKey => jsonEncode({...toJson(), 'scale': 0});
}

class MorphStep {
  String id;
  double time;
  double duration;
  String transition;
  double stagger;
  bool useTargetColors;
  MorphTarget target;

  MorphStep({
    String? id,
    this.time = 1,
    this.duration = 2,
    this.transition = 'assemble',
    this.stagger = 0.35,
    this.useTargetColors = false,
    MorphTarget? target,
  })  : id = id ?? newId(),
        target = target ?? MorphTarget();

  Map<String, dynamic> toJson() => {
        'id': id,
        'time': time,
        'dur': duration,
        'tr': transition,
        'stagger': stagger,
        'tc': useTargetColors,
        'target': target.toJson(),
      };
  factory MorphStep.fromJson(Map m) => MorphStep(
        id: js(m, 'id', newId()),
        time: jd(m, 'time', 1),
        duration: jd(m, 'dur', 2),
        transition: js(m, 'tr', 'assemble'),
        stagger: jd(m, 'stagger', 0.35),
        useTargetColors: jb(m, 'tc', false),
        target: MorphTarget.fromJson((m['target'] as Map?) ?? const {}),
      );
}

class ParticleConfig {
  List<String> sprites;
  int count;
  double size;
  double sizeVar;
  List<Color> colors;
  double opacity;
  double speed;
  double speedVar;

  /// Degrees, 0 = right, 90 = down, -90 = up.
  double direction;
  double spread;
  double gravity;
  double turbulence;
  double swirl;
  double rotationSpeed;
  double glow;

  /// Fraction of particles alive at once (emission density).
  double density;

  /// Particle lifetime in seconds (animation duration of one particle).
  double lifetime;
  double lifeVar;
  double twinkle;

  /// 0 = flat; >0 spreads particles in depth with perspective.
  double depth;
  double spin3d;
  double tilt3d;
  double bounce;

  /// Interaction sensitivity (0 disables pointer reactions).
  double interaction;
  double formationJitter;
  double formationSpin;
  String emitter;
  String interactionMode;
  String sizeOverLife;
  bool additive;
  List<MorphStep> morphs;

  ParticleConfig({
    List<String>? sprites,
    this.count = 600,
    this.size = 10,
    this.sizeVar = 0.5,
    List<Color>? colors,
    this.opacity = 1,
    this.speed = 40,
    this.speedVar = 0.5,
    this.direction = -90,
    this.spread = 360,
    this.gravity = 0,
    this.turbulence = 0.3,
    this.swirl = 0,
    this.rotationSpeed = 0,
    this.glow = 0.3,
    this.density = 1,
    this.lifetime = 5,
    this.lifeVar = 0.5,
    this.twinkle = 0,
    this.depth = 0,
    this.spin3d = 0,
    this.tilt3d = 0,
    this.bounce = 0,
    this.interaction = 1,
    this.formationJitter = 1.2,
    this.formationSpin = 0,
    this.emitter = 'area',
    this.interactionMode = 'repel',
    this.sizeOverLife = 'constant',
    this.additive = true,
    List<MorphStep>? morphs,
  })  : sprites = sprites ?? ['glow'],
        colors = colors ?? [const Color(0xFFFF6FA8), const Color(0xFFFFD36F)],
        morphs = morphs ?? [];

  Map<String, dynamic> toJson() => {
        'sprites': sprites,
        'count': count,
        'size': size,
        'sizeVar': sizeVar,
        'colors': cl2j(colors),
        'opacity': opacity,
        'speed': speed,
        'speedVar': speedVar,
        'dir': direction,
        'spread': spread,
        'gravity': gravity,
        'turb': turbulence,
        'swirl': swirl,
        'rotSpeed': rotationSpeed,
        'glow': glow,
        'density': density,
        'life': lifetime,
        'lifeVar': lifeVar,
        'twinkle': twinkle,
        'depth': depth,
        'spin3d': spin3d,
        'tilt3d': tilt3d,
        'bounce': bounce,
        'inter': interaction,
        'fJitter': formationJitter,
        'fSpin': formationSpin,
        'emitter': emitter,
        'interMode': interactionMode,
        'sol': sizeOverLife,
        'add': additive,
        'morphs': morphs.map((e) => e.toJson()).toList(),
      };

  factory ParticleConfig.fromJson(Map m) => ParticleConfig(
        sprites: jsl(m, 'sprites', ['glow']),
        count: ji(m, 'count', 600),
        size: jd(m, 'size', 10),
        sizeVar: jd(m, 'sizeVar', 0.5),
        colors: jcl(m, 'colors', [Colors.white]),
        opacity: jd(m, 'opacity', 1),
        speed: jd(m, 'speed', 40),
        speedVar: jd(m, 'speedVar', 0.5),
        direction: jd(m, 'dir', -90),
        spread: jd(m, 'spread', 360),
        gravity: jd(m, 'gravity', 0),
        turbulence: jd(m, 'turb', 0.3),
        swirl: jd(m, 'swirl', 0),
        rotationSpeed: jd(m, 'rotSpeed', 0),
        glow: jd(m, 'glow', 0.3),
        density: jd(m, 'density', 1),
        lifetime: jd(m, 'life', 5),
        lifeVar: jd(m, 'lifeVar', 0.5),
        twinkle: jd(m, 'twinkle', 0),
        depth: jd(m, 'depth', 0),
        spin3d: jd(m, 'spin3d', 0),
        tilt3d: jd(m, 'tilt3d', 0),
        bounce: jd(m, 'bounce', 0),
        interaction: jd(m, 'inter', 1),
        formationJitter: jd(m, 'fJitter', 1.2),
        formationSpin: jd(m, 'fSpin', 0),
        emitter: js(m, 'emitter', 'area'),
        interactionMode: js(m, 'interMode', 'repel'),
        sizeOverLife: js(m, 'sol', 'constant'),
        additive: jb(m, 'add', true),
        morphs: ((m['morphs'] as List?) ?? const [])
            .map((e) => MorphStep.fromJson(e as Map))
            .toList(),
      );

  ParticleConfig copy() => ParticleConfig.fromJson(toJson());
}

// ---------------------------------------------------------------------------
// Layer content types
// ---------------------------------------------------------------------------

class TextData {
  String text;
  String font;
  double size;
  int weight;
  bool italic;
  List<Color> colors;
  double letterSpacing;
  double lineHeight;
  String align;
  double strokeWidth;
  Color strokeColor;
  double glow;
  Color glowColor;
  bool fitBox;

  TextData({
    this.text = 'Your text',
    this.font = 'Poppins',
    this.size = 64,
    this.weight = 700,
    this.italic = false,
    List<Color>? colors,
    this.letterSpacing = 0,
    this.lineHeight = 1.15,
    this.align = 'center',
    this.strokeWidth = 0,
    this.strokeColor = Colors.black,
    this.glow = 0,
    this.glowColor = const Color(0xFFFF6FA8),
    this.fitBox = true,
  }) : colors = colors ?? [Colors.white];

  Map<String, dynamic> toJson() => {
        'text': text,
        'font': font,
        'size': size,
        'weight': weight,
        'italic': italic,
        'colors': cl2j(colors),
        'ls': letterSpacing,
        'lh': lineHeight,
        'align': align,
        'sw': strokeWidth,
        'sc': strokeColor.toARGB32(),
        'glow': glow,
        'gc': glowColor.toARGB32(),
        'fit': fitBox,
      };
  factory TextData.fromJson(Map m) => TextData(
        text: js(m, 'text', ''),
        font: js(m, 'font', 'Poppins'),
        size: jd(m, 'size', 64),
        weight: ji(m, 'weight', 700),
        italic: jb(m, 'italic', false),
        colors: jcl(m, 'colors', [Colors.white]),
        letterSpacing: jd(m, 'ls', 0),
        lineHeight: jd(m, 'lh', 1.15),
        align: js(m, 'align', 'center'),
        strokeWidth: jd(m, 'sw', 0),
        strokeColor: jc(m, 'sc', Colors.black),
        glow: jd(m, 'glow', 0),
        glowColor: jc(m, 'gc', const Color(0xFFFF6FA8)),
        fitBox: jb(m, 'fit', true),
      );
}

class ImageData {
  String? assetId;
  String fit;
  double radius;
  double glow;
  Color glowColor;

  ImageData({this.assetId, this.fit = 'cover', this.radius = 16, this.glow = 0, this.glowColor = Colors.white});

  Map<String, dynamic> toJson() =>
      {'asset': assetId, 'fit': fit, 'radius': radius, 'glow': glow, 'gc': glowColor.toARGB32()};
  factory ImageData.fromJson(Map m) => ImageData(
        assetId: m['asset'] as String?,
        fit: js(m, 'fit', 'cover'),
        radius: jd(m, 'radius', 16),
        glow: jd(m, 'glow', 0),
        glowColor: jc(m, 'gc', Colors.white),
      );
}

class ShapeData {
  String kind;
  int sides;
  double inner;
  double radius;
  List<Color> fill;
  String gradient;
  double gradientAngle;
  Color accent;
  Color stroke;
  double strokeWidth;
  double glow;
  String svg;

  ShapeData({
    this.kind = 'rect',
    this.sides = 5,
    this.inner = 0.45,
    this.radius = 0,
    List<Color>? fill,
    this.gradient = 'linear',
    this.gradientAngle = 90,
    this.accent = const Color(0xFF3FAE5A),
    this.stroke = Colors.white,
    this.strokeWidth = 0,
    this.glow = 0,
    this.svg = '',
  }) : fill = fill ?? [const Color(0xFFFF4F8B)];

  Map<String, dynamic> toJson() => {
        'kind': kind,
        'sides': sides,
        'inner': inner,
        'radius': radius,
        'fill': cl2j(fill),
        'grad': gradient,
        'gAngle': gradientAngle,
        'accent': accent.toARGB32(),
        'stroke': stroke.toARGB32(),
        'sw': strokeWidth,
        'glow': glow,
        'svg': svg,
      };
  factory ShapeData.fromJson(Map m) => ShapeData(
        kind: js(m, 'kind', 'rect'),
        sides: ji(m, 'sides', 5),
        inner: jd(m, 'inner', 0.45),
        radius: jd(m, 'radius', 0),
        fill: jcl(m, 'fill', [Colors.pink]),
        gradient: js(m, 'grad', 'linear'),
        gradientAngle: jd(m, 'gAngle', 90),
        accent: jc(m, 'accent', const Color(0xFF3FAE5A)),
        stroke: jc(m, 'stroke', Colors.white),
        strokeWidth: jd(m, 'sw', 0),
        glow: jd(m, 'glow', 0),
        svg: js(m, 'svg', ''),
      );
}

class Object3DData {
  String mesh;
  String mode;
  Color color;
  Color color2;
  double spinX;
  double spinY;
  double spinZ;
  double tiltX;
  double tiltY;
  double light;

  Object3DData({
    this.mesh = 'cube',
    this.mode = 'solid',
    this.color = const Color(0xFFFF5FA2),
    this.color2 = const Color(0xFFFFE08A),
    this.spinX = 12,
    this.spinY = 30,
    this.spinZ = 0,
    this.tiltX = 20,
    this.tiltY = 0,
    this.light = 1,
  });

  Map<String, dynamic> toJson() => {
        'mesh': mesh,
        'mode': mode,
        'c': color.toARGB32(),
        'c2': color2.toARGB32(),
        'sx': spinX,
        'sy': spinY,
        'sz': spinZ,
        'tx': tiltX,
        'ty': tiltY,
        'light': light,
      };
  factory Object3DData.fromJson(Map m) => Object3DData(
        mesh: js(m, 'mesh', 'cube'),
        mode: js(m, 'mode', 'solid'),
        color: jc(m, 'c', Colors.pink),
        color2: jc(m, 'c2', Colors.amber),
        spinX: jd(m, 'sx', 12),
        spinY: jd(m, 'sy', 30),
        spinZ: jd(m, 'sz', 0),
        tiltX: jd(m, 'tx', 20),
        tiltY: jd(m, 'ty', 0),
        light: jd(m, 'light', 1),
      );
}

class RevealData {
  String hiddenText;
  String font;
  double fontSize;
  Color textColor;
  Color background;
  List<Color> cover;
  String coverLabel;
  double brush;
  double threshold;

  RevealData({
    this.hiddenText = 'You are amazing!',
    this.font = 'Dancing Script',
    this.fontSize = 56,
    this.textColor = const Color(0xFFB0124F),
    this.background = const Color(0xFFFFF1F6),
    List<Color>? cover,
    this.coverLabel = 'Swipe to reveal ✨',
    this.brush = 46,
    this.threshold = 0.55,
  }) : cover = cover ?? [const Color(0xFFC9A2FF), const Color(0xFFFF8FC0)];

  Map<String, dynamic> toJson() => {
        'text': hiddenText,
        'font': font,
        'fs': fontSize,
        'tc': textColor.toARGB32(),
        'bg': background.toARGB32(),
        'cover': cl2j(cover),
        'label': coverLabel,
        'brush': brush,
        'thr': threshold,
      };
  factory RevealData.fromJson(Map m) => RevealData(
        hiddenText: js(m, 'text', ''),
        font: js(m, 'font', 'Dancing Script'),
        fontSize: jd(m, 'fs', 56),
        textColor: jc(m, 'tc', Colors.pink),
        background: jc(m, 'bg', Colors.white),
        cover: jcl(m, 'cover', [Colors.purple, Colors.pink]),
        coverLabel: js(m, 'label', 'Swipe to reveal'),
        brush: jd(m, 'brush', 46),
        threshold: jd(m, 'thr', 0.55),
      );
}

class EnvelopeData {
  Color color;
  Color paper;
  Color seal;
  String message;
  String font;
  Color messageColor;
  String label;

  EnvelopeData({
    this.color = const Color(0xFFE8506E),
    this.paper = const Color(0xFFFFF8EE),
    this.seal = const Color(0xFFFFD36F),
    this.message = 'Happy Birthday!\nWishing you endless joy.',
    this.font = 'Dancing Script',
    this.messageColor = const Color(0xFF7A1033),
    this.label = 'Tap to open',
  });

  Map<String, dynamic> toJson() => {
        'c': color.toARGB32(),
        'p': paper.toARGB32(),
        's': seal.toARGB32(),
        'msg': message,
        'font': font,
        'mc': messageColor.toARGB32(),
        'label': label,
      };
  factory EnvelopeData.fromJson(Map m) => EnvelopeData(
        color: jc(m, 'c', Colors.red),
        paper: jc(m, 'p', Colors.white),
        seal: jc(m, 's', Colors.amber),
        message: js(m, 'msg', ''),
        font: js(m, 'font', 'Dancing Script'),
        messageColor: jc(m, 'mc', Colors.black),
        label: js(m, 'label', 'Tap to open'),
      );
}

class CandleData {
  int count;
  Color cake;
  Color frosting;
  List<Color> candles;
  Color flame;
  bool useMic;
  String label;
  String doneLabel;

  CandleData({
    this.count = 5,
    this.cake = const Color(0xFFF7B2C8),
    this.frosting = const Color(0xFFFFFFFF),
    List<Color>? candles,
    this.flame = const Color(0xFFFFB13B),
    this.useMic = true,
    this.label = 'Blow out the candles! 🎂',
    this.doneLabel = 'Make a wish ✨',
  }) : candles = candles ?? [const Color(0xFF7FD3FF), const Color(0xFFFFE36F), const Color(0xFFB98CFF)];

  Map<String, dynamic> toJson() => {
        'n': count,
        'cake': cake.toARGB32(),
        'frost': frosting.toARGB32(),
        'candles': cl2j(candles),
        'flame': flame.toARGB32(),
        'mic': useMic,
        'label': label,
        'done': doneLabel,
      };
  factory CandleData.fromJson(Map m) => CandleData(
        count: ji(m, 'n', 5),
        cake: jc(m, 'cake', Colors.pink),
        frosting: jc(m, 'frost', Colors.white),
        candles: jcl(m, 'candles', [Colors.blue]),
        flame: jc(m, 'flame', Colors.orange),
        useMic: jb(m, 'mic', true),
        label: js(m, 'label', ''),
        doneLabel: js(m, 'done', ''),
      );
}

// ---------------------------------------------------------------------------
// Layer
// ---------------------------------------------------------------------------

enum LayerType { text, image, shape, object3d, particles, reveal, envelope, candles }

class Layer {
  String id;
  String name;
  LayerType type;
  double x;
  double y;
  double width;
  double height;
  double rotation;
  double scale;
  double opacity;
  bool visible;
  bool locked;
  double inTime;
  double? outTime;
  Map<String, List<Keyframe>> tracks;
  List<AnimClip> clips;

  /// Label shown in Easy Mode for quick editing ("Recipient name").
  String? easyLabel;

  TextData? text;
  ImageData? image;
  ShapeData? shape;
  Object3DData? obj3d;
  ParticleConfig? particles;
  RevealData? reveal;
  EnvelopeData? envelope;
  CandleData? candles;

  Layer({
    String? id,
    required this.name,
    required this.type,
    this.x = 540,
    this.y = 540,
    this.width = 300,
    this.height = 300,
    this.rotation = 0,
    this.scale = 1,
    this.opacity = 1,
    this.visible = true,
    this.locked = false,
    this.inTime = 0,
    this.outTime,
    Map<String, List<Keyframe>>? tracks,
    List<AnimClip>? clips,
    this.easyLabel,
    this.text,
    this.image,
    this.shape,
    this.obj3d,
    this.particles,
    this.reveal,
    this.envelope,
    this.candles,
  })  : id = id ?? newId(),
        tracks = tracks ?? {},
        clips = clips ?? [];

  double baseValue(String prop) => switch (prop) {
        'x' => x,
        'y' => y,
        'scale' => scale,
        'rotation' => rotation,
        'opacity' => opacity,
        _ => 0,
      };

  void setBase(String prop, double v) {
    switch (prop) {
      case 'x':
        x = v;
      case 'y':
        y = v;
      case 'scale':
        scale = v;
      case 'rotation':
        rotation = v;
      case 'opacity':
        opacity = v;
    }
  }

  bool get isInteractive =>
      type == LayerType.reveal || type == LayerType.envelope || type == LayerType.candles;

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'type': type.name,
        'x': x,
        'y': y,
        'w': width,
        'h': height,
        'rot': rotation,
        'scale': scale,
        'op': opacity,
        'vis': visible,
        'lock': locked,
        'in': inTime,
        'out': outTime,
        'tracks': tracks.map((k, v) => MapEntry(k, v.map((e) => e.toJson()).toList())),
        'clips': clips.map((e) => e.toJson()).toList(),
        'easy': easyLabel,
        if (text != null) 'text': text!.toJson(),
        if (image != null) 'image': image!.toJson(),
        if (shape != null) 'shape': shape!.toJson(),
        if (obj3d != null) 'obj3d': obj3d!.toJson(),
        if (particles != null) 'particles': particles!.toJson(),
        if (reveal != null) 'reveal': reveal!.toJson(),
        if (envelope != null) 'envelope': envelope!.toJson(),
        if (candles != null) 'candles': candles!.toJson(),
      };

  factory Layer.fromJson(Map m) {
    Map? sub(String k) => m[k] as Map?;
    return Layer(
      id: js(m, 'id', newId()),
      name: js(m, 'name', 'Layer'),
      type: LayerType.values.firstWhere((t) => t.name == m['type'], orElse: () => LayerType.shape),
      x: jd(m, 'x', 540),
      y: jd(m, 'y', 540),
      width: jd(m, 'w', 300),
      height: jd(m, 'h', 300),
      rotation: jd(m, 'rot', 0),
      scale: jd(m, 'scale', 1),
      opacity: jd(m, 'op', 1),
      visible: jb(m, 'vis', true),
      locked: jb(m, 'lock', false),
      inTime: jd(m, 'in', 0),
      outTime: jdn(m, 'out'),
      tracks: ((m['tracks'] as Map?) ?? const {}).map((k, v) => MapEntry(
          k as String, (v as List).map((e) => Keyframe.fromJson(e as Map)).toList())),
      clips: ((m['clips'] as List?) ?? const []).map((e) => AnimClip.fromJson(e as Map)).toList(),
      easyLabel: m['easy'] as String?,
      text: sub('text') == null ? null : TextData.fromJson(sub('text')!),
      image: sub('image') == null ? null : ImageData.fromJson(sub('image')!),
      shape: sub('shape') == null ? null : ShapeData.fromJson(sub('shape')!),
      obj3d: sub('obj3d') == null ? null : Object3DData.fromJson(sub('obj3d')!),
      particles: sub('particles') == null ? null : ParticleConfig.fromJson(sub('particles')!),
      reveal: sub('reveal') == null ? null : RevealData.fromJson(sub('reveal')!),
      envelope: sub('envelope') == null ? null : EnvelopeData.fromJson(sub('envelope')!),
      candles: sub('candles') == null ? null : CandleData.fromJson(sub('candles')!),
    );
  }

  Layer duplicate() {
    final l = Layer.fromJson(toJson());
    l.id = newId();
    l.name = '$name copy';
    for (final c in l.clips) {
      c.id = newId();
    }
    for (final s in l.particles?.morphs ?? <MorphStep>[]) {
      s.id = newId();
    }
    return l;
  }
}

// ---------------------------------------------------------------------------
// Background & interactions
// ---------------------------------------------------------------------------

class BackgroundEffect {
  String id;
  String type;
  bool enabled;
  double intensity;
  double speed;
  List<Color> colors;

  /// Particle-driven effects keep a fully editable particle config.
  ParticleConfig? particles;

  BackgroundEffect({
    String? id,
    required this.type,
    this.enabled = true,
    this.intensity = 1,
    this.speed = 1,
    List<Color>? colors,
    this.particles,
  })  : id = id ?? newId(),
        colors = colors ?? [const Color(0xFF7B5CFF), const Color(0xFFFF5FA2), const Color(0xFF3FD0FF)];

  Map<String, dynamic> toJson() => {
        'id': id,
        'type': type,
        'on': enabled,
        'int': intensity,
        'speed': speed,
        'colors': cl2j(colors),
        if (particles != null) 'particles': particles!.toJson(),
      };
  factory BackgroundEffect.fromJson(Map m) => BackgroundEffect(
        id: js(m, 'id', newId()),
        type: js(m, 'type', 'stars'),
        enabled: jb(m, 'on', true),
        intensity: jd(m, 'int', 1),
        speed: jd(m, 'speed', 1),
        colors: jcl(m, 'colors', [Colors.white]),
        particles: m['particles'] == null ? null : ParticleConfig.fromJson(m['particles'] as Map),
      );
}

class BackgroundConfig {
  List<Color> colors;

  /// solid, linear, radial, sweep
  String gradient;
  double angle;

  /// none, rotate, hue, flow, pulse
  String animate;
  double animSpeed;
  String? imageAsset;
  String imageFit;
  double imageOpacity;
  String videoUrl;
  double videoOpacity;
  List<BackgroundEffect> effects;

  BackgroundConfig({
    List<Color>? colors,
    this.gradient = 'linear',
    this.angle = 135,
    this.animate = 'flow',
    this.animSpeed = 0.3,
    this.imageAsset,
    this.imageFit = 'cover',
    this.imageOpacity = 1,
    this.videoUrl = '',
    this.videoOpacity = 1,
    List<BackgroundEffect>? effects,
  })  : colors = colors ?? [const Color(0xFF14082E), const Color(0xFF3A0F5C), const Color(0xFF0B2A5C)],
        effects = effects ?? [];

  Map<String, dynamic> toJson() => {
        'colors': cl2j(colors),
        'grad': gradient,
        'angle': angle,
        'anim': animate,
        'aSpeed': animSpeed,
        'img': imageAsset,
        'imgFit': imageFit,
        'imgOp': imageOpacity,
        'video': videoUrl,
        'vidOp': videoOpacity,
        'effects': effects.map((e) => e.toJson()).toList(),
      };
  factory BackgroundConfig.fromJson(Map m) => BackgroundConfig(
        colors: jcl(m, 'colors', [Colors.black]),
        gradient: js(m, 'grad', 'linear'),
        angle: jd(m, 'angle', 135),
        animate: js(m, 'anim', 'flow'),
        animSpeed: jd(m, 'aSpeed', 0.3),
        imageAsset: m['img'] as String?,
        imageFit: js(m, 'imgFit', 'cover'),
        imageOpacity: jd(m, 'imgOp', 1),
        videoUrl: js(m, 'video', ''),
        videoOpacity: jd(m, 'vidOp', 1),
        effects: ((m['effects'] as List?) ?? const [])
            .map((e) => BackgroundEffect.fromJson(e as Map))
            .toList(),
      );
}

class InteractionConfig {
  /// none, hearts, petals, sparkles, confetti, stars, fireworks, bubbles
  String tapEffect;
  int tapCount;
  List<Color> tapColors;

  /// none, sparkles, hearts, glow, stars
  String trailEffect;
  List<Color> trailColors;

  /// auto or tap
  String startMode;
  String startLabel;

  /// Global multiplier for pointer -> particle reactions.
  double pointerForce;

  InteractionConfig({
    this.tapEffect = 'hearts',
    this.tapCount = 24,
    List<Color>? tapColors,
    this.trailEffect = 'sparkles',
    List<Color>? trailColors,
    this.startMode = 'auto',
    this.startLabel = 'Tap to open your surprise 💌',
    this.pointerForce = 1,
  })  : tapColors = tapColors ?? [const Color(0xFFFF4F8B), const Color(0xFFFF9EC4), const Color(0xFFFFD36F)],
        trailColors = trailColors ?? [const Color(0xFFFFF3B0), const Color(0xFFFFB3D9)];

  Map<String, dynamic> toJson() => {
        'tap': tapEffect,
        'tapN': tapCount,
        'tapC': cl2j(tapColors),
        'trail': trailEffect,
        'trailC': cl2j(trailColors),
        'start': startMode,
        'startLabel': startLabel,
        'force': pointerForce,
      };
  factory InteractionConfig.fromJson(Map m) => InteractionConfig(
        tapEffect: js(m, 'tap', 'hearts'),
        tapCount: ji(m, 'tapN', 24),
        tapColors: jcl(m, 'tapC', [Colors.pink]),
        trailEffect: js(m, 'trail', 'sparkles'),
        trailColors: jcl(m, 'trailC', [Colors.white]),
        startMode: js(m, 'start', 'auto'),
        startLabel: js(m, 'startLabel', 'Tap to open'),
        pointerForce: jd(m, 'force', 1),
      );
}

// ---------------------------------------------------------------------------
// Project
// ---------------------------------------------------------------------------

class Project {
  String id;
  String name;
  double width;
  double height;
  double duration;
  bool loop;

  /// contain or cover (how the stage fits the visitor's screen).
  String fit;

  /// auto, high, medium, low
  String quality;
  BackgroundConfig background;
  InteractionConfig interactions;
  List<Layer> layers;
  Map<String, Uint8List> assets;

  Project({
    String? id,
    this.name = 'Untitled greeting',
    this.width = 1080,
    this.height = 1080,
    this.duration = 12,
    this.loop = true,
    this.fit = 'contain',
    this.quality = 'auto',
    BackgroundConfig? background,
    InteractionConfig? interactions,
    List<Layer>? layers,
    Map<String, Uint8List>? assets,
  })  : id = id ?? newId(),
        background = background ?? BackgroundConfig(),
        interactions = interactions ?? InteractionConfig(),
        layers = layers ?? [],
        assets = assets ?? {};

  Layer? layerById(String? id) {
    if (id == null) return null;
    for (final l in layers) {
      if (l.id == id) return l;
    }
    return null;
  }

  String addAsset(Uint8List bytes) {
    final id = 'a${newId()}';
    assets[id] = bytes;
    return id;
  }

  Map<String, dynamic> toJson({bool includeAssets = false}) => {
        'format': 'sayt-greeting/1',
        'id': id,
        'name': name,
        'w': width,
        'h': height,
        'dur': duration,
        'loop': loop,
        'fit': fit,
        'quality': quality,
        'bg': background.toJson(),
        'inter': interactions.toJson(),
        'layers': layers.map((e) => e.toJson()).toList(),
        if (includeAssets) 'assets': assets.map((k, v) => MapEntry(k, base64Encode(v))),
      };

  factory Project.fromJson(Map m, {Map<String, Uint8List>? assets}) {
    final a = assets ??
        ((m['assets'] as Map?) ?? const {})
            .map((k, v) => MapEntry(k as String, base64Decode(v as String)));
    return Project(
      id: js(m, 'id', newId()),
      name: js(m, 'name', 'Untitled greeting'),
      width: jd(m, 'w', 1080),
      height: jd(m, 'h', 1080),
      duration: jd(m, 'dur', 12),
      loop: jb(m, 'loop', true),
      fit: js(m, 'fit', 'contain'),
      quality: js(m, 'quality', 'auto'),
      background: BackgroundConfig.fromJson((m['bg'] as Map?) ?? const {}),
      interactions: InteractionConfig.fromJson((m['inter'] as Map?) ?? const {}),
      layers: ((m['layers'] as List?) ?? const []).map((e) => Layer.fromJson(e as Map)).toList(),
      assets: Map.of(a),
    );
  }
}
