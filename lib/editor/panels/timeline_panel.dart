import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../engine/targets.dart';
import '../../model/animation_eval.dart';
import '../../model/project.dart';
import '../editor_controller.dart';
import '../widgets/controls.dart';
import 'inspector.dart';

class TimelinePanel extends StatefulWidget {
  const TimelinePanel({super.key, required this.c});
  final EditorController c;

  @override
  State<TimelinePanel> createState() => _TimelinePanelState();
}

class _TimelinePanelState extends State<TimelinePanel> {
  EditorController get c => widget.c;
  double zoom = 1;
  final _names = ScrollController();
  final _rows = ScrollController();
  final _h = ScrollController();
  bool _syncing = false;

  static const rowH = 50.0;
  static const nameW = 170.0;
  static const rulerH = 26.0;

  @override
  void initState() {
    super.initState();
    _names.addListener(() => _sync(_names, _rows));
    _rows.addListener(() => _sync(_rows, _names));
  }

  void _sync(ScrollController a, ScrollController b) {
    if (_syncing || !b.hasClients) return;
    _syncing = true;
    b.jumpTo(a.offset.clamp(0, b.position.maxScrollExtent));
    _syncing = false;
  }

  @override
  void dispose() {
    _names.dispose();
    _rows.dispose();
    _h.dispose();
    super.dispose();
  }

  double _snap(double t) => (t * 20).roundToDouble() / 20;

  // Drags accumulate raw pixels so slow movements are not lost to snapping.
  double _origin = 0, _acc = 0, _curKey = 0;
  void _dragStart(double origin) {
    _origin = origin;
    _curKey = origin;
    _acc = 0;
  }

  double _dragValue(DragUpdateDetails d, double pps) {
    _acc += d.delta.dx;
    return _snap(_origin + _acc / pps);
  }

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    final layers = p.layers.reversed.toList();
    return Container(
      color: AppColors.panel,
      child: Column(children: [
        _header(),
        const Divider(height: 1, color: AppColors.border),
        Expanded(
          child: LayoutBuilder(builder: (context, cons) {
            final avail = math.max(100.0, cons.maxWidth - nameW);
            final pps = avail / p.duration * zoom;
            final contentW = math.max(avail, p.duration * pps + 40);
            return Row(children: [
              SizedBox(
                width: nameW,
                child: Column(children: [
                  Container(
                    height: rulerH,
                    alignment: Alignment.centerLeft,
                    padding: const EdgeInsets.only(left: 10),
                    child: const Text('LAYERS', style: TextStyle(fontSize: 10, color: AppColors.muted, letterSpacing: 1)),
                  ),
                  Expanded(
                    child: ListView.builder(
                      controller: _names,
                      itemCount: layers.length,
                      itemExtent: rowH,
                      itemBuilder: (_, i) => _nameCell(layers[i]),
                    ),
                  ),
                ]),
              ),
              const VerticalDivider(width: 1, color: AppColors.border),
              Expanded(
                child: Scrollbar(
                  controller: _h,
                  child: SingleChildScrollView(
                    controller: _h,
                    scrollDirection: Axis.horizontal,
                    child: SizedBox(
                      width: contentW,
                      child: Stack(children: [
                        Column(children: [
                          _ruler(pps, contentW),
                          Expanded(
                            child: ListView.builder(
                              controller: _rows,
                              itemCount: layers.length,
                              itemExtent: rowH,
                              itemBuilder: (_, i) => _row(layers[i], pps, contentW),
                            ),
                          ),
                        ]),
                        AnimatedBuilder(
                          animation: c.runtime.frame,
                          builder: (_, _) => Positioned(
                            left: c.clock.t * pps - 1,
                            top: 0,
                            bottom: 0,
                            child: IgnorePointer(
                              child: Container(
                                width: 2,
                                decoration: BoxDecoration(
                                  color: AppColors.accent,
                                  boxShadow: [BoxShadow(color: AppColors.accent.withValues(alpha: 0.6), blurRadius: 6)],
                                ),
                              ),
                            ),
                          ),
                        ),
                      ]),
                    ),
                  ),
                ),
              ),
            ]);
          }),
        ),
      ]),
    );
  }

  Widget _header() {
    return SizedBox(
      height: 38,
      child: Row(children: [
        const SizedBox(width: 6),
        ListenableBuilder(
          listenable: c.clock,
          builder: (_, _) => IconBtn(
            icon: c.clock.playing ? Icons.pause : Icons.play_arrow,
            tooltip: 'Play / pause (Space)',
            onTap: c.clock.toggle,
          ),
        ),
        IconBtn(icon: Icons.replay, tooltip: 'Restart', onTap: () {
          c.runtime.resetInteractions();
          c.clock.restart();
        }),
        const SizedBox(width: 6),
        AnimatedBuilder(
          animation: c.runtime.frame,
          builder: (_, _) => Text(
            '${c.clock.t.toStringAsFixed(2)}s / ${c.project.duration.toStringAsFixed(1)}s',
            style: const TextStyle(fontSize: 12, fontFeatures: [FontFeature.tabularFigures()], color: AppColors.text),
          ),
        ),
        const SizedBox(width: 10),
        IconBtn(
          icon: Icons.repeat,
          active: c.project.loop,
          tooltip: 'Loop',
          onTap: () => c.edit(() => c.project.loop = !c.project.loop),
        ),
        const Spacer(),
        const Text('Zoom', style: TextStyle(fontSize: 11, color: AppColors.muted)),
        SizedBox(
          width: 120,
          child: Slider(value: zoom, min: 0.5, max: 6, onChanged: (v) => setState(() => zoom = v)),
        ),
        const SizedBox(width: 8),
      ]),
    );
  }

  Widget _nameCell(Layer l) {
    final sel = l.id == c.selectedId;
    return InkWell(
      onTap: () => c.select(l.id),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10),
        decoration: BoxDecoration(
          color: sel ? AppColors.accent.withValues(alpha: 0.12) : null,
          border: const Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
        ),
        child: Row(children: [
          Icon(layerIcon(l.type), size: 14, color: sel ? AppColors.accent : AppColors.muted),
          const SizedBox(width: 6),
          Expanded(child: Text(l.name, style: const TextStyle(fontSize: 12), overflow: TextOverflow.ellipsis)),
        ]),
      ),
    );
  }

  Widget _ruler(double pps, double w) {
    void seekAt(double x) {
      c.clock.pause();
      c.seek((x / pps).clamp(0, c.project.duration));
    }

    return GestureDetector(
      onTapDown: (d) => seekAt(d.localPosition.dx),
      onHorizontalDragUpdate: (d) => seekAt(d.localPosition.dx),
      child: CustomPaint(size: Size(w, rulerH), painter: _RulerPainter(pps, c.project.duration)),
    );
  }

  Widget _row(Layer l, double pps, double w) {
    final p = c.project;
    final sel = l.id == c.selectedId;
    final end = l.outTime ?? p.duration;
    final keyTimes = <double>{for (final tr in l.tracks.values) for (final k in tr) k.time}.toList()..sort();
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTapDown: (d) {
        c.select(l.id);
        c.clock.pause();
        c.seek((d.localPosition.dx / pps).clamp(0, p.duration));
      },
      child: Container(
        width: w,
        decoration: BoxDecoration(
          color: sel ? AppColors.accent.withValues(alpha: 0.06) : null,
          border: const Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
        ),
        child: Stack(clipBehavior: Clip.none, children: [
          // Layer life span.
          Positioned(
            left: l.inTime * pps,
            width: math.max(4, (end - l.inTime) * pps),
            top: 2,
            bottom: 2,
            child: Container(
              decoration: BoxDecoration(
                color: Colors.white.withValues(alpha: 0.04),
                borderRadius: BorderRadius.circular(6),
                border: Border.all(color: Colors.white.withValues(alpha: 0.08)),
              ),
            ),
          ),
          _edge(left: l.inTime * pps, origin: () => l.inTime, onDrag: (d) {
            l.inTime = _dragValue(d, pps).clamp(0, end - 0.05);
            c.changed();
          }),
          _edge(left: end * pps - 6, origin: () => l.outTime ?? p.duration, onDrag: (d) {
            l.outTime = _dragValue(d, pps).clamp(l.inTime + 0.05, p.duration);
            c.changed();
          }),
          for (final clip in l.clips) _clipBar(l, clip, pps),
          if (l.particles != null)
            for (final s in l.particles!.morphs) _stepBar(l, s, pps),
          for (final kt in keyTimes)
            Positioned(
              left: kt * pps - 6,
              top: rowH - 16,
              child: GestureDetector(
                onTap: () {
                  c.select(l.id);
                  c.clock.pause();
                  c.seek(kt);
                },
                onHorizontalDragStart: (_) => _dragStart(kt),
                onHorizontalDragUpdate: (d) {
                  final nt = _dragValue(d, pps).clamp(0.0, p.duration);
                  if (nt != _curKey) {
                    c.moveKeyTime(l, _curKey, nt);
                    _curKey = nt;
                  }
                },
                onHorizontalDragEnd: (_) => c.commit(),
                child: const MouseRegion(
                  cursor: SystemMouseCursors.resizeLeftRight,
                  child: Icon(Icons.diamond, size: 12, color: Color(0xFFFFD36F)),
                ),
              ),
            ),
        ]),
      ),
    );
  }

  Widget _edge({required double left, required double Function() origin, required GestureDragUpdateCallback onDrag}) => Positioned(
        left: left,
        top: 2,
        bottom: 2,
        width: 6,
        child: MouseRegion(
          cursor: SystemMouseCursors.resizeLeftRight,
          child: GestureDetector(
            onHorizontalDragStart: (_) => _dragStart(origin()),
            onHorizontalDragUpdate: onDrag,
            onHorizontalDragEnd: (_) => c.commit(),
            child: Container(
              decoration: BoxDecoration(color: Colors.white.withValues(alpha: 0.18), borderRadius: BorderRadius.circular(3)),
            ),
          ),
        ),
      );

  Widget _clipBar(Layer l, AnimClip clip, double pps) {
    final info = effectInfo(clip.effect);
    final color = switch (info.kind) {
      'entrance' => const Color(0xFF3FC98A),
      'exit' => const Color(0xFFFF8A4C),
      _ => AppColors.accent2,
    };
    final sel = c.selectedClipId == clip.id;
    final width = math.max(10.0, clip.duration * pps);
    return Positioned(
      left: clip.start * pps,
      top: 5,
      width: width,
      height: 18,
      child: GestureDetector(
        onTap: () {
          c.select(l.id);
          c.selectedClipId = clip.id;
          c.changed();
        },
        onHorizontalDragStart: (_) => _dragStart(clip.start),
        onHorizontalDragUpdate: (d) {
          clip.start = _dragValue(d, pps).clamp(0, c.project.duration);
          c.selectedClipId = clip.id;
          c.changed();
        },
        onHorizontalDragEnd: (_) => c.commit(),
        child: Container(
          decoration: BoxDecoration(
            color: color.withValues(alpha: sel ? 0.9 : 0.6),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: sel ? Colors.white : color),
          ),
          child: Row(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 5),
                child: Text('${info.label}${clip.loop ? ' ↻' : ''}',
                    style: const TextStyle(fontSize: 10, color: Colors.white, fontWeight: FontWeight.w600),
                    overflow: TextOverflow.clip,
                    maxLines: 1),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                onHorizontalDragStart: (_) => _dragStart(clip.duration),
                onHorizontalDragUpdate: (d) {
                  clip.duration = _dragValue(d, pps).clamp(0.05, 30);
                  c.changed();
                },
                onHorizontalDragEnd: (_) => c.commit(),
                child: Container(width: 7, color: Colors.white24),
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _stepBar(Layer l, MorphStep s, double pps) {
    final sel = c.selectedStepId == s.id;
    final label = targetKinds.firstWhere((k) => k.id == s.target.kind, orElse: () => targetKinds.first).label;
    return Positioned(
      left: s.time * pps,
      top: 25,
      width: math.max(12.0, s.duration * pps),
      height: 16,
      child: GestureDetector(
        onTap: () {
          c.select(l.id);
          c.selectedStepId = s.id;
          c.changed();
        },
        onHorizontalDragStart: (_) => _dragStart(s.time),
        onHorizontalDragUpdate: (d) {
          s.time = _dragValue(d, pps).clamp(0, c.project.duration);
          c.selectedStepId = s.id;
          c.changed();
        },
        onHorizontalDragEnd: (_) => c.commit(),
        child: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(colors: [
              AppColors.accent.withValues(alpha: sel ? 0.95 : 0.65),
              AppColors.accent.withValues(alpha: 0.15),
            ]),
            borderRadius: BorderRadius.circular(5),
            border: Border.all(color: sel ? Colors.white : AppColors.accent.withValues(alpha: 0.7)),
          ),
          child: Row(children: [
            Expanded(
              child: Padding(
                padding: const EdgeInsets.only(left: 4),
                child: Text('✦ ${s.transition} → ${s.target.kind == 'text' ? '"${s.target.text}"' : label}',
                    style: const TextStyle(fontSize: 9.5, color: Colors.white),
                    maxLines: 1,
                    overflow: TextOverflow.clip),
              ),
            ),
            MouseRegion(
              cursor: SystemMouseCursors.resizeLeftRight,
              child: GestureDetector(
                onHorizontalDragStart: (_) => _dragStart(s.duration),
                onHorizontalDragUpdate: (d) {
                  s.duration = _dragValue(d, pps).clamp(0.05, 20);
                  c.changed();
                },
                onHorizontalDragEnd: (_) => c.commit(),
                child: Container(width: 7, color: Colors.white24),
              ),
            ),
          ]),
        ),
      ),
    );
  }
}

class _RulerPainter extends CustomPainter {
  _RulerPainter(this.pps, this.duration);
  final double pps;
  final double duration;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.drawRect(Offset.zero & size, Paint()..color = AppColors.panel2);
    final minor = Paint()
      ..color = AppColors.border
      ..strokeWidth = 1;
    final major = Paint()
      ..color = AppColors.muted
      ..strokeWidth = 1;
    final step = pps < 30 ? 2.0 : (pps > 160 ? 0.25 : 0.5);
    for (var t = 0.0; t <= duration + 0.001; t += step) {
      final x = t * pps;
      final isMajor = (t - t.roundToDouble()).abs() < 0.001;
      canvas.drawLine(Offset(x, isMajor ? 10 : 17), Offset(x, size.height), isMajor ? major : minor);
      if (isMajor && (pps >= 30 || t % 2 == 0)) {
        final tp = TextPainter(
          text: TextSpan(text: '${t.round()}s', style: const TextStyle(fontSize: 9, color: AppColors.muted)),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(x + 3, 1));
      }
    }
    canvas.drawRect(
        Rect.fromLTWH(duration * pps, 0, size.width - duration * pps, size.height), Paint()..color = Colors.black26);
  }

  @override
  bool shouldRepaint(covariant _RulerPainter old) => old.pps != pps || old.duration != duration;
}
