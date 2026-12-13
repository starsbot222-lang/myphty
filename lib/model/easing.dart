import 'package:flutter/animation.dart';

/// Named easings plus `cubic(x1,y1,x2,y2)` for fully custom bezier curves.
const easingNames = <String>[
  'linear',
  'easeIn',
  'easeOut',
  'easeInOut',
  'easeInCubic',
  'easeOutCubic',
  'easeInOutCubic',
  'easeInQuart',
  'easeOutQuart',
  'easeInExpo',
  'easeOutExpo',
  'easeInOutExpo',
  'easeInBack',
  'easeOutBack',
  'easeInOutBack',
  'elasticIn',
  'elasticOut',
  'bounceOut',
  'bounceIn',
  'decelerate',
  'step',
];

final Map<String, Curve> _cache = {};

class _StepCurve extends Curve {
  const _StepCurve();
  @override
  double transformInternal(double t) => t < 1 ? 0 : 1;
}

Curve parseEasing(String name) {
  final hit = _cache[name];
  if (hit != null) return hit;
  Curve c;
  switch (name) {
    case 'linear':
      c = Curves.linear;
    case 'easeIn':
      c = Curves.easeIn;
    case 'easeOut':
      c = Curves.easeOut;
    case 'easeInOut':
      c = Curves.easeInOut;
    case 'easeInCubic':
      c = Curves.easeInCubic;
    case 'easeOutCubic':
      c = Curves.easeOutCubic;
    case 'easeInOutCubic':
      c = Curves.easeInOutCubic;
    case 'easeInQuart':
      c = Curves.easeInQuart;
    case 'easeOutQuart':
      c = Curves.easeOutQuart;
    case 'easeInExpo':
      c = Curves.easeInExpo;
    case 'easeOutExpo':
      c = Curves.easeOutExpo;
    case 'easeInOutExpo':
      c = Curves.easeInOutExpo;
    case 'easeInBack':
      c = Curves.easeInBack;
    case 'easeOutBack':
      c = Curves.easeOutBack;
    case 'easeInOutBack':
      c = Curves.easeInOutBack;
    case 'elasticIn':
      c = Curves.elasticIn;
    case 'elasticOut':
      c = Curves.elasticOut;
    case 'bounceOut':
      c = Curves.bounceOut;
    case 'bounceIn':
      c = Curves.bounceIn;
    case 'decelerate':
      c = Curves.decelerate;
    case 'step':
      c = const _StepCurve();
    default:
      c = _parseCubic(name) ?? Curves.easeInOut;
  }
  _cache[name] = c;
  return c;
}

Curve? _parseCubic(String s) {
  final m = RegExp(r'cubic\(([^)]*)\)').firstMatch(s.replaceAll(' ', ''));
  if (m == null) return null;
  final parts = m.group(1)!.split(',').map(double.tryParse).toList();
  if (parts.length != 4 || parts.any((e) => e == null)) return null;
  return Cubic(parts[0]!.clamp(0, 1), parts[1]!, parts[2]!.clamp(0, 1), parts[3]!);
}

double ease(String name, double t) {
  final c = t <= 0 ? 0.0 : (t >= 1 ? 1.0 : t);
  if (c == 0 || c == 1) return c;
  return parseEasing(name).transform(c);
}
