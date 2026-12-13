import 'package:flutter/material.dart';

import '../../engine/mesh3d.dart';
import '../../engine/presets.dart';
import '../../model/factory.dart';
import '../../model/project.dart';
import '../editor_controller.dart';
import '../io.dart';
import '../widgets/controls.dart';

class InsertPanel extends StatelessWidget {
  const InsertPanel({super.key, required this.c});
  final EditorController c;

  void _toast(BuildContext context, String msg) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    Future<void> morph(MorphTarget t, String label) async {
      if (t.kind == 'text') {
        final s = await askText(context, 'Text for the particles', initial: 'Happy Birthday', multiline: true);
        if (s == null || s.isEmpty) return;
        t.text = s;
      }
      if (t.kind == 'image') {
        final b = await pickImageBytes();
        if (b == null) return;
        t.assetId = p.addAsset(b);
      }
      c.addLayer(newMorphLayer(t, w: p.width, h: p.height, label: label));
    }

    return ListView(padding: const EdgeInsets.all(10), children: [
      _Group(title: 'Basics', tiles: [
        _Tile(Icons.title, 'Heading', () => c.addLayer(newTextLayer(text: 'Happy Birthday', size: 96, font: 'Pacifico'))),
        _Tile(Icons.text_fields, 'Text', () => c.addLayer(newTextLayer(text: 'Write something lovely', size: 48, font: 'Poppins'))),
        _Tile(Icons.image_outlined, 'Image', () async {
          final b = await pickImageBytes();
          if (b != null) c.addLayer(newImageLayer(p.addAsset(b)));
        }),
        _Tile(Icons.data_object, 'Paste SVG', () async {
          final s = await askText(context, 'Paste SVG markup or path data', multiline: true, hint: '<svg …>…</svg>  or  M10 10 C 20 20, 40 20, 50 10');
          if (s != null && s.trim().isNotEmpty) c.addLayer(newShapeLayer('svg', svg: s));
        }),
        _Tile(Icons.upload_file, 'Upload SVG', () async {
          final s = await pickSvgText();
          if (s != null) c.addLayer(newShapeLayer('svg', svg: s));
        }),
      ]),
      _Group(title: 'Shapes', tiles: [
        for (final k in const [
          ('rect', Icons.crop_square, 'Rectangle'),
          ('circle', Icons.circle_outlined, 'Circle'),
          ('triangle', Icons.change_history, 'Triangle'),
          ('star', Icons.star_border, 'Star'),
          ('polygon', Icons.hexagon_outlined, 'Polygon'),
          ('heart', Icons.favorite_border, 'Heart'),
          ('ring', Icons.radio_button_unchecked, 'Ring'),
          ('cloud', Icons.cloud_outlined, 'Cloud'),
          ('moon', Icons.nightlight_outlined, 'Moon'),
        ])
          _Tile(k.$2, k.$3, () => c.addLayer(newShapeLayer(k.$1))),
      ]),
      _Group(title: 'Flowers, roses & decorations (animated)', tiles: [
        for (final k in const [
          ('rose', Icons.yard, 'Rose'),
          ('flower', Icons.local_florist, 'Flower'),
          ('heart', Icons.favorite, 'Beating heart'),
          ('butterfly', Icons.flutter_dash, 'Butterfly'),
          ('cake', Icons.cake, 'Cake'),
          ('balloon', Icons.circle, 'Balloon'),
          ('gift', Icons.card_giftcard, 'Gift'),
          ('crown', Icons.workspace_premium, 'Crown'),
          ('sparkle', Icons.auto_awesome, 'Sparkle'),
          ('star', Icons.star, 'Twinkle star'),
          ('petal', Icons.spa, 'Petal'),
          ('leaf', Icons.eco, 'Leaf'),
          ('music', Icons.music_note, 'Music note'),
        ])
          _Tile(k.$2, k.$3, () => c.addLayer(newDecoration(k.$1))),
      ]),
      _Group(title: 'Particle morphing', tiles: [
        _Tile(Icons.text_rotation_none, 'Text / name', () => morph(MorphTarget(kind: 'text'), 'Particle text')),
        _Tile(Icons.favorite, 'Heart', () => morph(MorphTarget(kind: 'heart'), 'Particle heart')),
        _Tile(Icons.yard, 'Rose', () => morph(MorphTarget(kind: 'rose'), 'Particle rose')),
        _Tile(Icons.flutter_dash, 'Butterfly', () => morph(MorphTarget(kind: 'butterfly'), 'Particle butterfly')),
        _Tile(Icons.cake, 'Birthday cake', () => morph(MorphTarget(kind: 'cake'), 'Particle cake')),
        _Tile(Icons.local_florist, 'Flower', () => morph(MorphTarget(kind: 'flower'), 'Particle flower')),
        _Tile(Icons.photo, 'From image', () => morph(MorphTarget(kind: 'image', threshold: 0.5), 'Particle image')),
        _Tile(Icons.blur_circular, 'Galaxy', () => morph(MorphTarget(kind: 'galaxy'), 'Particle galaxy')),
        _Tile(Icons.public, '3D sphere', () => morph(MorphTarget(kind: 'sphere'), '3D particle sphere')),
        _Tile(Icons.all_inclusive, 'DNA helix', () => morph(MorphTarget(kind: 'helix'), '3D particle helix')),
      ]),
      _Group(title: 'Particle systems', tiles: [
        for (final pr in particlePresets) _Tile(pr.icon, pr.label, () => c.addLayer(newParticleLayer(pr.id, w: p.width, h: p.height))),
      ]),
      _Group(title: '3D objects', tiles: [
        for (final m in meshKinds) _Tile(Icons.view_in_ar, m.$2, () => c.addLayer(newObject3D(m.$1))),
      ]),
      _Group(title: 'Interactive', tiles: [
        _Tile(Icons.swipe, 'Swipe to reveal', () => c.addLayer(newRevealLayer())),
        _Tile(Icons.mail_outline, 'Tap envelope', () => c.addLayer(newEnvelopeLayer())),
        _Tile(Icons.cake_outlined, 'Blow candles', () => c.addLayer(newCandlesLayer())),
      ]),
      _Group(title: 'Background effects', tiles: [
        for (final e in bgEffects)
          _Tile(e.icon, e.label, () {
            c.edit(() => p.background.effects.add(makeBgEffect(e.id)));
            _toast(context, '${e.label} added to the background (Scene tab to edit)');
          }),
      ]),
      const SizedBox(height: 30),
    ]);
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.title, required this.tiles});
  final String title;
  final List<_Tile> tiles;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8, left: 2),
          child: Text(title.toUpperCase(), style: const TextStyle(fontSize: 11, letterSpacing: 0.8, color: AppColors.muted, fontWeight: FontWeight.w600)),
        ),
        LayoutBuilder(builder: (context, c) {
          final cols = (c.maxWidth / 84).floor().clamp(2, 8);
          return GridView.count(
            crossAxisCount: cols,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 6,
            crossAxisSpacing: 6,
            childAspectRatio: 1,
            children: tiles,
          );
        }),
      ]),
    );
  }
}

class _Tile extends StatefulWidget {
  const _Tile(this.icon, this.label, this.onTap);
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  State<_Tile> createState() => _TileState();
}

class _TileState extends State<_Tile> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    return MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedScale(
          scale: hover ? 1.05 : 1,
          duration: const Duration(milliseconds: 150),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 150),
            decoration: BoxDecoration(
              color: hover ? AppColors.accent.withValues(alpha: 0.12) : AppColors.panel2,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: hover ? AppColors.accent.withValues(alpha: 0.6) : AppColors.border),
            ),
            padding: const EdgeInsets.all(4),
            child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
              Icon(widget.icon, size: 22, color: hover ? AppColors.accent : AppColors.text),
              const SizedBox(height: 4),
              Text(widget.label,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: 10, color: AppColors.muted, height: 1.1)),
            ]),
          ),
        ),
      ),
    );
  }
}
