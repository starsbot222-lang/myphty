import 'dart:async';
import 'dart:math';
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

import 'greeting.dart';
import 'portrait.dart';
import 'sample_face.dart';
import 'strings.dart';
import 'ui.dart';
import 'web_bridge.dart';
import 'word_field.dart';

/// A photo, and how it was made into a portrait.
class Sitting {
  const Sitting(this.photo, this.crop, this.alone, this.light, this.tones);
  final Photo photo;
  final Crop crop;
  final bool alone;
  final double light;
  final String tones;
}

/// Here a photo turns into a portrait of particles. Returns a [Sitting].
class PortraitScreen extends StatefulWidget {
  const PortraitScreen({super.key, this.before, required this.s, required this.palette, this.price = 0});

  /// What to go on with, if one has been here before.
  final Sitting? before;
  final S s;
  final LovePalette palette;

  /// What it costs, together with all else that is paid for once.
  final int price;
  @override
  State<PortraitScreen> createState() => _PortraitScreenState();
}

class _PortraitScreenState extends State<PortraitScreen> {
  S get s => widget.s;
  LovePalette get p => widget.palette;
  late var _photo = widget.before?.photo;
  late var _crop = widget.before?.crop ?? const Crop(0, 0, 1);
  late var _alone = widget.before?.alone ?? true;
  late var _light = widget.before?.light ?? 0.0;

  /// Somebody else's face, to show what this is, until there is a photo.
  late var _tones = widget.before?.tones ?? sampleFace;
  ui.Image? _image;

  /// While the photo is moved one sees it as it is.
  var _moving = false, _bad = false;

  /// Whether the particles come all the way, or only the last of it.
  var _fresh = true;
  Timer? _soon;

  static const _scale = 1.2, _middle = Alignment(0, -.06);

  @override
  void initState() {
    super.initState();
    if (_photo case final photo?) _show(photo);
  }

  @override
  void dispose() {
    _soon?.cancel();
    _image?.dispose();
    super.dispose();
  }

  Future<void> _show(Photo photo) async {
    final image = await photo.image;
    if (!mounted || photo != _photo) return image.dispose();
    setState(() {
      _image?.dispose();
      _image = image;
    });
  }

  Future<void> _pick() async {
    final photo = await pickPhoto(); // inside a tap, or browsers will not ask for a file
    if (!mounted) return;
    if (photo == null) return setState(() => _bad = true);
    setState(() {
      _photo = photo;
      _crop = photo.whole;
      _alone = true;
      _light = 0;
      _bad = false;
      _moving = _fresh = true;
    });
    await _show(photo);
    if (mounted) _later(const Duration(milliseconds: 900));
  }

  void _later(Duration wait) {
    _soon?.cancel();
    _soon = Timer(wait, _develop);
  }

  void _develop() {
    _soon?.cancel();
    setState(() {
      _tones = developPortrait(_photo!, _crop, alone: _alone, light: _light);
      _moving = false;
    });
  }

  void _done() {
    if (_soon?.isActive ?? false) _develop();
    Navigator.pop(context, Sitting(_photo!, _crop, _alone, _light, _tones));
  }

  // Moving and scaling

  late Crop _from;
  late Offset _held;

  void _take(ScaleStartDetails d) {
    _soon?.cancel();
    _from = _crop;
    _held = d.localFocalPoint;
    setState(() {
      _moving = true;
      _fresh = false;
    });
  }

  /// What is under the fingers stays there.
  void _move(Offset to, double zoom, Rect frame) {
    final wide = Crop(_from.x, _from.y, _from.wide / zoom).within(_photo!).wide;
    final at = (_held - frame.center) * (_from.wide / frame.width) - (to - frame.center) * (wide / frame.width);
    setState(() => _crop = Crop(_from.x + at.dx, _from.y + at.dy, wide).within(_photo!));
  }

  void _wheel(PointerSignalEvent e, Rect frame) {
    if (e is! PointerScrollEvent) return;
    _take(ScaleStartDetails(localFocalPoint: e.localPosition));
    _move(e.localPosition, exp(-e.scrollDelta.dy * .0012), frame);
    _later(const Duration(milliseconds: 350));
  }

  Widget _picture() => LayoutBuilder(builder: (_, box) {
        final full = Particles.fitted(box.biggest, _scale);
        final frame = Rect.fromCenter(center: _middle.alongSize(box.biggest), width: full.width, height: full.height);
        final image = _image, shown = _moving && image != null;
        return Listener(
          onPointerSignal: _photo == null ? null : (e) => _wheel(e, frame),
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onScaleStart: _photo == null ? null : _take,
            onScaleUpdate: _photo == null ? null : (d) => _move(d.localFocalPoint, d.scale, frame),
            onScaleEnd: _photo == null ? null : (_) => _later(const Duration(milliseconds: 120)),
            child: Stack(fit: StackFit.expand, children: [
              AnimatedOpacity(
                duration: Duration(milliseconds: shown ? 250 : 500),
                opacity: shown ? 0 : 1,
                child: WordField(
                  palette: p,
                  name: '',
                  shape: _moving ? FieldShape.flight : FieldShape.portrait,
                  dim: 0, // only the particles are wanted
                  portrait: _tones,
                  ahead: _fresh ? 0 : 1.5,
                  center: _middle,
                  scale: _scale,
                ),
              ),
              if (image != null)
                IgnorePointer(
                  child: AnimatedOpacity(
                    duration: Duration(milliseconds: shown ? 200 : 600),
                    opacity: shown ? 1 : 0,
                    child: CustomPaint(painter: _PhotoPainter(image, _crop, frame, p)),
                  ),
                ),
            ]),
          ),
        );
      });

  Widget _note(String text) => Text(text, textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 14, height: 1.35));

  List<Widget> _invitation() => [
        Text(s.portraitAbout, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 17, height: 1.4)),
        const SizedBox(height: 16),
        LoveButton(s.pickPhoto, palette: p, icon: Icons.photo_library_outlined, onTap: _pick),
        const SizedBox(height: 12),
        _note(s.photoStays),
        if (widget.price > 0) ...[const SizedBox(height: 6), _note(s.extrasOnce(widget.price))],
      ];

  List<Widget> _controls() => [
        Row(children: [
          Icon(Icons.brightness_6_outlined, color: p.pale, size: 22),
          Expanded(
            child: SliderTheme(
              data: SliderThemeData(
                activeTrackColor: p.pale,
                inactiveTrackColor: p.pale.withValues(alpha: .3),
                thumbColor: Colors.white,
                overlayColor: p.pale.withValues(alpha: .15),
              ),
              child: Slider(
                value: _light,
                min: -1,
                max: 1,
                semanticFormatterCallback: (v) => '${s.brightness} ${(v * 100).round()}',
                onChanged: (v) {
                  setState(() => _light = v);
                  if (!(_soon?.isActive ?? false)) _later(const Duration(milliseconds: 140));
                },
              ),
            ),
          ),
        ]),
        Wrap(alignment: WrapAlignment.center, spacing: 10, runSpacing: 8, children: [
          LoveChip(s.noBackground, palette: p, on: _alone, onTap: () {
            setState(() => _alone = !_alone);
            _develop();
          }),
          LoveChip(s.otherPhoto, palette: p, onTap: _pick),
        ]),
        const SizedBox(height: 14),
        LoveButton(s.done, palette: p, onTap: _done),
        const SizedBox(height: 10),
        _note(s.photoStays),
      ];

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: p.dark,
        body: LoveBackground(
          palette: p,
          calm: true,
          center: const Alignment(0, -.35),
          child: SafeArea(
            child: Column(children: [
              Row(children: [
                const SizedBox(width: 8),
                IconButton(tooltip: s.back, onPressed: () => Navigator.pop(context), icon: const Icon(Icons.arrow_back, color: Colors.white)),
                Expanded(
                  child: _photo == null
                      ? Text(s.portrait, textAlign: TextAlign.center, style: serifStyle(26, weight: 600))
                      : Text(s.movePhoto, textAlign: TextAlign.center, style: TextStyle(color: p.pale, fontSize: 15)),
                ),
                const SizedBox(width: 56),
              ]),
              Expanded(child: _picture()),
              ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 480),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(24, 4, 24, 18),
                  child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: [
                    if (_bad) ...[
                      Text(s.badPhoto, textAlign: TextAlign.center, style: const TextStyle(color: Colors.white, fontSize: 16)),
                      const SizedBox(height: 12),
                    ],
                    ..._photo == null ? _invitation() : _controls(),
                  ]),
                ),
              ),
            ]),
          ),
        ),
      );
}

/// The photo where the portrait will be, in the colour of the greeting.
class _PhotoPainter extends CustomPainter {
  _PhotoPainter(this.image, this.crop, this.frame, this.palette);
  final ui.Image image;
  final Crop crop;
  final Rect frame;
  final LovePalette palette;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.saveLayer(frame, Paint());
    List<double> row(double k) => [.3 * k, .59 * k, .11 * k, 0, 0];
    final tint = Color.lerp(palette.pale, Colors.white, .35)!;
    canvas.drawImageRect(
        image,
        Rect.fromCenter(center: Offset(crop.x, crop.y), width: crop.wide, height: crop.high),
        frame,
        Paint()
          ..filterQuality = FilterQuality.medium
          ..colorFilter = ColorFilter.matrix([...row(tint.r), ...row(tint.g), ...row(tint.b), 0, 0, 0, 1, 0]));
    // Fades out as the portrait does.
    const clear = Color(0x00000000), full = Color(0xFF000000);
    for (final (from, to, stops) in [
      (frame.centerLeft, frame.centerRight, const [0.0, .16, .84, 1.0]),
      (frame.topCenter, frame.bottomCenter, const [0.0, .08, .8, 1.0]),
    ]) {
      canvas.drawRect(frame, Paint()
        ..blendMode = BlendMode.dstIn
        ..shader = ui.Gradient.linear(from, to, const [clear, full, full, clear], stops));
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PhotoPainter old) => old.image != image || old.crop != crop || old.frame != frame || old.palette != palette;
}
