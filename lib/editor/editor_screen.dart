import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/project.dart';
import '../scene/scene_view.dart';
import '../screens/preview_screen.dart';
import 'editor_controller.dart';
import 'io.dart';
import 'panels/easy_panel.dart';
import 'panels/insert_panel.dart';
import 'panels/inspector.dart';
import 'panels/layers_panel.dart';
import 'panels/scene_panel.dart';
import 'panels/timeline_panel.dart';
import 'stage_editor.dart';
import 'widgets/controls.dart';

class EditorScreen extends StatefulWidget {
  const EditorScreen({super.key, required this.project, this.advanced = true, this.startAt = 0});
  final Project project;
  final bool advanced;
  final double startAt;

  @override
  State<EditorScreen> createState() => _EditorScreenState();
}

class _EditorScreenState extends State<EditorScreen> {
  late final EditorController c = EditorController(widget.project, advanced: widget.advanced);
  int leftTab = 0; // 0 insert, 1 layers
  int rightTab = 1; // 0 selected, 1 scene
  int mobileTab = 0;
  bool timelineOpen = true;
  String? _lastSel;

  @override
  void initState() {
    super.initState();
    c.addListener(_changed);
    if (widget.startAt > 0) c.clock.t = widget.startAt.clamp(0, c.project.duration);
  }

  void _changed() {
    if (c.selectedId != _lastSel) {
      _lastSel = c.selectedId;
      if (c.selectedId != null) {
        rightTab = 0;
        if (mobileTab == 0 || mobileTab == 1) mobileTab = 2;
      }
    }
    setState(() {});
  }

  @override
  void dispose() {
    c.removeListener(_changed);
    c.runtime.dispose();
    super.dispose();
  }

  KeyEventResult _onKey(FocusNode node, KeyEvent e) {
    if (e is! KeyDownEvent && e is! KeyRepeatEvent) return KeyEventResult.ignored;
    final focusCtx = FocusManager.instance.primaryFocus?.context;
    if (focusCtx != null && (focusCtx.widget is EditableText || focusCtx.findAncestorWidgetOfExactType<EditableText>() != null)) {
      return KeyEventResult.ignored;
    }
    final kb = HardwareKeyboard.instance;
    final ctrl = kb.isControlPressed || kb.isMetaPressed;
    final k = e.logicalKey;
    final sel = c.selected;
    if (ctrl && k == LogicalKeyboardKey.keyZ) {
      kb.isShiftPressed ? c.redo() : c.undo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyY) {
      c.redo();
      return KeyEventResult.handled;
    }
    if (ctrl && k == LogicalKeyboardKey.keyD && sel != null) {
      c.duplicateLayer(sel.id);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.space) {
      c.clock.toggle();
      return KeyEventResult.handled;
    }
    if ((k == LogicalKeyboardKey.delete || k == LogicalKeyboardKey.backspace) && sel != null) {
      c.deleteLayer(sel.id);
      return KeyEventResult.handled;
    }
    if (k == LogicalKeyboardKey.escape) {
      c.select(null);
      return KeyEventResult.handled;
    }
    if (sel != null && !sel.locked) {
      final step = kb.isShiftPressed ? 10.0 : 1.0;
      final d = switch (k) {
        LogicalKeyboardKey.arrowLeft => const Offset(-1, 0),
        LogicalKeyboardKey.arrowRight => const Offset(1, 0),
        LogicalKeyboardKey.arrowUp => const Offset(0, -1),
        LogicalKeyboardKey.arrowDown => const Offset(0, 1),
        _ => null,
      };
      if (d != null) {
        c.setProp(sel, 'x', c.valueAt(sel, 'x') + d.dx * step);
        c.setProp(sel, 'y', c.valueAt(sel, 'y') + d.dy * step);
        c.commit();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  void _preview(String device) {
    c.clock.pause();
    Navigator.of(context).push(PageRouteBuilder(
      transitionDuration: const Duration(milliseconds: 350),
      pageBuilder: (_, a, _) => FadeTransition(opacity: a, child: PreviewScreen(project: c.project, device: device)),
    ));
  }

  @override
  Widget build(BuildContext context) {
    return SceneHost(
      project: () => c.project,
      clock: c.clock,
      runtime: c.runtime,
      child: Focus(
        autofocus: true,
        onKeyEvent: _onKey,
        child: Scaffold(
          backgroundColor: AppColors.bg,
          body: SafeArea(
            child: LayoutBuilder(builder: (context, cons) {
              final wide = cons.maxWidth >= 1000;
              return Column(children: [
                _topBar(wide),
                const Divider(height: 1, color: AppColors.border),
                Expanded(child: wide ? _wide() : _narrow()),
              ]);
            }),
          ),
        ),
      ),
    );
  }

  // -------------------------------------------------------------------------

  Widget _topBar(bool wide) {
    return Container(
      height: 52,
      color: AppColors.panel,
      padding: const EdgeInsets.symmetric(horizontal: 8),
      child: Row(children: [
        IconBtn(icon: Icons.arrow_back, tooltip: 'Home', onTap: () => Navigator.of(context).maybePop()),
        const SizedBox(width: 4),
        if (wide) ...[
          ShaderMask(
            shaderCallback: (b) => const LinearGradient(colors: [AppColors.accent, AppColors.accent2]).createShader(b),
            child: const Icon(Icons.auto_awesome, color: Colors.white),
          ),
          const SizedBox(width: 8),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 220),
            child: Text(c.project.name, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700)),
          ),
          const SizedBox(width: 16),
        ],
        _ModeSwitch(advanced: c.advanced, onChanged: c.setMode, compact: !wide),
        const Spacer(),
        IconBtn(icon: Icons.undo, tooltip: 'Undo (Ctrl+Z)', onTap: c.canUndo ? c.undo : null),
        IconBtn(icon: Icons.redo, tooltip: 'Redo (Ctrl+Y)', onTap: c.canRedo ? c.redo : null),
        if (wide) ...[
          const SizedBox(width: 8),
          ListenableBuilder(
            listenable: c.clock,
            builder: (_, _) => IconBtn(icon: c.clock.playing ? Icons.pause_circle : Icons.play_circle, size: 24, tooltip: 'Play / pause', onTap: c.clock.toggle),
          ),
          const SizedBox(width: 8),
          _PerfBadge(c: c),
        ],
        const SizedBox(width: 8),
        PopupMenuButton<String>(
          tooltip: 'Preview',
          color: AppColors.panel2,
          onSelected: _preview,
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'desktop', child: ListTile(dense: true, leading: Icon(Icons.desktop_windows), title: Text('Desktop preview'))),
            PopupMenuItem(value: 'mobile', child: ListTile(dense: true, leading: Icon(Icons.smartphone), title: Text('Mobile preview'))),
            PopupMenuItem(value: 'full', child: ListTile(dense: true, leading: Icon(Icons.fullscreen), title: Text('Full screen'))),
          ],
          child: Container(
            padding: EdgeInsets.symmetric(horizontal: wide ? 14 : 10, vertical: 8),
            decoration: BoxDecoration(
              gradient: const LinearGradient(colors: [AppColors.accent, AppColors.accent2]),
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              const Icon(Icons.play_arrow, size: 18, color: Colors.white),
              if (wide) ...const [
                SizedBox(width: 4),
                Text('Preview', style: TextStyle(fontWeight: FontWeight.w700, color: Colors.white)),
              ],
            ]),
          ),
        ),
        PopupMenuButton<String>(
          color: AppColors.panel2,
          icon: const Icon(Icons.more_vert, color: AppColors.text),
          onSelected: (v) async {
            switch (v) {
              case 'export':
                await exportProject(context, c.project);
              case 'copy':
                await Clipboard.setData(ClipboardData(text: c.exportJson()));
                if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Project JSON copied')));
              case 'import':
                final p = await importProject(context);
                if (p != null) c.loadProject(p);
              case 'blank':
                c.loadProject(Project(), advancedMode: true);
            }
          },
          itemBuilder: (_) => const [
            PopupMenuItem(value: 'export', child: Text('Export project (.json)')),
            PopupMenuItem(value: 'copy', child: Text('Copy project JSON')),
            PopupMenuItem(value: 'import', child: Text('Import project…')),
            PopupMenuItem(value: 'blank', child: Text('New empty canvas')),
          ],
        ),
      ]),
    );
  }

  Widget _rightContent() {
    final sel = c.selected;
    return Column(children: [
      _Tabs(
        labels: [sel == null ? 'Selected' : sel.name, 'Scene'],
        icons: const [Icons.tune, Icons.wallpaper],
        index: rightTab,
        onTap: (i) => setState(() => rightTab = i),
      ),
      Expanded(
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 200),
          child: rightTab == 1
              ? ScenePanel(key: const ValueKey('scene'), c: c)
              : sel == null
                  ? const _EmptySelection(key: ValueKey('empty'))
                  : LayerInspector(key: ValueKey('insp${sel.id}'), c: c, l: sel),
        ),
      ),
    ]);
  }

  Widget _wide() {
    if (!c.advanced) {
      return Row(children: [
        Expanded(child: StageEditor(c: c)),
        Container(
          width: 380,
          decoration: const BoxDecoration(color: AppColors.panel, border: Border(left: BorderSide(color: AppColors.border))),
          child: EasyPanel(c: c, onOpenAdvanced: () => c.setMode(true)),
        ),
      ]);
    }
    return Row(children: [
      Container(
        width: 290,
        decoration: const BoxDecoration(color: AppColors.panel, border: Border(right: BorderSide(color: AppColors.border))),
        child: Column(children: [
          _Tabs(
            labels: const ['Insert', 'Layers'],
            icons: const [Icons.add_box_outlined, Icons.layers_outlined],
            index: leftTab,
            onTap: (i) => setState(() => leftTab = i),
          ),
          Expanded(child: leftTab == 0 ? InsertPanel(c: c) : LayersPanel(c: c)),
        ]),
      ),
      Expanded(
        child: Column(children: [
          Expanded(child: StageEditor(c: c)),
          AnimatedContainer(
            duration: const Duration(milliseconds: 250),
            curve: Curves.easeOutCubic,
            height: timelineOpen ? 250 : 30,
            decoration: const BoxDecoration(border: Border(top: BorderSide(color: AppColors.border))),
            child: Column(children: [
              InkWell(
                onTap: () => setState(() => timelineOpen = !timelineOpen),
                child: Container(
                  height: 28,
                  color: AppColors.panel2,
                  padding: const EdgeInsets.symmetric(horizontal: 10),
                  child: Row(children: [
                    const Icon(Icons.view_timeline_outlined, size: 15, color: AppColors.muted),
                    const SizedBox(width: 6),
                    const Text('Timeline', style: TextStyle(fontSize: 12, color: AppColors.muted)),
                    const Spacer(),
                    Icon(timelineOpen ? Icons.expand_more : Icons.expand_less, size: 18, color: AppColors.muted),
                  ]),
                ),
              ),
              if (timelineOpen) Expanded(child: TimelinePanel(c: c)),
            ]),
          ),
        ]),
      ),
      Container(
        width: 340,
        decoration: const BoxDecoration(color: AppColors.panel, border: Border(left: BorderSide(color: AppColors.border))),
        child: _rightContent(),
      ),
    ]);
  }

  Widget _narrow() {
    if (!c.advanced) {
      return Column(children: [
        Expanded(flex: 5, child: StageEditor(c: c)),
        Expanded(
          flex: 5,
          child: Container(
            decoration: const BoxDecoration(color: AppColors.panel, border: Border(top: BorderSide(color: AppColors.border))),
            child: EasyPanel(c: c, onOpenAdvanced: () => c.setMode(true)),
          ),
        ),
      ]);
    }
    final sel = c.selected;
    final pages = <Widget>[
      InsertPanel(c: c),
      LayersPanel(c: c),
      sel == null ? const _EmptySelection() : LayerInspector(key: ValueKey('m${sel.id}'), c: c, l: sel),
      TimelinePanel(c: c),
      ScenePanel(c: c),
    ];
    return Column(children: [
      Expanded(flex: 5, child: StageEditor(c: c)),
      Container(
        color: AppColors.panel,
        child: _Tabs(
          labels: const ['Insert', 'Layers', 'Edit', 'Timeline', 'Scene'],
          icons: const [Icons.add_box_outlined, Icons.layers_outlined, Icons.tune, Icons.view_timeline_outlined, Icons.wallpaper],
          index: mobileTab,
          compact: true,
          onTap: (i) => setState(() => mobileTab = i),
        ),
      ),
      Expanded(
        flex: 5,
        child: Container(
          color: AppColors.panel,
          child: AnimatedSwitcher(duration: const Duration(milliseconds: 180), child: KeyedSubtree(key: ValueKey(mobileTab), child: pages[mobileTab])),
        ),
      ),
    ]);
  }
}

class _EmptySelection extends StatelessWidget {
  const _EmptySelection({super.key});

  @override
  Widget build(BuildContext context) => const Center(
        child: Padding(
          padding: EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(Icons.touch_app_outlined, size: 40, color: AppColors.muted),
            SizedBox(height: 12),
            Text('Select something on the canvas or in Layers to edit every property, morph steps and animations.',
                textAlign: TextAlign.center, style: TextStyle(color: AppColors.muted, fontSize: 12)),
          ]),
        ),
      );
}

class _Tabs extends StatelessWidget {
  const _Tabs({required this.labels, required this.icons, required this.index, required this.onTap, this.compact = false});
  final List<String> labels;
  final List<IconData> icons;
  final int index;
  final ValueChanged<int> onTap;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: compact ? 50 : 42,
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: AppColors.border))),
      child: Row(children: [
        for (var i = 0; i < labels.length; i++)
          Expanded(
            child: InkWell(
              onTap: () => onTap(i),
              child: AnimatedContainer(
                duration: const Duration(milliseconds: 180),
                decoration: BoxDecoration(
                  border: Border(bottom: BorderSide(color: i == index ? AppColors.accent : Colors.transparent, width: 2)),
                ),
                child: compact
                    ? Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icons[i], size: 18, color: i == index ? AppColors.accent : AppColors.muted),
                        const SizedBox(height: 2),
                        Text(labels[i], style: TextStyle(fontSize: 10, color: i == index ? AppColors.text : AppColors.muted)),
                      ])
                    : Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                        Icon(icons[i], size: 15, color: i == index ? AppColors.accent : AppColors.muted),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(labels[i],
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: i == index ? AppColors.text : AppColors.muted)),
                        ),
                      ]),
              ),
            ),
          ),
      ]),
    );
  }
}

class _ModeSwitch extends StatelessWidget {
  const _ModeSwitch({required this.advanced, required this.onChanged, this.compact = false});
  final bool advanced;
  final ValueChanged<bool> onChanged;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    Widget seg(String label, bool value) {
      final on = advanced == value;
      return GestureDetector(
        onTap: () => onChanged(value),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: EdgeInsets.symmetric(horizontal: compact ? 10 : 14, vertical: 6),
          decoration: BoxDecoration(
            color: on ? AppColors.accent : Colors.transparent,
            borderRadius: BorderRadius.circular(16),
          ),
          child: Text(label, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: on ? Colors.white : AppColors.muted)),
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(3),
      decoration: BoxDecoration(color: AppColors.bg, borderRadius: BorderRadius.circular(20), border: Border.all(color: AppColors.border)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [seg('Easy', false), seg('Advanced', true)]),
    );
  }
}

class _PerfBadge extends StatefulWidget {
  const _PerfBadge({required this.c});
  final EditorController c;

  @override
  State<_PerfBadge> createState() => _PerfBadgeState();
}

class _PerfBadgeState extends State<_PerfBadge> {
  double _lastUpdate = 0;
  String _text = '';

  @override
  Widget build(BuildContext context) {
    final rt = widget.c.runtime;
    return AnimatedBuilder(
      animation: rt.frame,
      builder: (_, _) {
        if (rt.realTime - _lastUpdate > 0.5) {
          _lastUpdate = rt.realTime;
          _text = '${rt.quality.fps.round()} fps · ${rt.particleCount} particles · quality ${(rt.quality.scale * 100).round()}%';
        }
        return Text(_text, style: const TextStyle(fontSize: 11, color: AppColors.muted, fontFeatures: [FontFeature.tabularFigures()]));
      },
    );
  }
}
