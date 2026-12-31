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
