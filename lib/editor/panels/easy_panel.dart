import 'package:flutter/material.dart';

import '../../engine/presets.dart';
import '../../model/project.dart';
import '../../model/templates.dart';
import '../editor_controller.dart';
import '../widgets/controls.dart';

class _Palette {
  final String name;
  final List<Color> bg;
  final List<Color> particles;
  final List<Color> text;
  const _Palette(this.name, this.bg, this.particles, this.text);
}

const _palettes = [
  _Palette('Romance', [Color(0xFF3A0016), Color(0xFF0D0006)], [Color(0xFFFF2E63), Color(0xFFFF8FB1), Color(0xFFFFD1DC)], [Color(0xFFFFD1DC)]),
  _Palette('Party', [Color(0xFF1A0633), Color(0xFF3B0D63), Color(0xFF0E1B4D)], [Color(0xFFFF4F8B), Color(0xFFFFD36F), Color(0xFF3FD0FF)], [Color(0xFFFFD36F), Color(0xFFFF6FA8)]),
  _Palette('Ocean', [Color(0xFF021B33), Color(0xFF05436B), Color(0xFF0A7A8F)], [Color(0xFF7BE0FF), Color(0xFFFFFFFF), Color(0xFF3FD0FF)], [Color(0xFFE0FAFF)]),
  _Palette('Sunset', [Color(0xFF2B0F3A), Color(0xFFB8336A), Color(0xFFFF9A5A)], [Color(0xFFFFD36F), Color(0xFFFF7A2E), Color(0xFFFFFFFF)], [Color(0xFFFFF4D6)]),
  _Palette('Forest', [Color(0xFF0C2E24), Color(0xFF1C5B45)], [Color(0xFFE8FF6B), Color(0xFF4FE3A1), Color(0xFFFFFFFF)], [Color(0xFFF2FFE8)]),
  _Palette('Pastel', [Color(0xFFFFE3EE), Color(0xFFE9D5FF), Color(0xFFD5F0FF)], [Color(0xFFFF8FC0), Color(0xFFB98CFF), Color(0xFF7FD3FF)], [Color(0xFF7A1033)]),
  _Palette('Gold', [Color(0xFF0B0B0B), Color(0xFF2A2210)], [Color(0xFFFFD36F), Color(0xFFFFF1C1), Color(0xFFFFC93C)], [Color(0xFFFFE9A8), Color(0xFFFFC93C)]),
];

const _bgStyles = {
  'stars': 'Starry night',
  'galaxy': 'Galaxy',
  'petals': 'Petals',
  'snow': 'Snow',
  'fireflies': 'Fireflies',
  'fluid': 'Fluid colours',
  'hearts': 'Hearts',
  'confetti': 'Confetti',
  'bokeh': 'Bokeh',
  'none': 'Plain',
};

class EasyPanel extends StatelessWidget {
  const EasyPanel({super.key, required this.c, required this.onOpenAdvanced});
  final EditorController c;
  final VoidCallback onOpenAdvanced;

  Future<void> _useTemplate(BuildContext context, GreetingTemplate t) async {
    if (c.project.layers.isNotEmpty) {
      final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
          title: Text('Switch to “${t.title}”?'),
          content: const Text('This replaces the current canvas. You can undo with Ctrl+Z.'),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Use template')),
          ],
        ),
      );
      if (ok != true) return;
    }
    final p = t.build();
    c.edit(() {
      c.project
        ..name = p.name
        ..width = p.width
        ..height = p.height
        ..duration = p.duration
        ..loop = p.loop
        ..fit = p.fit
        ..background = p.background
        ..interactions = p.interactions
        ..layers = p.layers;
      c.selectedId = null;
    });
    c.runtime.resetInteractions();
    c.clock.restart();
  }

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    final fields = <Widget>[];
    for (final l in p.layers) {
      final label = l.easyLabel ?? l.name;
      switch (l.type) {
        case LayerType.text:
          fields.add(TextFieldRow(
            key: ValueKey('e${l.id}'),
            label: label,
            value: l.text!.text,
            multiline: l.text!.text.contains('\n'),
            onChanged: (v) {
              l.text!.text = v;
              c.changed();
            },
            onCommit: c.commit,
          ));
        case LayerType.particles:
          final steps = l.particles!.morphs.where((s) => s.target.kind == 'text').toList();
          for (var i = 0; i < steps.length; i++) {
            final s = steps[i];
            fields.add(TextFieldRow(
              key: ValueKey('e${s.id}'),
              label: steps.length > 1 ? '$label (${i + 1})' : label,
              value: s.target.text,
              onChanged: (v) {
                s.target.text = v;
                c.changed();
              },
              onCommit: c.commit,
            ));
          }
        case LayerType.envelope:
          fields.add(TextFieldRow(
            key: ValueKey('e${l.id}'),
            label: '$label message',
            value: l.envelope!.message,
            multiline: true,
            onChanged: (v) {
              l.envelope!.message = v;
              c.changed();
            },
            onCommit: c.commit,
          ));
        case LayerType.reveal:
          fields.add(TextFieldRow(
            key: ValueKey('e${l.id}'),
            label: label,
            value: l.reveal!.hiddenText,
            onChanged: (v) {
              l.reveal!.hiddenText = v;
              c.changed();
            },
            onCommit: c.commit,
          ));
        default:
          break;
      }
    }
    final currentBg = p.background.effects.where((e) => e.type != 'stars' || p.background.effects.length == 1).map((e) => e.type).toSet();
    return ListView(padding: const EdgeInsets.all(12), children: [
      const Text('Templates', style: TextStyle(fontWeight: FontWeight.w700)),
      const SizedBox(height: 8),
      SizedBox(
        height: 92,
        child: ListView(scrollDirection: Axis.horizontal, children: [
          for (final t in templates)
            Padding(
              padding: const EdgeInsets.only(right: 8),
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => _useTemplate(context, t),
                child: Container(
                  width: 140,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    gradient: LinearGradient(colors: t.preview, begin: Alignment.topLeft, end: Alignment.bottomRight),
                  ),
                  alignment: Alignment.bottomLeft,
                  child: Text(t.title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13, color: Colors.white)),
                ),
              ),
            ),
        ]),
      ),
      const SizedBox(height: 16),
      Section(title: 'Your words', icon: Icons.edit_note, children: [
        if (fields.isEmpty)
          const Text('No text yet — pick a template or add text in Advanced Mode.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ...fields,
      ]),
      Section(title: 'Colour theme', icon: Icons.palette_outlined, children: [
        Wrap(spacing: 8, runSpacing: 8, children: [
          for (final pal in _palettes)
            Tooltip(
              message: pal.name,
              child: InkWell(
                onTap: () => c.edit(() {
                  p.background.colors = List.of(pal.bg);
                  for (final l in p.layers) {
                    l.particles?.colors = List.of(pal.particles);
                    if (l.text != null) l.text!.colors = List.of(pal.text);
                  }
                }),
                child: Container(
                  width: 54,
                  height: 36,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(8),
                    gradient: LinearGradient(colors: [...pal.bg, ...pal.particles.take(1)]),
                    border: Border.all(color: Colors.white24),
                  ),
                ),
              ),
            ),
        ]),
      ]),
      Section(title: 'Background', icon: Icons.wallpaper, children: [
        ChipSelect(
          options: _bgStyles,
          selected: currentBg,
          onTap: (id) => c.edit(() {
            p.background.effects = id == 'none' ? [] : [if (id != 'stars' && id != 'galaxy' && id != 'fluid') makeBgEffect('stars')..intensity = 0.4, id == 'fluid' ? BackgroundEffect(type: 'fluid', intensity: 0.5) : makeBgEffect(id)];
          }),
        ),
      ]),
      Section(title: 'Particle style', icon: Icons.auto_awesome, children: [
        ChipSelect(
          options: {for (final pr in particlePresets.take(14)) pr.id: pr.label},
          icons: {for (final pr in particlePresets) pr.id: pr.icon},
          selected: const {},
          onTap: (id) => c.edit(() {
            for (final l in p.layers) {
              final cfg = l.particles;
              if (cfg == null) continue;
              final colors = cfg.colors;
              applyPresetKeepMorphs(cfg, id);
              cfg.colors = colors;
            }
          }),
        ),
      ]),
      Section(title: 'When visitors tap', icon: Icons.touch_app, children: [
        ChipSelect(
          options: {for (final e in tapEffects) e: e[0].toUpperCase() + e.substring(1)},
          selected: {p.interactions.tapEffect},
          onTap: (id) => c.edit(() => p.interactions.tapEffect = id),
        ),
      ]),
      const SizedBox(height: 8),
      OutlinedButton.icon(
        onPressed: onOpenAdvanced,
        icon: const Icon(Icons.tune),
        label: const Text('Open Advanced Mode — layers, timeline, every setting'),
      ),
      const SizedBox(height: 30),
    ]);
  }
}
