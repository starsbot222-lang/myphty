import 'package:flutter/material.dart';

import '../editor/editor_screen.dart';
import '../editor/io.dart';
import '../editor/widgets/controls.dart';
import '../engine/presets.dart';
import '../model/project.dart';
import '../model/templates.dart';
import '../scene/scene_view.dart';

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  late final Project _hero = _heroProject();

  static Project _heroProject() {
    final p = Project(width: 1600, height: 700, duration: 10, fit: 'cover', quality: 'auto');
    p.background = BackgroundConfig(
      colors: const [Color(0xFF07060F), Color(0xFF160B2E), Color(0xFF0B1630)],
      effects: [
        makeBgEffect('stars'),
        BackgroundEffect(type: 'fluid', intensity: 0.35, speed: 0.6, colors: const [Color(0xFFFF4F8B), Color(0xFF7B5CFF), Color(0xFF3FD0FF)]),
      ],
    );
    p.interactions = InteractionConfig(tapEffect: 'hearts', trailEffect: 'sparkles');
    p.layers.add(Layer(
      name: 'hero',
      type: LayerType.particles,
      x: 800,
      y: 330,
      width: 1300,
      height: 380,
      particles: ParticleConfig(
        sprites: ['glow'],
        count: 2200,
        size: 5,
        glow: 0.5,
        interaction: 2,
        colors: const [Color(0xFFFF6FA8), Color(0xFFFFD36F), Color(0xFFB98CFF), Colors.white],
        morphs: [
          MorphStep(time: 0.3, duration: 2.2, transition: 'assemble', target: MorphTarget(kind: 'text', text: 'Imagine', font: 'Pacifico', weight: 400)),
          MorphStep(time: 4.5, duration: 1.8, transition: 'explode', target: MorphTarget(kind: 'heart', scale: 0.95)),
          MorphStep(time: 7.5, duration: 1.8, transition: 'spiral', target: MorphTarget(kind: 'butterfly')),
        ],
      ),
    ));
    return p;
  }

  void _open(Project p, {required bool advanced}) {
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 400),
      pageBuilder: (_, a, _) => FadeTransition(opacity: a, child: EditorScreen(project: p, advanced: advanced)),
    ));
  }

  Future<void> _blank() async {
    const sizes = {
      'Square 1:1': (1080.0, 1080.0),
      'Portrait 4:5': (1080.0, 1350.0),
      'Story 9:16': (1080.0, 1920.0),
      'Landscape 16:9': (1920.0, 1080.0),
    };
    final pick = await showDialog<(double, double)>(
      context: context,
      builder: (ctx) => SimpleDialog(
        backgroundColor: AppColors.panel,
        title: const Text('Empty canvas size'),
        children: [
          for (final e in sizes.entries)
            SimpleDialogOption(
              onPressed: () => Navigator.pop(ctx, e.value),
              child: Text('${e.key}  ·  ${e.value.$1.round()}×${e.value.$2.round()}'),
            ),
        ],
      ),
    );
    if (pick == null) return;
    _open(Project(width: pick.$1, height: pick.$2, background: BackgroundConfig(effects: [])), advanced: true);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.bg,
      body: LayoutBuilder(builder: (context, c) {
        final narrow = c.maxWidth < 760;
        return CustomScrollView(slivers: [
          SliverToBoxAdapter(
            child: SizedBox(
              height: narrow ? 420 : 520,
              child: Stack(children: [
                Positioned.fill(child: GreetingViewer(project: _hero)),
                Positioned.fill(
                  child: IgnorePointer(
                    child: DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.transparent, AppColors.bg.withValues(alpha: 0.2), AppColors.bg],
                          stops: const [0, 0.6, 1],
                        ),
                      ),
                    ),
                  ),
                ),
                Positioned(
                  left: 24,
                  right: 24,
                  bottom: 24,
                  child: IgnorePointer(
                    child: Column(children: [
                      Text('Create anything you can imagine',
                          textAlign: TextAlign.center,
                          style: TextStyle(fontSize: narrow ? 26 : 40, fontWeight: FontWeight.w800, color: Colors.white)),
                      const SizedBox(height: 8),
                      const Text(
                        'Particles that become names, roses and galaxies · a free animation canvas · keyframe timeline · interactive greetings',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: AppColors.muted),
                      ),
                    ]),
                  ),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.symmetric(horizontal: narrow ? 16 : 48, vertical: 12),
            sliver: SliverToBoxAdapter(
              child: Flex(
                direction: narrow ? Axis.vertical : Axis.horizontal,
                children: [
                  _BigCard(
                    expand: !narrow,
                    icon: Icons.brush,
                    title: 'Start from scratch',
                    subtitle: 'Advanced Mode: an empty canvas with layers, particles, morphing, 3D, timeline and custom effects. No template required.',
                    gradient: const [AppColors.accent2, Color(0xFF3FD0FF)],
                    onTap: _blank,
                  ),
                  SizedBox(width: narrow ? 0 : 16, height: narrow ? 12 : 0),
                  _BigCard(
                    expand: !narrow,
                    icon: Icons.auto_awesome,
                    title: 'Easy Mode',
                    subtitle: 'Pick a ready-made greeting, change the words and colours, and you are done. Switch to Advanced anytime.',
                    gradient: const [AppColors.accent, Color(0xFFFFB13B)],
                    onTap: () => _open(templates.first.build(), advanced: false),
                  ),
                ],
              ),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(narrow ? 16 : 48, 24, narrow ? 16 : 48, 8),
            sliver: SliverToBoxAdapter(
              child: Row(children: [
                const Text('Templates', style: TextStyle(fontSize: 18, fontWeight: FontWeight.w700)),
                const Spacer(),
                TextButton.icon(
                  onPressed: () async {
                    final p = await importProject(context);
                    if (p != null) _open(p, advanced: true);
                  },
                  icon: const Icon(Icons.file_open_outlined, size: 18),
                  label: const Text('Open project file'),
                ),
              ]),
            ),
          ),
          SliverPadding(
            padding: EdgeInsets.fromLTRB(narrow ? 16 : 48, 8, narrow ? 16 : 48, 48),
            sliver: SliverGrid.extent(
              maxCrossAxisExtent: 280,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              childAspectRatio: 1.25,
              children: [
                for (final t in templates)
                  _TemplateCard(
                    t: t,
                    onTap: () => _open(t.build(), advanced: false),
                    onAdvanced: () => _open(t.build(), advanced: true),
                  ),
              ],
            ),
          ),
        ]);
      }),
    );
  }
}

class _BigCard extends StatefulWidget {
  const _BigCard({required this.icon, required this.title, required this.subtitle, required this.gradient, required this.onTap, this.expand = true});
  final IconData icon;
  final String title;
  final String subtitle;
  final List<Color> gradient;
  final VoidCallback onTap;
  final bool expand;

  @override
  State<_BigCard> createState() => _BigCardState();
}

class _BigCardState extends State<_BigCard> {
  bool hover = false;

  @override
  Widget build(BuildContext context) {
    final card = MouseRegion(
      onEnter: (_) => setState(() => hover = true),
      onExit: (_) => setState(() => hover = false),
      child: GestureDetector(
        onTap: widget.onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          transform: Matrix4.translationValues(0, hover ? -4 : 0, 0),
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            color: AppColors.panel,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: hover ? widget.gradient.first : AppColors.border),
            boxShadow: hover ? [BoxShadow(color: widget.gradient.first.withValues(alpha: 0.35), blurRadius: 30)] : const [],
          ),
          child: Row(children: [
            Container(
              width: 56,
              height: 56,
              decoration: BoxDecoration(gradient: LinearGradient(colors: widget.gradient), borderRadius: BorderRadius.circular(16)),
              child: Icon(widget.icon, color: Colors.white, size: 28),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Text(widget.title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(widget.subtitle, style: const TextStyle(fontSize: 12.5, color: AppColors.muted, height: 1.35)),
              ]),
            ),
            const Icon(Icons.arrow_forward, color: AppColors.muted),
          ]),
        ),
      ),
    );
    return widget.expand ? Expanded(child: card) : card;
  }
}

class _TemplateCard extends StatelessWidget {
  const _TemplateCard({required this.t, required this.onTap, required this.onAdvanced});
  final GreetingTemplate t;
  final VoidCallback onTap;
  final VoidCallback onAdvanced;

  @override
  Widget build(BuildContext context) {
    final light = t.preview.first.computeLuminance() > 0.5;
    final fg = light ? const Color(0xFF3A0A22) : Colors.white;
    final fg2 = light ? const Color(0xB33A0A22) : Colors.white70;
    return InkWell(
      borderRadius: BorderRadius.circular(16),
      onTap: onTap,
      child: Ink(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(16),
          gradient: LinearGradient(colors: t.preview, begin: Alignment.topLeft, end: Alignment.bottomRight),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Icon(Icons.auto_awesome, color: fg2),
            const Spacer(),
            Text(t.title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: fg)),
            const SizedBox(height: 2),
            Text(t.subtitle, style: TextStyle(fontSize: 12, color: fg2)),
            const SizedBox(height: 8),
            Row(children: [
              Text('Easy edit', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: fg)),
              const Spacer(),
              GestureDetector(
                onTap: onAdvanced,
                child: Text('Open in Advanced →', style: TextStyle(fontSize: 11, color: fg2)),
              ),
            ]),
          ]),
        ),
      ),
    );
  }
}
