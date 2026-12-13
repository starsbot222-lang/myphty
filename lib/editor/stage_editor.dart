import 'dart:math' as math;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../model/animation_eval.dart';
import '../model/project.dart';
import '../scene/scene_view.dart';
import 'editor_controller.dart';
import 'widgets/controls.dart';

enum _Drag { none, move, resize, rotate }

class StageEditor extends StatefulWidget {
  const StageEditor({super.key, required this.c});
  final EditorController c;

  @override
  State<StageEditor> createState() => _StageEditorState();
}

class _StageEditorState extends State<StageEditor> {
  EditorController get c => widget.c;
  double zoom = 1;
  double _scale = 1;
  _Drag _mode = _Drag.none;
  Offset _p0 = Offset.zero;
  double _sx0 = 0, _sy0 = 0, _w0 = 0, _h0 = 0, _rot0 = 0, _a0 = 0;
  int _cx = 1, _cy = 1;
  bool _guideV = false, _guideH = false;
  String? _hover;
  DateTime _lastDown = DateTime(0);
  String? _lastDownId;

  Iterable<Layer> _pickable() => c.project.layers.reversed.where((l) => l.visible && !l.locked);

  LayerState _st(Layer l) => evalLayer(l, c.clock.t);

  Layer? _hit(Offset p) {
    for (final l in _pickable()) {
      final st = _st(l);
      if (!st.active) continue;
      if (hitLayer(p, st, l.width, l.height)) return l;
    }
    return null;
  }

  void _down(PointerDownEvent e) {
    final p = e.localPosition;
    final sel = c.selected;
    final hs = 12 / _scale;
    if (e.buttons & kSecondaryMouseButton != 0) {
      final l = _hit(p);
      if (l != null) {
        c.select(l.id);
        _contextMenu(e.position, l);
      }
      return;
    }
    if (sel != null && !sel.locked) {
      final st = _st(sel);
      final rh = _rotateHandle(sel, st);
      if ((p - rh).distance < hs * 1.2) {
        _begin(_Drag.rotate, sel, st, p);
        return;
      }
      final corners = _corners(sel, st);
      for (var i = 0; i < 4; i++) {
        if ((p - corners[i]).distance < hs) {
          _cx = (i == 0 || i == 3) ? -1 : 1;
          _cy = i < 2 ? -1 : 1;
          _begin(_Drag.resize, sel, st, p);
          return;
        }
      }
    }
    final l = _hit(p);
    if (l == null) {
      c.select(null);
      return;
    }
    final now = DateTime.now();
    final dbl = _lastDownId == l.id && now.difference(_lastDown).inMilliseconds < 350;
    _lastDown = now;
    _lastDownId = l.id;
    c.select(l.id);
    if (dbl) {
      _onDoubleTap(l);
      return;
    }
    _begin(_Drag.move, l, _st(l), p);
  }

  void _begin(_Drag m, Layer l, LayerState st, Offset p) {
    _mode = m;
    _p0 = p;
    _sx0 = st.x;
    _sy0 = st.y;
    _w0 = l.width;
    _h0 = l.height;
    _rot0 = st.rotation;
    _a0 = math.atan2(p.dy - st.y, p.dx - st.x);
  }

  void _move(PointerMoveEvent e) {
    final p = e.localPosition;
    final l = c.selected;
    if (_mode == _Drag.none || l == null) return;
    final shift = HardwareKeyboard.instance.isShiftPressed;
    switch (_mode) {
      case _Drag.move:
        var nx = _sx0 + (p.dx - _p0.dx), ny = _sy0 + (p.dy - _p0.dy);
        final snap = 8 / _scale;
        _guideV = (nx - c.project.width / 2).abs() < snap;
        _guideH = (ny - c.project.height / 2).abs() < snap;
        if (_guideV) nx = c.project.width / 2;
        if (_guideH) ny = c.project.height / 2;
        c.setProp(l, 'x', nx);
        c.setProp(l, 'y', ny);
      case _Drag.resize:
        final st = _st(l);
        final a = -_rot0 * math.pi / 180;
        final d = p - _p0;
        final ld = Offset(d.dx * math.cos(a) - d.dy * math.sin(a), d.dx * math.sin(a) + d.dy * math.cos(a)) / st.scale;
        var nw = math.max(8.0, _w0 + _cx * ld.dx), nh = math.max(8.0, _h0 + _cy * ld.dy);
        final keep = shift || l.type == LayerType.image || l.type == LayerType.text;
        if (keep) {
          final k = math.max(nw / _w0, nh / _h0);
          nw = math.max(8, _w0 * k);
          nh = math.max(8, _h0 * k);
        }
        final sh = Offset(_cx * (nw - _w0) / 2, _cy * (nh - _h0) / 2) * st.scale;
        final r = _rot0 * math.pi / 180;
        l.width = nw;
        l.height = nh;
        c.setProp(l, 'x', _sx0 + sh.dx * math.cos(r) - sh.dy * math.sin(r));
        c.setProp(l, 'y', _sy0 + sh.dx * math.sin(r) + sh.dy * math.cos(r));
      case _Drag.rotate:
        final a = math.atan2(p.dy - _sy0, p.dx - _sx0);
        var deg = _rot0 + (a - _a0) * 180 / math.pi;
        final snapped = (deg / 15).roundToDouble() * 15;
        if (shift || (deg - snapped).abs() < 3) deg = snapped;
        c.setProp(l, 'rotation', deg);
      case _Drag.none:
        break;
    }
  }

  void _up(PointerEvent e) {
    if (_mode != _Drag.none) c.commit();
    _mode = _Drag.none;
    _guideV = _guideH = false;
  }

  void _hoverAt(PointerHoverEvent e) {
    c.runtime.pointer = e.localPosition;
    final h = _hit(e.localPosition)?.id;
    if (h != _hover) setState(() => _hover = h);
  }

  List<Offset> _corners(Layer l, LayerState st) => [
        fromLayerLocal(Offset.zero, st, l.width, l.height),
        fromLayerLocal(Offset(l.width, 0), st, l.width, l.height),
        fromLayerLocal(Offset(l.width, l.height), st, l.width, l.height),
        fromLayerLocal(Offset(0, l.height), st, l.width, l.height),
      ];

  Offset _rotateHandle(Layer l, LayerState st) {
    final top = fromLayerLocal(Offset(l.width / 2, 0), st, l.width, l.height);
    final a = st.rotation * math.pi / 180;
    return top + Offset(math.sin(a), -math.cos(a)) * (32 / _scale);
  }

  Future<void> _onDoubleTap(Layer l) async {
    if (l.type != LayerType.text) return;
    final ctl = TextEditingController(text: l.text!.text);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.panel,
        title: const Text('Edit text'),
        content: SizedBox(
          width: 420,
          child: TextField(controller: ctl, autofocus: true, minLines: 2, maxLines: 6),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text), child: const Text('Save')),
        ],
      ),
    );
    if (v != null) c.edit(() => l.text!.text = v);
  }

  Future<void> _contextMenu(Offset global, Layer l) async {
    final r = await showMenu<String>(
      context: context,
      color: AppColors.panel2,
      position: RelativeRect.fromLTRB(global.dx, global.dy, global.dx + 1, global.dy + 1),
      items: const [
        PopupMenuItem(value: 'dup', child: Text('Duplicate')),
        PopupMenuItem(value: 'front', child: Text('Bring to front')),
        PopupMenuItem(value: 'back', child: Text('Send to back')),
        PopupMenuItem(value: 'lock', child: Text('Lock / unlock')),
        PopupMenuItem(value: 'hide', child: Text('Hide')),
        PopupMenuItem(value: 'del', child: Text('Delete')),
      ],
    );
    switch (r) {
      case 'dup':
        c.duplicateLayer(l.id);
      case 'front':
        c.bringToFront(l.id);
      case 'back':
        c.sendToBack(l.id);
      case 'lock':
        c.edit(() => l.locked = !l.locked);
      case 'hide':
        c.edit(() => l.visible = false);
      case 'del':
        c.deleteLayer(l.id);
    }
  }

  @override
  Widget build(BuildContext context) {
    final p = c.project;
    return LayoutBuilder(builder: (context, cons) {
      const pad = 28.0;
      final fit = math.min((cons.maxWidth - pad * 2) / p.width, (cons.maxHeight - pad * 2) / p.height);
      _scale = math.max(0.01, fit * zoom);
      final w = p.width * _scale, h = p.height * _scale;
      final stage = Container(
        width: w,
        height: h,
        decoration: BoxDecoration(boxShadow: [
          BoxShadow(color: Colors.black.withValues(alpha: 0.6), blurRadius: 30, offset: const Offset(0, 10)),
        ]),
        child: FittedBox(
          child: SizedBox(
            width: p.width,
            height: p.height,
            child: Stack(children: [
              StageView(project: p, runtime: c.runtime, clock: c.clock, editor: true),
              Positioned.fill(
                child: MouseRegion(
                  cursor: _hover != null ? SystemMouseCursors.move : SystemMouseCursors.basic,
                  onExit: (_) => c.runtime.pointer = null,
                  child: Listener(
                    behavior: HitTestBehavior.opaque,
                    onPointerDown: _down,
                    onPointerMove: _move,
                    onPointerUp: _up,
                    onPointerCancel: _up,
                    onPointerHover: _hoverAt,
                    onPointerSignal: (s) {
                      if (s is PointerScrollEvent && HardwareKeyboard.instance.isControlPressed) {
                        setState(() => zoom = (zoom * (s.scrollDelta.dy > 0 ? 0.9 : 1.1)).clamp(0.2, 4.0));
                      }
                    },
                    child: CustomPaint(painter: _GizmoPainter(this)),
                  ),
                ),
              ),
            ]),
          ),
        ),
      );
      final content = SizedBox(
        width: math.max(cons.maxWidth, w + pad * 2),
        height: math.max(cons.maxHeight, h + pad * 2),
        child: Center(child: stage),
      );
      return Stack(children: [
        Positioned.fill(
          child: zoom <= 1
              ? content
              : Scrollbar(
                  child: SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: SingleChildScrollView(child: content),
                  ),
                ),
        ),
        Positioned(
          right: 10,
          bottom: 10,
          child: Container(
            decoration: BoxDecoration(color: AppColors.panel, borderRadius: BorderRadius.circular(10), border: Border.all(color: AppColors.border)),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              IconBtn(icon: Icons.remove, tooltip: 'Zoom out', onTap: () => setState(() => zoom = (zoom / 1.2).clamp(0.2, 4.0))),
              GestureDetector(
                onTap: () => setState(() => zoom = 1),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 4),
                  child: Text('${(zoom * 100).round()}%', style: const TextStyle(fontSize: 12, color: AppColors.muted)),
                ),
              ),
              IconBtn(icon: Icons.add, tooltip: 'Zoom in (Ctrl + scroll)', onTap: () => setState(() => zoom = (zoom * 1.2).clamp(0.2, 4.0))),
            ]),
          ),
        ),
      ]);
    });
  }
}

class _GizmoPainter extends CustomPainter {
  _GizmoPainter(this.s) : super(repaint: s.c.runtime.frame);
  final _StageEditorState s;

  @override
  void paint(Canvas canvas, Size size) {
    final c = s.c;
    final k = 1 / s._scale;
    if (s._guideV || s._guideH) {
      final gp = Paint()
        ..color = AppColors.accent2
        ..strokeWidth = k;
      if (s._guideV) canvas.drawLine(Offset(size.width / 2, 0), Offset(size.width / 2, size.height), gp);
      if (s._guideH) canvas.drawLine(Offset(0, size.height / 2), Offset(size.width, size.height / 2), gp);
    }
    final hover = c.project.layerById(s._hover);
    if (hover != null && hover.id != c.selectedId) {
      final st = s._st(hover);
      final pts = s._corners(hover, st);
      canvas.drawPath(
          Path()..addPolygon(pts, true),
          Paint()
            ..style = PaintingStyle.stroke
            ..strokeWidth = k
            ..color = AppColors.accent.withValues(alpha: 0.6));
    }
    final l = c.selected;
    if (l == null) return;
    final st = s._st(l);
    final pts = s._corners(l, st);
    final outline = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.5 * k
      ..color = l.locked ? Colors.white54 : (st.active ? AppColors.accent : Colors.amber);
    canvas.drawPath(Path()..addPolygon(pts, true), outline);
    if (l.locked) return;
    final rh = s._rotateHandle(l, st);
    final top = fromLayerLocal(Offset(l.width / 2, 0), st, l.width, l.height);
    canvas.drawLine(top, rh, outline);
    final fill = Paint()..color = Colors.white;
    canvas.drawCircle(rh, 6 * k, fill);
    canvas.drawCircle(rh, 6 * k, outline);
    for (final p in pts) {
      final r = Rect.fromCenter(center: p, width: 10 * k, height: 10 * k);
      canvas.drawRect(r, fill);
      canvas.drawRect(r, outline);
    }
  }

  @override
  bool shouldRepaint(covariant _GizmoPainter old) => true;
}
