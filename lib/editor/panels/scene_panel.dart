import 'package:flutter/material.dart';

import '../../engine/presets.dart';
import '../../model/project.dart';
import '../editor_controller.dart';
import '../io.dart';
import '../widgets/controls.dart';
import 'inspector.dart';

class ScenePanel extends StatelessWidget {
  const ScenePanel({super.key, required this.c});
  final EditorController c;

  @override
  Widget build(BuildContext context) {
    return ListView(padding: const EdgeInsets.all(10), children: [
      BackgroundSection(c: c),
      InteractionsSection(c: c),
      ProjectSection(c: c),
      const SizedBox(height: 40),
    ]);
  }
}

class BackgroundSection extends StatelessWidget {
  const BackgroundSection({super.key, required this.c});
  final EditorController c;

  Widget _s(String label, double v, double min, double max, ValueChanged<double> set, {int dec = 2, String suffix = ''}) =>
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
    final bg = c.project.background;
    return Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
      Section(title: 'Background', icon: Icons.wallpaper, children: [
        DropdownRow<String>(
          label: 'Fill',
          value: bg.gradient,
          items: const {'solid': 'Solid colour', 'linear': 'Linear gradient', 'radial': 'Radial gradient', 'sweep': 'Sweep gradient'},
          onChanged: (v) => c.edit(() => bg.gradient = v),
        ),
        ColorListRow(label: 'Colours', colors: bg.colors, onChanged: (v) => c.edit(() => bg.colors = v), maxCount: 10),
        if (bg.gradient == 'linear' || bg.gradient == 'sweep') _s('Angle', bg.angle, 0, 360, (v) => bg.angle = v, dec: 0, suffix: '°'),
        DropdownRow<String>(
          label: 'Animate',
          value: bg.animate,
          items: const {'none': 'Static', 'flow': 'Flow', 'rotate': 'Rotate', 'hue': 'Colour shift', 'pulse': 'Pulse'},
          onChanged: (v) => c.edit(() => bg.animate = v),
        ),
        if (bg.animate != 'none') _s('Speed', bg.animSpeed, 0, 3, (v) => bg.animSpeed = v),
      ]),
      Section(title: 'Image & video background', icon: Icons.perm_media_outlined, initiallyOpen: false, children: [
        Wrap(spacing: 8, children: [
          FilledButton.tonalIcon(
            onPressed: () async {
              final b = await pickImageBytes();
              if (b != null) c.edit(() => bg.imageAsset = c.project.addAsset(b));
            },
            icon: const Icon(Icons.image, size: 16),
            label: Text(bg.imageAsset == null ? 'Upload image' : 'Replace image'),
          ),
          if (bg.imageAsset != null)
            TextButton(onPressed: () => c.edit(() => bg.imageAsset = null), child: const Text('Remove')),
        ]),
        if (bg.imageAsset != null) ...[
          DropdownRow<String>(
            label: 'Fit',
            value: bg.imageFit,
            items: const {'cover': 'Cover', 'contain': 'Contain'},
            onChanged: (v) => c.edit(() => bg.imageFit = v),
          ),
          _s('Opacity', bg.imageOpacity, 0, 1, (v) => bg.imageOpacity = v),
        ],
        const SizedBox(height: 8),
        TextFieldRow(
          key: const ValueKey('video'),
          label: 'Video URL (mp4 / webm)',
          value: bg.videoUrl,
          hint: 'https://…/clip.mp4',
          onChanged: (v) => bg.videoUrl = v.trim(),
          onCommit: c.commit,
        ),
        Wrap(spacing: 8, children: [
          TextButton.icon(
            onPressed: () async {
              final url = await pickVideoUrl();
              if (url != null) c.edit(() => bg.videoUrl = url);
            },
            icon: const Icon(Icons.video_file, size: 16),
            label: const Text('Use local video'),
          ),
          if (bg.videoUrl.isNotEmpty) TextButton(onPressed: () => c.edit(() => bg.videoUrl = ''), child: const Text('Remove video')),
        ]),
        if (bg.videoUrl.isNotEmpty) _s('Video opacity', bg.videoOpacity, 0, 1, (v) => bg.videoOpacity = v),
        const Text('Local videos play for this session; use a URL for a shareable greeting.',
            style: TextStyle(fontSize: 11, color: AppColors.muted)),
      ]),
      Section(title: 'Background effects (${bg.effects.length})', icon: Icons.auto_awesome_motion, children: [
        const Text('Stack as many effects as you like.', style: TextStyle(fontSize: 11, color: AppColors.muted)),
        const SizedBox(height: 6),
        for (final e in bg.effects) _EffectCard(c: c, e: e),
        const SizedBox(height: 6),
        ChipSelect(
          options: {for (final e in bgEffects) e.id: e.label},
          icons: {for (final e in bgEffects) e.id: e.icon},
          selected: const {},
          onTap: (id) => c.edit(() => bg.effects.add(makeBgEffect(id))),
        ),
      ]),
    ]);
  }
}

class _EffectCard extends StatefulWidget {
  const _EffectCard({required this.c, required this.e});
  final EditorController c;
  final BackgroundEffect e;

  @override
  State<_EffectCard> createState() => _EffectCardState();
}

class _EffectCardState extends State<_EffectCard> {
  bool open = false;

  @override
  Widget build(BuildContext context) {
    final c = widget.c, e = widget.e;
    final info = bgEffects.firstWhere((x) => x.id == e.type, orElse: () => bgEffects.first);
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(color: AppColors.panel, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Row(children: [
          Icon(info.icon, size: 16, color: AppColors.accent),
          const SizedBox(width: 8),
          Expanded(child: Text(info.label, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w600))),
          Transform.scale(scale: 0.75, child: Switch(value: e.enabled, onChanged: (v) => c.edit(() => e.enabled = v))),
          IconBtn(icon: open ? Icons.expand_less : Icons.tune, size: 16, tooltip: 'Edit', onTap: () => setState(() => open = !open)),
          IconBtn(icon: Icons.delete_outline, size: 16, tooltip: 'Remove', onTap: () => c.edit(() => c.project.background.effects.remove(e))),
        ]),
        SliderRow(
          label: 'Amount',
          value: e.intensity,
          min: 0,
          max: 1,
          decimals: 2,
          onChanged: (v) {
            e.intensity = v;
            c.changed();
          },
          onEnd: c.commit,
        ),
        SliderRow(
          label: 'Speed',
          value: e.speed,
          min: 0,
          max: 3,
          decimals: 2,
          onChanged: (v) {
            e.speed = v;
            c.changed();
          },
          onEnd: c.commit,
        ),
        if (!info.particleBased) ColorListRow(label: 'Colours', colors: e.colors, onChanged: (v) => c.edit(() => e.colors = v)),
        if (open && e.particles != null) ...[
          const SizedBox(height: 8),
          ParticleSections(c: c, cfg: e.particles!, owner: e.id, compact: true),
        ],
      ]),
    );
  }
}

class InteractionsSection extends StatelessWidget {
  const InteractionsSection({super.key, required this.c});
  final EditorController c;

  String _cap(String s) => s[0].toUpperCase() + s.substring(1);

  @override
  Widget build(BuildContext context) {
    final it = c.project.interactions;
    return Section(title: 'Visitor interactions', icon: Icons.touch_app, children: [
      DropdownRow<String>(
        label: 'Start',
        value: it.startMode,
        items: const {'auto': 'Play automatically', 'tap': 'Tap to open'},
        onChanged: (v) => c.edit(() => it.startMode = v),
      ),
      if (it.startMode == 'tap')
        TextFieldRow(
          key: const ValueKey('startLabel'),
          label: 'Start button text',
          value: it.startLabel,
          onChanged: (v) => it.startLabel = v,
          onCommit: c.commit,
        ),
      DropdownRow<String>(
        label: 'Tap / click',
        value: it.tapEffect,
        items: {for (final e in tapEffects) e: _cap(e)},
        onChanged: (v) => c.edit(() => it.tapEffect = v),
      ),
      if (it.tapEffect != 'none') ...[
        SliderRow(
          label: 'Burst size',
          value: it.tapCount.toDouble(),
          min: 1,
          max: 200,
          onChanged: (v) {
            it.tapCount = v.round();
            c.changed();
          },
          onEnd: c.commit,
        ),
        ColorListRow(label: 'Burst colours', colors: it.tapColors, onChanged: (v) => c.edit(() => it.tapColors = v)),
      ],
      DropdownRow<String>(
        label: 'Pointer trail',
        value: it.trailEffect,
        items: {for (final e in trailEffects) e: _cap(e)},
        onChanged: (v) => c.edit(() => it.trailEffect = v),
      ),
      if (it.trailEffect != 'none')
        ColorListRow(label: 'Trail colours', colors: it.trailColors, onChanged: (v) => c.edit(() => it.trailColors = v)),
      SliderRow(
        label: 'Particle scatter',
        value: it.pointerForce,
        min: 0,
        max: 3,
        decimals: 2,
        onChanged: (v) {
          it.pointerForce = v;
          c.changed();
        },
        onEnd: c.commit,
      ),
      const SizedBox(height: 6),
      const Text(
        'Interactive elements (swipe-to-reveal cards, tap-to-open envelopes, candles to blow out) are layers — add them from Insert → Interactive. Try everything in Preview.',
        style: TextStyle(fontSize: 11, color: AppColors.muted),
      ),
    ]);
  }
}

class ProjectSection extends StatelessWidget {
  const ProjectSection({super.key, required this.c});
  final EditorController c;

  void _resize(double w, double h) {
    final p = c.project;
    final kx = w / p.width, ky = h / p.height;
    c.edit(() {
      for (final l in p.layers) {
        l.x *= kx;
        l.y *= ky;
        if (l.type == LayerType.particles) {
          l.width *= kx;
          l.height *= ky;
        }
        for (final k in l.tracks['x'] ?? const <Keyframe>[]) {
          k.value *= kx;
        }
        for (final k in l.tracks['y'] ?? const <Keyframe>[]) {
          k.value *= ky;
        }
      }
      p.width = w;
      p.height = h;
    });
  }

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    const sizes = {
      'Square 1:1': (1080.0, 1080.0),
      'Portrait 4:5': (1080.0, 1350.0),
      'Story 9:16': (1080.0, 1920.0),
      'Landscape 16:9': (1920.0, 1080.0),
      'Card 3:2': (1500.0, 1000.0),
    };
    final current = sizes.entries.where((e) => e.value.$1 == p.width && e.value.$2 == p.height).map((e) => e.key).firstOrNull;
    return Section(title: 'Project', icon: Icons.settings_outlined, initiallyOpen: false, children: [
      TextFieldRow(key: const ValueKey('pname'), label: 'Name', value: p.name, onChanged: (v) => p.name = v, onCommit: c.commit),
      DropdownRow<String>(
        label: 'Canvas',
        value: current ?? 'custom',
        items: {for (final k in sizes.keys) k: k, 'custom': 'Custom ${p.width.round()}×${p.height.round()}'},
        onChanged: (v) {
          final s = sizes[v];
          if (s != null) _resize(s.$1, s.$2);
        },
      ),
      Row(children: [
        const SizedBox(width: 92, child: Text('Custom', style: TextStyle(fontSize: 12, color: AppColors.muted))),
        Expanded(child: NumberField(value: p.width, onSubmitted: (v) => _resize(v.clamp(200, 4000), p.height))),
        const Padding(padding: EdgeInsets.symmetric(horizontal: 6), child: Text('×')),
        Expanded(child: NumberField(value: p.height, onSubmitted: (v) => _resize(p.width, v.clamp(200, 4000)))),
      ]),
      SliderRow(
        label: 'Duration',
        value: p.duration,
        min: 1,
        max: 120,
        decimals: 1,
        suffix: 's',
        onChanged: (v) {
          p.duration = v;
          c.changed();
        },
        onEnd: c.commit,
      ),
      ToggleRow(label: 'Loop', value: p.loop, onChanged: (v) => c.edit(() => p.loop = v)),
      DropdownRow<String>(
        label: 'Fit screen',
        value: p.fit,
        items: const {'contain': 'Show whole canvas', 'cover': 'Fill screen (crop)'},
        onChanged: (v) => c.edit(() => p.fit = v),
      ),
      DropdownRow<String>(
        label: 'Quality',
        value: p.quality,
        items: const {'auto': 'Auto (adapts to device)', 'high': 'High', 'medium': 'Medium', 'low': 'Low'},
        onChanged: (v) => c.edit(() => p.quality = v),
      ),
    ]);
  }
}
