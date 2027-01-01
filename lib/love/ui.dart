import 'dart:async';

import 'package:flutter/material.dart';

import 'greeting.dart';

class LoveButton extends StatelessWidget {
  const LoveButton(this.label, {super.key, required this.onTap, required this.palette, this.outlined = false, this.icon});
  final String label;
  final VoidCallback onTap;
  final LovePalette palette;
  final bool outlined;
  final IconData? icon;

  @override
  Widget build(BuildContext context) => DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(20),
          boxShadow: outlined ? null : [BoxShadow(color: palette.accent.withValues(alpha: .45), blurRadius: 28)],
        ),
        child: FilledButton(
          onPressed: onTap,
          style: FilledButton.styleFrom(
            minimumSize: const Size.fromHeight(58),
            padding: const EdgeInsets.symmetric(horizontal: 12), // two of them fit side by side on a small phone
            backgroundColor: outlined ? palette.dark.withValues(alpha: .5) : palette.accent,
            foregroundColor: Colors.white,
            side: outlined ? BorderSide(color: palette.pale.withValues(alpha: .45)) : null,
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            textStyle: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
          ),
          child: Row(mainAxisSize: MainAxisSize.min, children: [
            if (icon != null) ...[Icon(icon, size: 20), const SizedBox(width: 10)],
            Flexible(child: Text(label, textAlign: TextAlign.center)),
          ]),
        ),
      );
}

InputDecoration loveInput(LovePalette p, String hint, {TextStyle? hintStyle}) {
  OutlineInputBorder border(Color c) =>
      OutlineInputBorder(borderRadius: BorderRadius.circular(20), borderSide: BorderSide(color: c, width: 1.4));
  return InputDecoration(
    hintText: hint,
    hintMaxLines: 4,
    counterText: '',
    hintStyle: hintStyle ?? TextStyle(color: p.pale.withValues(alpha: .62)),
    filled: true,
    fillColor: p.dark.withValues(alpha: .72),
    contentPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 18),
    enabledBorder: border(p.pale.withValues(alpha: .35)),
    focusedBorder: border(p.pale),
  );
}

/// An arrow that leads to the other kind of greeting and keeps beckoning.
class TurnButton extends StatefulWidget {
  const TurnButton(this.label, {super.key, required this.onTap, required this.palette, this.back = false});

  /// Where it leads, for those who listen to the page.
  final String label;
  final VoidCallback onTap;
  final LovePalette palette;

  /// Whether it points to the left.
  final bool back;
  @override
  State<TurnButton> createState() => _TurnButtonState();
}

class _TurnButtonState extends State<TurnButton> with SingleTickerProviderStateMixin {
  late final _beckon = AnimationController(vsync: this, duration: const Duration(milliseconds: 1600))..repeat();

  /// Out and back, then a rest.
  late final _step = TweenSequence([
    TweenSequenceItem(tween: Tween(begin: 0.0, end: 1.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 25),
    TweenSequenceItem(tween: Tween(begin: 1.0, end: 0.0).chain(CurveTween(curve: Curves.easeInOut)), weight: 35),
    TweenSequenceItem(tween: ConstantTween(0.0), weight: 40),
  ]).animate(_beckon);

  @override
  void dispose() {
    _beckon.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final p = widget.palette, side = widget.back ? -1.0 : 1.0;
    return Semantics(
      button: true,
      label: widget.label,
      child: RepaintBoundary(
        child: AnimatedBuilder(
          animation: _step,
          builder: (_, child) => Transform.translate(offset: Offset(5 * side * _step.value, 0), child: child),
          child: Material(
            color: p.accent,
            shape: const CircleBorder(),
            clipBehavior: Clip.antiAlias,
            child: InkWell(
              onTap: widget.onTap,
              child: Padding(
                padding: const EdgeInsets.all(11),
                child: Icon(widget.back ? Icons.arrow_back_rounded : Icons.arrow_forward_rounded, color: Colors.white, size: 26),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// A picture of the app. It comes over the network, which may fail on a phone:
/// then it is asked for again a few times.
class Picture extends StatefulWidget {
  const Picture(this.asset, {super.key, this.width, this.height, this.missing = const SizedBox()});
  final String asset;
  final double? width, height;

  /// Stands there while it cannot be had.
  final Widget missing;
  @override
  State<Picture> createState() => _PictureState();
}

class _PictureState extends State<Picture> {
  int _tries = 0;
  Timer? _again;

  @override
  void dispose() {
    _again?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Image.asset(
        widget.asset,
        key: ValueKey(_tries),
        width: widget.width,
        height: widget.height,
        excludeFromSemantics: true,
        filterQuality: FilterQuality.medium,
        frameBuilder: (_, child, frame, now) =>
            now ? child : AnimatedOpacity(opacity: frame == null ? 0 : 1, duration: const Duration(milliseconds: 350), child: child),
        errorBuilder: (_, _, _) {
          if (_tries < 6 && !(_again?.isActive ?? false)) {
            _again = Timer(Duration(milliseconds: 700 * (_tries + 1)), () {
              if (mounted) setState(() => _tries++);
            });
          }
          return widget.missing;
        },
      );
}

class LoveChip extends StatelessWidget {
  const LoveChip(this.label, {super.key, required this.onTap, required this.palette, this.on = false});
  final String label;
  final VoidCallback onTap;
  final LovePalette palette;

  /// Whether it is the one chosen.
  final bool on;

  @override
  Widget build(BuildContext context) => Material(
        color: on ? palette.accent : palette.pale.withValues(alpha: .16),
        shape: const StadiumBorder(),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 13),
            child: Text(label, style: const TextStyle(color: Colors.white, fontSize: 15)),
          ),
        ),
      );
}
