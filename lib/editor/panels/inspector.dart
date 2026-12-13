import 'package:flutter/material.dart';

import '../../engine/mesh3d.dart';
import '../../engine/presets.dart';
import '../../engine/shapes.dart';
import '../../engine/sprites.dart';
import '../../engine/targets.dart';
import '../../model/animation_eval.dart';
import '../../model/easing.dart';
import '../../model/project.dart';
import '../editor_controller.dart';
import '../io.dart';
import '../widgets/controls.dart';

IconData layerIcon(LayerType t) => switch (t) {
      LayerType.text => Icons.text_fields,
      LayerType.image => Icons.image_outlined,
      LayerType.shape => Icons.category_outlined,
      LayerType.object3d => Icons.view_in_ar,
      LayerType.particles => Icons.scatter_plot,
      LayerType.reveal => Icons.swipe,
      LayerType.envelope => Icons.mail_outline,
      LayerType.candles => Icons.cake_outlined,
    };

class FontRow extends StatelessWidget {
  const FontRow({super.key, required this.value, required this.onChanged});
  final String value;
  final ValueChanged<String> onChanged;

  @override
  Widget build(BuildContext context) {
    final items = {for (final f in fontChoices) f: f};
    if (!items.containsKey(value)) items[value] = '$value (custom)';
    items['__custom'] = 'Any Google Font…';
    return DropdownRow<String>(
      label: 'Font',
      value: value,
      items: items,
      onChanged: (v) async {
        if (v == '__custom') {
          final name = await askText(context, 'Google Font name', initial: value, hint: 'e.g. Lora, Bungee, Rubik Glitch');
          if (name != null && name.trim().isNotEmpty) onChanged(name.trim());
        } else {
          onChanged(v);
        }
      },
    );
  }
}

class LayerInspector extends StatelessWidget {
  const LayerInspector({super.key, required this.c, required this.l});
  final EditorController c;
  final Layer l;

  void _live() => c.changed();
  void _commit() => c.commit();

  Widget _anim(String prop, String label, double min, double max, {int dec = 0, String suffix = ''}) {
    final animated = c.isAnimated(l, prop);
    final hasKey = c.keyAt(l, prop) != null;
    return SliderRow(
      label: label,
      value: c.valueAt(l, prop),
      min: min,
      max: max,
      decimals: dec,
      suffix: suffix,
      onChanged: (v) => c.setProp(l, prop, v),
      onEnd: _commit,
      leading: Tooltip(
        message: hasKey ? 'Remove keyframe at playhead' : 'Add keyframe at playhead',
        child: InkWell(
          onTap: () => c.toggleKeyframe(l, prop),
          child: Padding(
            padding: const EdgeInsets.only(right: 6),
            child: Icon(hasKey ? Icons.diamond : Icons.diamond_outlined,
                size: 14, color: animated ? AppColors.accent : AppColors.muted),
          ),
        ),
      ),
    );
  }

  Widget _s(String label, double v, double min, double max, ValueChanged<double> set, {int dec = 0, String suffix = ''}) =>
      SliderRow(
        label: label,
        value: v,
        min: min,
        max: max,
        decimals: dec,
        suffix: suffix,
        onChanged: (n) {
          set(n);
          _live();
        },
        onEnd: _commit,
      );

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    return ListView(
      padding: const EdgeInsets.all(10),
      children: [
        Row(children: [
          Icon(layerIcon(l.type), size: 18, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(
            child: TextFieldRow(
              key: ValueKey('name${l.id}'),
              label: '',
              value: l.name,
              onChanged: (v) {
                l.name = v;
                _live();
              },
              onCommit: _commit,
            ),
          ),
          IconBtn(icon: Icons.copy, tooltip: 'Duplicate (Ctrl+D)', onTap: () => c.duplicateLayer(l.id)),
          IconBtn(icon: Icons.delete_outline, tooltip: 'Delete (Del)', onTap: () => c.deleteLayer(l.id)),
        ]),
        const SizedBox(height: 8),
        Section(title: 'Transform', icon: Icons.open_with, children: [
          _anim('x', 'X', -p.width * 0.5, p.width * 1.5),
          _anim('y', 'Y', -p.height * 0.5, p.height * 1.5),
          _s('Width', l.width, 8, p.width * 2, (v) => l.width = v),
          _s('Height', l.height, 8, p.height * 2, (v) => l.height = v),
          _anim('rotation', 'Rotation', -360, 360, suffix: '°'),
          _anim('scale', 'Scale', 0, 4, dec: 2),
          _anim('opacity', 'Opacity', 0, 1, dec: 2),
          Row(children: [
            Expanded(child: ToggleRow(label: 'Visible', value: l.visible, onChanged: (v) => c.edit(() => l.visible = v))),
            const SizedBox(width: 12),
            Expanded(child: ToggleRow(label: 'Locked', value: l.locked, onChanged: (v) => c.edit(() => l.locked = v))),
          ]),
          Wrap(spacing: 4, children: [
            IconBtn(icon: Icons.flip_to_front, tooltip: 'Bring to front', onTap: () => c.bringToFront(l.id)),
            IconBtn(icon: Icons.arrow_upward, tooltip: 'Forward', onTap: () => c.moveLayer(l.id, 1)),
            IconBtn(icon: Icons.arrow_downward, tooltip: 'Backward', onTap: () => c.moveLayer(l.id, -1)),
            IconBtn(icon: Icons.flip_to_back, tooltip: 'Send to back', onTap: () => c.sendToBack(l.id)),
            IconBtn(
                icon: Icons.center_focus_strong,
                tooltip: 'Center on canvas',
                onTap: () {
                  c.setProp(l, 'x', p.width / 2);
                  c.setProp(l, 'y', p.height / 2);
                  c.commit();
                }),
          ]),
        ]),
        Section(title: 'Timing', icon: Icons.schedule, initiallyOpen: false, children: [
          _s('Appears at', l.inTime, 0, p.duration, (v) => l.inTime = v, dec: 2, suffix: 's'),
          ToggleRow(
              label: 'Disappears',
              value: l.outTime != null,
              onChanged: (v) => c.edit(() => l.outTime = v ? p.duration : null)),
          if (l.outTime != null) _s('Disappears at', l.outTime!, 0, p.duration, (v) => l.outTime = v, dec: 2, suffix: 's'),
        ]),
        ..._typeSections(context),
        AnimationSection(c: c, l: l),
        const SizedBox(height: 40),
      ],
    );
  }

  List<Widget> _typeSections(BuildContext context) {
    switch (l.type) {
      case LayerType.text:
        final d = l.text!;
        return [
          Section(title: 'Text', icon: Icons.text_fields, children: [
            TextFieldRow(
              key: ValueKey('txt${l.id}'),
              label: 'Content',
              value: d.text,
              multiline: true,
              onChanged: (v) {
                d.text = v;
                _live();
              },
              onCommit: _commit,
            ),
            FontRow(value: d.font, onChanged: (v) => c.edit(() => d.font = v)),
            _s('Size', d.size, 8, 320, (v) => d.size = v),
            DropdownRow<int>(
              label: 'Weight',
              value: d.weight,
              items: {for (var w = 100; w <= 900; w += 100) w: '$w'},
              onChanged: (v) => c.edit(() => d.weight = v),
            ),
            ToggleRow(label: 'Italic', value: d.italic, onChanged: (v) => c.edit(() => d.italic = v)),
            ColorListRow(label: 'Fill (2+ = gradient)', colors: d.colors, onChanged: (v) => c.edit(() => d.colors = v)),
            _s('Letter spacing', d.letterSpacing, -10, 40, (v) => d.letterSpacing = v, dec: 1),
            _s('Line height', d.lineHeight, 0.6, 3, (v) => d.lineHeight = v, dec: 2),
            DropdownRow<String>(
              label: 'Align',
              value: d.align,
              items: const {'left': 'Left', 'center': 'Center', 'right': 'Right'},
              onChanged: (v) => c.edit(() => d.align = v),
            ),
            _s('Outline', d.strokeWidth, 0, 20, (v) => d.strokeWidth = v, dec: 1),
            if (d.strokeWidth > 0) ColorRow(label: 'Outline colour', color: d.strokeColor, onChanged: (v) => c.edit(() => d.strokeColor = v)),
            _s('Glow', d.glow, 0, 80, (v) => d.glow = v),
            if (d.glow > 0) ColorRow(label: 'Glow colour', color: d.glowColor, onChanged: (v) => c.edit(() => d.glowColor = v)),
            ToggleRow(label: 'Scale text with box', value: d.fitBox, onChanged: (v) => c.edit(() => d.fitBox = v)),
          ]),
        ];
      case LayerType.image:
        final d = l.image!;
        return [
          Section(title: 'Image', icon: Icons.image_outlined, children: [
            FilledButton.tonalIcon(
              onPressed: () async {
                final b = await pickImageBytes();
                if (b != null) c.edit(() => d.assetId = c.project.addAsset(b));
              },
              icon: const Icon(Icons.upload, size: 16),
              label: const Text('Replace image'),
            ),
            DropdownRow<String>(
              label: 'Fit',
              value: d.fit,
              items: const {'cover': 'Cover', 'contain': 'Contain', 'fill': 'Stretch'},
              onChanged: (v) => c.edit(() => d.fit = v),
            ),
            _s('Corner radius', d.radius, 0, 500, (v) => d.radius = v),
            _s('Glow', d.glow, 0, 100, (v) => d.glow = v),
            if (d.glow > 0) ColorRow(label: 'Glow colour', color: d.glowColor, onChanged: (v) => c.edit(() => d.glowColor = v)),
          ]),
        ];
      case LayerType.shape:
        final d = l.shape!;
        return [
          Section(title: 'Shape', icon: Icons.category_outlined, children: [
            DropdownRow<String>(
              label: 'Shape',
              value: d.kind,
              items: {for (final k in shapeKinds) k.id: k.label},
              onChanged: (v) => c.edit(() => d.kind = v),
            ),
            if (d.kind == 'svg') ...[
              TextFieldRow(
                key: ValueKey('svg${l.id}'),
                label: 'SVG markup or path data',
                value: d.svg,
                multiline: true,
                hint: '<svg>…</svg> or M10 10 L 90 10 …',
                onChanged: (v) {
                  d.svg = v;
                  _live();
                },
                onCommit: _commit,
              ),
              Align(
                alignment: Alignment.centerLeft,
                child: TextButton.icon(
                  onPressed: () async {
                    final s = await pickSvgText();
                    if (s != null) c.edit(() => d.svg = s);
                  },
                  icon: const Icon(Icons.upload_file, size: 16),
                  label: const Text('Upload .svg'),
                ),
              ),
            ],
            ColorListRow(label: 'Fill (2+ = gradient)', colors: d.fill, onChanged: (v) => c.edit(() => d.fill = v)),
            if (d.fill.length > 1) ...[
              DropdownRow<String>(
                label: 'Gradient',
                value: d.gradient,
                items: const {'linear': 'Linear', 'radial': 'Radial', 'sweep': 'Sweep'},
                onChanged: (v) => c.edit(() => d.gradient = v),
              ),
              _s('Angle', d.gradientAngle, 0, 360, (v) => d.gradientAngle = v, suffix: '°'),
            ],
            ColorRow(label: 'Accent', color: d.accent, onChanged: (v) => c.edit(() => d.accent = v)),
            if (const ['polygon', 'star', 'flower'].contains(d.kind)) _s('Points / sides', d.sides.toDouble(), 3, 24, (v) => d.sides = v.round()),
            if (const ['star', 'ring', 'moon'].contains(d.kind)) _s('Inner ratio', d.inner, 0.05, 0.95, (v) => d.inner = v, dec: 2),
            if (d.kind == 'rect') _s('Corner radius', d.radius, 0, 400, (v) => d.radius = v),
            _s('Outline', d.strokeWidth, 0, 30, (v) => d.strokeWidth = v, dec: 1),
            if (d.strokeWidth > 0) ColorRow(label: 'Outline colour', color: d.stroke, onChanged: (v) => c.edit(() => d.stroke = v)),
            _s('Glow', d.glow, 0, 80, (v) => d.glow = v),
          ]),
        ];
      case LayerType.object3d:
        final d = l.obj3d!;
        return [
          Section(title: '3D object', icon: Icons.view_in_ar, children: [
            DropdownRow<String>(
                label: 'Mesh', value: d.mesh, items: {for (final m in meshKinds) m.$1: m.$2}, onChanged: (v) => c.edit(() => d.mesh = v)),
            DropdownRow<String>(
                label: 'Render',
                value: d.mode,
                items: const {'solid': 'Solid (shaded)', 'wire': 'Wireframe', 'points': 'Point cloud', 'glow': 'Neon glow'},
                onChanged: (v) => c.edit(() => d.mode = v)),
            ColorRow(label: 'Colour', color: d.color, onChanged: (v) => c.edit(() => d.color = v)),
            ColorRow(label: 'Colour 2', color: d.color2, onChanged: (v) => c.edit(() => d.color2 = v)),
            _s('Spin X', d.spinX, -360, 360, (v) => d.spinX = v, suffix: '°/s'),
            _s('Spin Y', d.spinY, -360, 360, (v) => d.spinY = v, suffix: '°/s'),
            _s('Spin Z', d.spinZ, -360, 360, (v) => d.spinZ = v, suffix: '°/s'),
            _s('Tilt X', d.tiltX, -180, 180, (v) => d.tiltX = v, suffix: '°'),
            _s('Tilt Y', d.tiltY, -180, 180, (v) => d.tiltY = v, suffix: '°'),
            _s('Light', d.light, 0, 2, (v) => d.light = v, dec: 2),
          ]),
        ];
      case LayerType.particles:
        return [
          ParticleSections(c: c, cfg: l.particles!, owner: l.id),
          MorphSection(c: c, cfg: l.particles!),
        ];
      case LayerType.reveal:
        final d = l.reveal!;
        return [
          Section(title: 'Swipe to reveal', icon: Icons.swipe, children: [
            TextFieldRow(
                key: ValueKey('rv${l.id}'),
                label: 'Hidden message',
                value: d.hiddenText,
                multiline: true,
                onChanged: (v) {
                  d.hiddenText = v;
                  _live();
                },
                onCommit: _commit),
            FontRow(value: d.font, onChanged: (v) => c.edit(() => d.font = v)),
            _s('Font size', d.fontSize, 12, 160, (v) => d.fontSize = v),
            ColorRow(label: 'Text colour', color: d.textColor, onChanged: (v) => c.edit(() => d.textColor = v)),
            ColorRow(label: 'Card colour', color: d.background, onChanged: (v) => c.edit(() => d.background = v)),
            ColorListRow(label: 'Cover', colors: d.cover, onChanged: (v) => c.edit(() => d.cover = v)),
            TextFieldRow(
                key: ValueKey('rvl${l.id}'),
                label: 'Cover label',
                value: d.coverLabel,
                onChanged: (v) {
                  d.coverLabel = v;
                  _live();
                },
                onCommit: _commit),
            _s('Brush size', d.brush, 10, 160, (v) => d.brush = v),
            _s('Reveal at', d.threshold, 0.1, 0.95, (v) => d.threshold = v, dec: 2),
          ]),
        ];
      case LayerType.envelope:
        final d = l.envelope!;
        return [
          Section(title: 'Envelope', icon: Icons.mail_outline, children: [
            TextFieldRow(
                key: ValueKey('env${l.id}'),
                label: 'Letter message',
                value: d.message,
                multiline: true,
                onChanged: (v) {
                  d.message = v;
                  _live();
                },
                onCommit: _commit),
            FontRow(value: d.font, onChanged: (v) => c.edit(() => d.font = v)),
            ColorRow(label: 'Message', color: d.messageColor, onChanged: (v) => c.edit(() => d.messageColor = v)),
            ColorRow(label: 'Envelope', color: d.color, onChanged: (v) => c.edit(() => d.color = v)),
            ColorRow(label: 'Paper', color: d.paper, onChanged: (v) => c.edit(() => d.paper = v)),
            ColorRow(label: 'Seal', color: d.seal, onChanged: (v) => c.edit(() => d.seal = v)),
            TextFieldRow(
                key: ValueKey('envl${l.id}'),
                label: 'Hint label',
                value: d.label,
                onChanged: (v) {
                  d.label = v;
                  _live();
                },
                onCommit: _commit),
          ]),
        ];
      case LayerType.candles:
        final d = l.candles!;
        return [
          Section(title: 'Birthday candles', icon: Icons.cake_outlined, children: [
            _s('Candles', d.count.toDouble(), 1, 12, (v) => d.count = v.round()),
            ToggleRow(label: 'Blow into microphone (web)', value: d.useMic, onChanged: (v) => c.edit(() => d.useMic = v)),
            ColorRow(label: 'Cake', color: d.cake, onChanged: (v) => c.edit(() => d.cake = v)),
            ColorRow(label: 'Frosting', color: d.frosting, onChanged: (v) => c.edit(() => d.frosting = v)),
            ColorListRow(label: 'Candles', colors: d.candles, onChanged: (v) => c.edit(() => d.candles = v)),
            ColorRow(label: 'Flame', color: d.flame, onChanged: (v) => c.edit(() => d.flame = v)),
            TextFieldRow(
                key: ValueKey('cl${l.id}'),
                label: 'Label',
                value: d.label,
                onChanged: (v) {
                  d.label = v;
                  _live();
                },
                onCommit: _commit),
            TextFieldRow(
                key: ValueKey('cd${l.id}'),
                label: 'After blowing',
                value: d.doneLabel,
                onChanged: (v) {
                  d.doneLabel = v;
                  _live();
                },
                onCommit: _commit),
          ]),
        ];
    }
  }
}

// ---------------------------------------------------------------------------
// Particles
// ---------------------------------------------------------------------------

class ParticleSections extends StatelessWidget {
  const ParticleSections({super.key, required this.c, required this.cfg, required this.owner, this.compact = false});
  final EditorController c;
  final ParticleConfig cfg;
  final String owner;
  final bool compact;

  Widget _s(String label, double v, double min, double max, ValueChanged<double> set, {int dec = 0, String suffix = ''}) =>
      SliderRow(
        label: label,
        value: v,
        min: min,
        max: max,
        decimals: dec,
        suffix: suffix,
        onChanged: (n) {
          set(n);
          c.changed();
        },
        onEnd: c.commit,
      );

  @override
  Widget build(BuildContext context) {
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Section(title: 'Particle style', icon: Icons.auto_awesome, children: [
        const Text('Apply a starting style (keeps your morph steps):', style: TextStyle(fontSize: 11, color: AppColors.muted)),
        const SizedBox(height: 6),
        ChipSelect(
          options: {for (final p in particlePresets) p.id: p.label},
          icons: {for (final p in particlePresets) p.id: p.icon},
          selected: const {},
          onTap: (id) => c.edit(() => applyPresetKeepMorphs(cfg, id)),
        ),
        const SizedBox(height: 10),
        const Text('Particle shapes (mix any):', style: TextStyle(fontSize: 11, color: AppColors.muted)),
        const SizedBox(height: 6),
        ChipSelect(
          options: {for (final s in sprites) s.id: s.label},
          selected: cfg.sprites.toSet(),
          onTap: (id) => c.edit(() {
            if (cfg.sprites.contains(id)) {
              if (cfg.sprites.length > 1) cfg.sprites.remove(id);
            } else {
              cfg.sprites.add(id);
            }
          }),
        ),
      ]),
      Section(title: 'Appearance', icon: Icons.palette_outlined, children: [
        _s('Quantity', cfg.count.toDouble(), 1, 20000, (v) => cfg.count = v.round()),
        _s('Size', cfg.size, 1, 200, (v) => cfg.size = v, dec: 1),
        _s('Size variety', cfg.sizeVar, 0, 1, (v) => cfg.sizeVar = v, dec: 2),
        ColorListRow(label: 'Colours', colors: cfg.colors, onChanged: (v) => c.edit(() => cfg.colors = v), maxCount: 12),
        _s('Opacity', cfg.opacity, 0, 1, (v) => cfg.opacity = v, dec: 2),
        _s('Glow', cfg.glow, 0, 1, (v) => cfg.glow = v, dec: 2),
        _s('Twinkle', cfg.twinkle, 0, 1, (v) => cfg.twinkle = v, dec: 2),
        DropdownRow<String>(
          label: 'Size over life',
          value: cfg.sizeOverLife,
          items: const {'constant': 'Constant', 'grow': 'Grow', 'shrink': 'Shrink', 'pulse': 'Pulse'},
          onChanged: (v) => c.edit(() => cfg.sizeOverLife = v),
        ),
        ToggleRow(label: 'Additive (light) blending', value: cfg.additive, onChanged: (v) => c.edit(() => cfg.additive = v)),
      ]),
      Section(title: 'Motion', icon: Icons.air, initiallyOpen: !compact, children: [
        DropdownRow<String>(
          label: 'Emit from',
          value: cfg.emitter,
          items: const {
            'area': 'Whole area',
            'top': 'Top edge',
            'bottom': 'Bottom edge',
            'left': 'Left edge',
            'right': 'Right edge',
            'center': 'Centre point',
            'ring': 'Ring',
          },
          onChanged: (v) => c.edit(() => cfg.emitter = v),
        ),
        _s('Speed', cfg.speed, 0, 1200, (v) => cfg.speed = v),
        _s('Speed variety', cfg.speedVar, 0, 1, (v) => cfg.speedVar = v, dec: 2),
        _s('Direction', cfg.direction, -180, 180, (v) => cfg.direction = v, suffix: '°'),
        _s('Spread', cfg.spread, 0, 360, (v) => cfg.spread = v, suffix: '°'),
        _s('Gravity', cfg.gravity, -1200, 1200, (v) => cfg.gravity = v),
        _s('Turbulence', cfg.turbulence, 0, 3, (v) => cfg.turbulence = v, dec: 2),
        _s('Swirl', cfg.swirl, -3, 3, (v) => cfg.swirl = v, dec: 2),
        _s('Rotation', cfg.rotationSpeed, -720, 720, (v) => cfg.rotationSpeed = v, suffix: '°/s'),
        _s('Duration (life)', cfg.lifetime, 0.2, 40, (v) => cfg.lifetime = v, dec: 1, suffix: 's'),
        _s('Life variety', cfg.lifeVar, 0, 1, (v) => cfg.lifeVar = v, dec: 2),
        _s('Density', cfg.density, 0.05, 1, (v) => cfg.density = v, dec: 2),
        _s('Floor bounce', cfg.bounce, 0, 1, (v) => cfg.bounce = v, dec: 2),
      ]),
      Section(title: '3D depth', icon: Icons.threed_rotation, initiallyOpen: false, children: [
        _s('Depth', cfg.depth, 0, 1, (v) => cfg.depth = v, dec: 2),
        _s('3D spin', cfg.spin3d, -180, 180, (v) => cfg.spin3d = v, suffix: '°/s'),
        _s('3D tilt', cfg.tilt3d, -90, 90, (v) => cfg.tilt3d = v, suffix: '°'),
      ]),
      Section(title: 'Interaction', icon: Icons.touch_app_outlined, initiallyOpen: false, children: [
        DropdownRow<String>(
          label: 'On pointer',
          value: cfg.interactionMode,
          items: const {'repel': 'Scatter away', 'attract': 'Attract', 'swirl': 'Swirl', 'none': 'Ignore'},
          onChanged: (v) => c.edit(() => cfg.interactionMode = v),
        ),
        _s('Sensitivity', cfg.interaction, 0, 3, (v) => cfg.interaction = v, dec: 2),
      ]),
    ]);
  }
}

class MorphSection extends StatelessWidget {
  const MorphSection({super.key, required this.c, required this.cfg});
  final EditorController c;
  final ParticleConfig cfg;

  @override
  Widget build(BuildContext context) {
    final steps = List.of(cfg.morphs)..sort((a, b) => a.time.compareTo(b.time));
    return Section(
      title: 'Particle morphing (${steps.length})',
      icon: Icons.transform,
      children: [
        const Text(
          'Particles transform into shapes at set times. Use "Release" to scatter them back.',
          style: TextStyle(fontSize: 11, color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        for (var i = 0; i < steps.length; i++) _StepCard(c: c, cfg: cfg, step: steps[i], index: i),
        Wrap(spacing: 8, runSpacing: 6, children: [
          FilledButton.tonalIcon(
            onPressed: () => c.edit(() {
              final last = steps.isEmpty ? null : steps.last;
              final t = last == null ? 0.5 : (last.time + last.duration + 1.5);
              cfg.morphs.add(MorphStep(time: t.clamp(0, c.project.duration - 0.5), target: MorphTarget(kind: 'heart')));
            }),
            icon: const Icon(Icons.add, size: 16),
            label: const Text('Add morph step'),
          ),
          if (cfg.formationSpin != 0 || steps.isNotEmpty) ...[
            SizedBox(
              width: 280,
              child: SliderRow(
                label: 'Formation wobble',
                value: cfg.formationJitter,
                min: 0,
                max: 12,
                decimals: 1,
                onChanged: (v) {
                  cfg.formationJitter = v;
                  c.changed();
                },
                onEnd: c.commit,
              ),
            ),
            SizedBox(
              width: 280,
              child: SliderRow(
                label: 'Formation spin',
                value: cfg.formationSpin,
                min: -180,
                max: 180,
                suffix: '°/s',
                onChanged: (v) {
                  cfg.formationSpin = v;
                  c.changed();
                },
                onEnd: c.commit,
              ),
            ),
          ],
        ]),
      ],
    );
  }
}

class _StepCard extends StatelessWidget {
  const _StepCard({required this.c, required this.cfg, required this.step, required this.index});
  final EditorController c;
  final ParticleConfig cfg;
  final MorphStep step;
  final int index;

  Widget _s(String label, double v, double min, double max, ValueChanged<double> set, {int dec = 0, String suffix = ''}) =>
      SliderRow(
        label: label,
        value: v,
        min: min,
        max: max,
        decimals: dec,
        suffix: suffix,
        onChanged: (n) {
          set(n);
          c.changed();
        },
        onEnd: c.commit,
      );

  @override
  Widget build(BuildContext context) {
    final t = step.target;
    final raster = !const ['none', 'sphere', 'torus', 'helix', 'cube', 'heart3d', 'galaxy'].contains(t.kind);
    final loading = TargetLibrary.isLoading(t);
    final selected = c.selectedStepId == step.id;
    return AnimatedContainer(
      duration: const Duration(milliseconds: 200),
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: selected ? AppColors.accent : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
            decoration: BoxDecoration(color: AppColors.accent2.withValues(alpha: 0.25), borderRadius: BorderRadius.circular(10)),
            child: Text('${index + 1}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text('${step.transition} → ${targetKinds.firstWhere((k) => k.id == t.kind, orElse: () => targetKinds.first).label}',
                style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600), overflow: TextOverflow.ellipsis),
          ),
          if (loading) const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2)),
          IconBtn(
            icon: Icons.play_arrow,
            tooltip: 'Preview this step',
            onTap: () {
              c.selectedStepId = step.id;
              c.seek((step.time - 0.3).clamp(0, c.project.duration));
              c.clock.play();
            },
          ),
          IconBtn(icon: Icons.delete_outline, tooltip: 'Remove step', onTap: () => c.edit(() => cfg.morphs.remove(step))),
        ]),
        _s('Start at', step.time, 0, c.project.duration, (v) => step.time = v, dec: 2, suffix: 's'),
        _s('Duration', step.duration, 0.05, 10, (v) => step.duration = v, dec: 2, suffix: 's'),
        DropdownRow<String>(
          label: 'Transition',
          value: step.transition,
          items: {for (final tr in transitions) tr: tr[0].toUpperCase() + tr.substring(1)},
          onChanged: (v) => c.edit(() => step.transition = v),
        ),
        _s('Stagger', step.stagger, 0, 0.9, (v) => step.stagger = v, dec: 2),
        DropdownRow<String>(
          label: 'Form into',
          value: t.kind,
          items: {for (final k in targetKinds) k.id: '${k.group} · ${k.label}'},
          onChanged: (v) async {
            if (v == 'image' && t.assetId == null) {
              final b = await pickImageBytes();
              if (b == null) return;
              c.edit(() {
                t.assetId = c.project.addAsset(b);
                t.kind = 'image';
                t.threshold = 0.5;
                step.useTargetColors = true;
              });
              return;
            }
            c.edit(() => t.kind = v);
          },
        ),
        if (t.kind == 'text') ...[
          TextFieldRow(
            key: ValueKey('mt${step.id}'),
            label: 'Text (names, wishes, emoji…)',
            value: t.text,
            multiline: true,
            onChanged: (v) {
              t.text = v;
              c.changed();
            },
            onCommit: c.commit,
          ),
          FontRow(value: t.font, onChanged: (v) => c.edit(() => t.font = v)),
          DropdownRow<int>(
            label: 'Weight',
            value: t.weight,
            items: {for (var w = 100; w <= 900; w += 100) w: '$w'},
            onChanged: (v) => c.edit(() => t.weight = v),
          ),
        ],
        if (t.kind == 'image')
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final b = await pickImageBytes();
                if (b != null) c.edit(() => t.assetId = c.project.addAsset(b));
              },
              icon: const Icon(Icons.upload, size: 16),
              label: Text(t.assetId == null ? 'Upload image / silhouette' : 'Replace image'),
            ),
          ),
        if (t.kind == 'svg') ...[
          TextFieldRow(
            key: ValueKey('ms${step.id}'),
            label: 'SVG markup or path data',
            value: t.svg,
            multiline: true,
            onChanged: (v) {
              t.svg = v;
              c.changed();
            },
            onCommit: c.commit,
          ),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () async {
                final s = await pickSvgText();
                if (s != null) c.edit(() => t.svg = s);
              },
              icon: const Icon(Icons.upload_file, size: 16),
              label: const Text('Upload .svg'),
            ),
          ),
        ],
        if (t.kind != 'none') _s('Scale', t.scale, 0.1, 2, (v) => t.scale = v, dec: 2),
        if (raster) ToggleRow(label: 'Outline only', value: t.outline, onChanged: (v) => c.edit(() => t.outline = v)),
        if (t.kind == 'image') ...[
          _s('Threshold (0 = full photo)', t.threshold, 0, 1, (v) => t.threshold = v, dec: 2),
          ToggleRow(label: 'Invert', value: t.invert, onChanged: (v) => c.edit(() => t.invert = v)),
        ],
        if (t.kind != 'none')
          ToggleRow(
              label: 'Use shape / image colours', value: step.useTargetColors, onChanged: (v) => c.edit(() => step.useTargetColors = v)),
      ]),
    );
  }
}

// ---------------------------------------------------------------------------
// Animation: clips + keyframes
// ---------------------------------------------------------------------------

class AnimationSection extends StatelessWidget {
  const AnimationSection({super.key, required this.c, required this.l});
  final EditorController c;
  final Layer l;

  static String _kindIcon(String kind) => switch (kind) { 'entrance' => '▶', 'exit' => '◀', _ => '✦' };

  Map<String, String> get _effectItems => {for (final e in clipEffects) e.id: '${_kindIcon(e.kind)}  ${e.label}'};

  Map<String, String> _easingItems(String current) {
    final m = {for (final e in easingNames) e: e};
    if (!m.containsKey(current)) m[current] = current;
    m['__custom'] = 'Custom cubic-bezier…';
    return m;
  }

  @override
  Widget build(BuildContext context) {
    final props = animatableProps.where((p) => c.isAnimated(l, p)).toList();
    return Section(title: 'Animations & keyframes', icon: Icons.animation, children: [
      const Text('Effect clips run in the order below; drag them on the timeline too.',
          style: TextStyle(fontSize: 11, color: AppColors.muted)),
      const SizedBox(height: 8),
      for (var i = 0; i < l.clips.length; i++) _clipCard(context, l.clips[i], i),
      Wrap(spacing: 8, runSpacing: 6, children: [
        PopupMenuButton<String>(
          color: AppColors.panel2,
          tooltip: 'Add animation',
          itemBuilder: (_) => [
            for (final kind in ['entrance', 'emphasis', 'exit']) ...[
              PopupMenuItem<String>(enabled: false, height: 28, child: Text(kind.toUpperCase(), style: const TextStyle(fontSize: 11, color: AppColors.muted))),
              for (final e in clipEffects.where((e) => e.kind == kind)) PopupMenuItem(value: e.id, height: 34, child: Text(e.label)),
            ],
          ],
          onSelected: (id) => c.edit(() {
            final kind = effectInfo(id).kind;
            final start = kind == 'exit' ? (c.project.duration - 1).clamp(0, 999).toDouble() : c.clock.t;
            final clip = AnimClip(
              effect: id,
              start: start,
              duration: kind == 'emphasis' ? 1.6 : 0.8,
              easing: kind == 'emphasis' ? 'linear' : 'easeOutCubic',
              loop: kind == 'emphasis',
            );
            l.clips.add(clip);
            c.selectedClipId = clip.id;
          }),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(color: AppColors.accent.withValues(alpha: 0.15), borderRadius: BorderRadius.circular(20)),
            child: const Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(Icons.add, size: 16, color: AppColors.accent),
              SizedBox(width: 4),
              Text('Add animation', style: TextStyle(fontSize: 12)),
            ]),
          ),
        ),
        if (l.clips.length > 1)
          TextButton.icon(
            onPressed: () => c.edit(() {
              var t = l.clips.first.start;
              for (final clip in l.clips) {
                clip.start = t;
                t += clip.duration;
              }
            }),
            icon: const Icon(Icons.linear_scale, size: 16),
            label: const Text('Chain in order'),
          ),
      ]),
      const Divider(height: 24, color: AppColors.border),
      const Text('Keyframes', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600)),
      const SizedBox(height: 4),
      const Text('Click a ◇ next to a Transform property to key it at the playhead. Then move the playhead and change the value.',
          style: TextStyle(fontSize: 11, color: AppColors.muted)),
      for (final prop in props) ...[
        const SizedBox(height: 8),
        Row(children: [
          Text(prop, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: AppColors.accent)),
          const Spacer(),
          TextButton(onPressed: () => c.clearTrack(l, prop), child: const Text('Clear', style: TextStyle(fontSize: 11))),
        ]),
        for (final k in l.tracks[prop]!) _keyRow(context, prop, k),
      ],
    ]);
  }

  Widget _clipCard(BuildContext context, AnimClip clip, int i) {
    final info = effectInfo(clip.effect);
    final sel = c.selectedClipId == clip.id;
    Widget s(String label, double v, double min, double max, ValueChanged<double> set, {int dec = 2, String suffix = ''}) => SliderRow(
          label: label,
          value: v,
          min: min,
          max: max,
          decimals: dec,
          suffix: suffix,
          onChanged: (n) {
            set(n);
            c.changed();
          },
          onEnd: c.commit,
        );
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: AppColors.panel,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: sel ? AppColors.accent : AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Expanded(
            child: DropdownRow<String>(
              label: info.kind,
              value: clip.effect,
              items: _effectItems,
              onChanged: (v) => c.edit(() {
                clip.effect = v;
                clip.loop = effectInfo(v).kind == 'emphasis' && clip.loop;
              }),
            ),
          ),
          IconBtn(
              icon: Icons.arrow_upward,
              size: 16,
              tooltip: 'Earlier in order',
              onTap: i == 0 ? null : () => c.edit(() => l.clips.insert(i - 1, l.clips.removeAt(i)))),
          IconBtn(
              icon: Icons.arrow_downward,
              size: 16,
              tooltip: 'Later in order',
              onTap: i == l.clips.length - 1 ? null : () => c.edit(() => l.clips.insert(i + 1, l.clips.removeAt(i)))),
          IconBtn(icon: Icons.close, size: 16, tooltip: 'Remove', onTap: () => c.edit(() => l.clips.remove(clip))),
        ]),
        s('Start', clip.start, 0, c.project.duration, (v) => clip.start = v, suffix: 's'),
        s('Duration', clip.duration, 0.05, 10, (v) => clip.duration = v, suffix: 's'),
        DropdownRow<String>(
          label: 'Easing',
          value: clip.easing,
          items: _easingItems(clip.easing),
          onChanged: (v) async {
            if (v == '__custom') {
              final s = await askText(context, 'Custom easing', initial: 'cubic(0.2, 0.8, 0.2, 1)', hint: 'cubic(x1, y1, x2, y2)');
              if (s != null && s.isNotEmpty) c.edit(() => clip.easing = s);
            } else {
              c.edit(() => clip.easing = v);
            }
          },
        ),
        s('Intensity', clip.intensity, 0, 3, (v) => clip.intensity = v),
        if (info.kind == 'emphasis') ToggleRow(label: 'Repeat until layer ends', value: clip.loop, onChanged: (v) => c.edit(() => clip.loop = v)),
      ]),
    );
  }

  Widget _keyRow(BuildContext context, String prop, Keyframe k) {
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        const Icon(Icons.diamond, size: 12, color: AppColors.accent),
        const SizedBox(width: 6),
        SizedBox(
          width: 64,
          child: NumberField(
            value: k.time,
            decimals: 2,
            suffix: 's',
            onSubmitted: (v) => c.edit(() {
              k.time = v.clamp(0, c.project.duration);
              sortTracks(l);
            }),
          ),
        ),
        const SizedBox(width: 6),
        SizedBox(width: 70, child: NumberField(value: k.value, decimals: 2, onSubmitted: (v) => c.edit(() => k.value = v))),
        const SizedBox(width: 6),
        Expanded(
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: easingNames.contains(k.easing) ? k.easing : 'easeInOut',
              isExpanded: true,
              isDense: true,
              dropdownColor: AppColors.panel2,
              style: const TextStyle(fontSize: 11, color: AppColors.text),
              items: [for (final e in easingNames) DropdownMenuItem(value: e, child: Text(e))],
              onChanged: (v) => c.edit(() => k.easing = v ?? k.easing),
            ),
          ),
        ),
        IconBtn(
            icon: Icons.my_location,
            size: 14,
            tooltip: 'Jump to keyframe',
            onTap: () {
              c.clock.pause();
              c.seek(k.time);
            }),
        IconBtn(
            icon: Icons.close,
            size: 14,
            tooltip: 'Delete keyframe',
            onTap: () => c.edit(() {
                  final tr = l.tracks[prop]!;
                  tr.remove(k);
                  if (tr.isEmpty) l.tracks.remove(prop);
                })),
      ]),
    );
  }
}
