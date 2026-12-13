import 'dart:convert';

import 'package:flutter/foundation.dart';

import '../model/animation_eval.dart';
import '../model/project.dart';
import '../scene/runtime.dart';

class EditorController extends ChangeNotifier {
  EditorController(this.project, {this.advanced = true}) {
    clock = SceneClock(duration: project.duration, loop: project.loop);
    runtime = SceneRuntime();
    _last = _snap();
  }

  Project project;
  bool advanced;
  late final SceneClock clock;
  late final SceneRuntime runtime;

  String? selectedId;
  String? selectedClipId;
  String? selectedStepId;

  /// Device frame for the live canvas preview: none, desktop, mobile.
  String previewFrame = 'none';

  final List<String> _undo = [];
  final List<String> _redo = [];
  late String _last;

  bool get canUndo => _undo.isNotEmpty;
  bool get canRedo => _redo.isNotEmpty;

  Layer? get selected => project.layerById(selectedId);

  String _snap() => jsonEncode(project.toJson());

  // -------------------------------------------------------------------------
  // History
  // -------------------------------------------------------------------------

  /// Live change (e.g. while dragging a slider) without a history entry.
  void changed() => notifyListeners();

  void commit() {
    final s = _snap();
    if (s == _last) {
      notifyListeners();
      return;
    }
    _undo.add(_last);
    if (_undo.length > 100) _undo.removeAt(0);
    _redo.clear();
    _last = s;
    notifyListeners();
  }

  void edit(VoidCallback fn) {
    fn();
    commit();
  }

  void undo() {
    if (_undo.isEmpty) return;
    _redo.add(_last);
    _last = _undo.removeLast();
    _restore(_last);
  }

  void redo() {
    if (_redo.isEmpty) return;
    _undo.add(_last);
    _last = _redo.removeLast();
    _restore(_last);
  }

  void _restore(String s) {
    project = Project.fromJson(jsonDecode(s) as Map, assets: project.assets);
    if (project.layerById(selectedId) == null) selectedId = null;
    notifyListeners();
  }

  void loadProject(Project p, {bool? advancedMode}) {
    project = p;
    if (advancedMode != null) advanced = advancedMode;
    selectedId = null;
    _undo.clear();
    _redo.clear();
    _last = _snap();
    runtime.resetInteractions();
    clock.seek(0);
    clock.play();
    notifyListeners();
  }

  String exportJson() => const JsonEncoder.withIndent(' ').convert(project.toJson(includeAssets: true));

  // -------------------------------------------------------------------------
  // Selection & layers
  // -------------------------------------------------------------------------

  void select(String? id) {
    if (selectedId == id) return;
    selectedId = id;
    selectedClipId = null;
    selectedStepId = null;
    notifyListeners();
  }

  void setMode(bool adv) {
    advanced = adv;
    notifyListeners();
  }

  void addLayer(Layer l, {bool keepPosition = false}) {
    if (!keepPosition) {
      l.x = project.width / 2;
      l.y = project.height / 2;
    }
    project.layers.add(l);
    selectedId = l.id;
    commit();
  }

  void deleteLayer(String id) {
    project.layers.removeWhere((l) => l.id == id);
    if (selectedId == id) selectedId = null;
    commit();
  }

  void duplicateLayer(String id) {
    final i = project.layers.indexWhere((l) => l.id == id);
    if (i < 0) return;
    final d = project.layers[i].duplicate();
    d.x += 30;
    d.y += 30;
    for (final t in d.tracks.entries) {
      if (t.key == 'x' || t.key == 'y') {
        for (final k in t.value) {
          k.value += 30;
        }
      }
    }
    project.layers.insert(i + 1, d);
    selectedId = d.id;
    commit();
  }

  /// delta > 0 moves towards the front.
  void moveLayer(String id, int delta) {
    final i = project.layers.indexWhere((l) => l.id == id);
    if (i < 0) return;
    final j = (i + delta).clamp(0, project.layers.length - 1);
    if (i == j) return;
    final l = project.layers.removeAt(i);
    project.layers.insert(j, l);
    commit();
  }

  void bringToFront(String id) => moveLayer(id, project.layers.length);
  void sendToBack(String id) => moveLayer(id, -project.layers.length);

  /// Reorder in a top-first list (as shown in the layers panel).
  void reorderTopFirst(int oldIndex, int newIndex) {
    final n = project.layers.length;
    if (newIndex > oldIndex) newIndex--;
    final from = n - 1 - oldIndex, to = n - 1 - newIndex;
    final l = project.layers.removeAt(from);
    project.layers.insert(to, l);
    commit();
  }

  // -------------------------------------------------------------------------
  // Animatable properties
  // -------------------------------------------------------------------------

  double valueAt(Layer l, String prop) => evalTrack(l.tracks[prop] ?? const [], clock.t, l.baseValue(prop));

  double get _t => (clock.t * 100).roundToDouble() / 100;

  Keyframe? keyAt(Layer l, String prop) {
    for (final k in l.tracks[prop] ?? const <Keyframe>[]) {
      if ((k.time - _t).abs() < 0.03) return k;
    }
    return null;
  }

  bool isAnimated(Layer l, String prop) => (l.tracks[prop] ?? const []).isNotEmpty;

  /// After-Effects style: once a property has keyframes, edits create or
  /// update a keyframe at the playhead; otherwise they change the base value.
  void setProp(Layer l, String prop, double v) {
    final tr = l.tracks[prop];
    if (tr != null && tr.isNotEmpty) {
      final k = keyAt(l, prop);
      if (k != null) {
        k.value = v;
      } else {
        tr.add(Keyframe(time: _t, value: v));
        tr.sort((a, b) => a.time.compareTo(b.time));
      }
    } else {
      l.setBase(prop, v);
    }
    notifyListeners();
  }

  void toggleKeyframe(Layer l, String prop) {
    final k = keyAt(l, prop);
    final tr = l.tracks.putIfAbsent(prop, () => []);
    if (k != null) {
      final v = valueAt(l, prop);
      tr.remove(k);
      if (tr.isEmpty) {
        l.tracks.remove(prop);
        l.setBase(prop, v);
      }
    } else {
      tr.add(Keyframe(time: _t, value: valueAt(l, prop)));
      tr.sort((a, b) => a.time.compareTo(b.time));
    }
    commit();
  }

  void clearTrack(Layer l, String prop) {
    final v = valueAt(l, prop);
    l.tracks.remove(prop);
    l.setBase(prop, v);
    commit();
  }

  /// Moves every keyframe of [l] at time [from] to [to] (timeline drag).
  void moveKeyTime(Layer l, double from, double to) {
    for (final tr in l.tracks.values) {
      for (final k in tr) {
        if ((k.time - from).abs() < 0.001) k.time = to;
      }
    }
    sortTracks(l);
    notifyListeners();
  }

  void seek(double t) {
    clock.seek(t);
    notifyListeners();
  }
}
