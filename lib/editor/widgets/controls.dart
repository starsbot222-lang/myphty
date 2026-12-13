import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

class AppColors {
  static const bg = Color(0xFF0E0E16);
  static const panel = Color(0xFF161622);
  static const panel2 = Color(0xFF1D1D2C);
  static const border = Color(0xFF2A2A3C);
  static const text = Color(0xFFE9E9F2);
  static const muted = Color(0xFF8D8DA6);
  static const accent = Color(0xFFFF4F8B);
  static const accent2 = Color(0xFF7B5CFF);
}

const _labelStyle = TextStyle(fontSize: 12, color: AppColors.muted);

class Section extends StatefulWidget {
  const Section({super.key, required this.title, required this.children, this.initiallyOpen = true, this.trailing, this.icon});
  final String title;
  final List<Widget> children;
  final bool initiallyOpen;
  final Widget? trailing;
  final IconData? icon;

  @override
  State<Section> createState() => _SectionState();
}

class _SectionState extends State<Section> {
  late bool open = widget.initiallyOpen;

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: AppColors.panel2,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        InkWell(
          borderRadius: BorderRadius.circular(10),
          onTap: () => setState(() => open = !open),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(12, 10, 8, 10),
            child: Row(children: [
              if (widget.icon != null) ...[Icon(widget.icon, size: 16, color: AppColors.accent), const SizedBox(width: 8)],
              Expanded(
                  child: Text(widget.title,
                      style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.text))),
              ?widget.trailing,
              AnimatedRotation(
                turns: open ? 0.5 : 0,
                duration: const Duration(milliseconds: 200),
                child: const Icon(Icons.expand_more, size: 18, color: AppColors.muted),
              ),
            ]),
          ),
        ),
        AnimatedSize(
          duration: const Duration(milliseconds: 220),
          curve: Curves.easeOutCubic,
          alignment: Alignment.topCenter,
          child: open
              ? Padding(
                  padding: const EdgeInsets.fromLTRB(12, 0, 12, 12),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: widget.children),
                )
              : const SizedBox(width: double.infinity),
        ),
      ]),
    );
  }
}

class SliderRow extends StatelessWidget {
  const SliderRow({
    super.key,
    required this.label,
    required this.value,
    required this.min,
    required this.max,
    required this.onChanged,
    this.onEnd,
    this.decimals = 0,
    this.suffix = '',
    this.leading,
  });
  final String label;
  final double value;
  final double min;
  final double max;
  final ValueChanged<double> onChanged;
  final VoidCallback? onEnd;
  final int decimals;
  final String suffix;
  final Widget? leading;

  @override
  Widget build(BuildContext context) {
    final v = value.isFinite ? value : min;
    return Padding(
      padding: const EdgeInsets.only(top: 4),
      child: Row(children: [
        ?leading,
        SizedBox(width: 92, child: Text(label, style: _labelStyle, overflow: TextOverflow.ellipsis)),
        Expanded(
          child: SliderTheme(
            data: SliderTheme.of(context).copyWith(
              trackHeight: 3,
              thumbShape: const RoundSliderThumbShape(enabledThumbRadius: 6),
              overlayShape: const RoundSliderOverlayShape(overlayRadius: 12),
            ),
            child: Slider(
              value: v.clamp(min, max),
              min: min,
              max: max,
              onChanged: onChanged,
              onChangeEnd: (_) => onEnd?.call(),
            ),
          ),
        ),
        SizedBox(
          width: 58,
          child: NumberField(
            value: v,
            decimals: decimals,
            suffix: suffix,
            onSubmitted: (n) {
              onChanged(n);
              onEnd?.call();
            },
          ),
        ),
      ]),
    );
  }
}

class NumberField extends StatefulWidget {
  const NumberField({super.key, required this.value, required this.onSubmitted, this.decimals = 0, this.suffix = ''});
  final double value;
  final ValueChanged<double> onSubmitted;
  final int decimals;
  final String suffix;

  @override
  State<NumberField> createState() => _NumberFieldState();
}

class _NumberFieldState extends State<NumberField> {
  late final TextEditingController _c = TextEditingController(text: _fmt());
  final _f = FocusNode();

  String _fmt() => widget.value.toStringAsFixed(widget.decimals);

  @override
  void didUpdateWidget(covariant NumberField old) {
    super.didUpdateWidget(old);
    if (!_f.hasFocus && _c.text != _fmt()) _c.text = _fmt();
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  void _submit() {
    final n = double.tryParse(_c.text.replaceAll(widget.suffix, '').trim());
    if (n != null) widget.onSubmitted(n);
  }

  @override
  Widget build(BuildContext context) {
    return TextField(
      controller: _c,
      focusNode: _f,
      style: const TextStyle(fontSize: 12, color: AppColors.text),
      textAlign: TextAlign.right,
      keyboardType: const TextInputType.numberWithOptions(decimal: true, signed: true),
      decoration: InputDecoration(
        isDense: true,
        suffixText: widget.suffix.isEmpty ? null : widget.suffix,
        suffixStyle: _labelStyle,
        contentPadding: const EdgeInsets.symmetric(horizontal: 6, vertical: 6),
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppColors.border)),
        enabledBorder:
            OutlineInputBorder(borderRadius: BorderRadius.circular(6), borderSide: const BorderSide(color: AppColors.border)),
      ),
      onSubmitted: (_) => _submit(),
      onTapOutside: (_) {
        if (_f.hasFocus) {
          _submit();
          _f.unfocus();
        }
      },
    );
  }
}

class LabeledRow extends StatelessWidget {
  const LabeledRow({super.key, required this.label, required this.child});
  final String label;
  final Widget child;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(children: [
          SizedBox(width: 92, child: Text(label, style: _labelStyle)),
          Expanded(child: child),
        ]),
      );
}

class DropdownRow<T> extends StatelessWidget {
  const DropdownRow({super.key, required this.label, required this.value, required this.items, required this.onChanged});
  final String label;
  final T value;
  final Map<T, String> items;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final v = items.containsKey(value) ? value : items.keys.first;
    return LabeledRow(
      label: label,
      child: Container(
        height: 32,
        padding: const EdgeInsets.symmetric(horizontal: 8),
        decoration: BoxDecoration(border: Border.all(color: AppColors.border), borderRadius: BorderRadius.circular(6)),
        child: DropdownButtonHideUnderline(
          child: DropdownButton<T>(
            value: v,
            isExpanded: true,
            isDense: true,
            dropdownColor: AppColors.panel2,
            style: const TextStyle(fontSize: 12, color: AppColors.text),
            items: [for (final e in items.entries) DropdownMenuItem(value: e.key, child: Text(e.value, overflow: TextOverflow.ellipsis))],
            onChanged: (n) {
              if (n != null) onChanged(n);
            },
          ),
        ),
      ),
    );
  }
}

class ToggleRow extends StatelessWidget {
  const ToggleRow({super.key, required this.label, required this.value, required this.onChanged});
  final String label;
  final bool value;
  final ValueChanged<bool> onChanged;

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(top: 2),
        child: Row(children: [
          Expanded(child: Text(label, style: _labelStyle)),
          Transform.scale(scale: 0.8, child: Switch(value: value, onChanged: onChanged)),
        ]),
      );
}

class TextFieldRow extends StatefulWidget {
  const TextFieldRow({super.key, required this.label, required this.value, required this.onChanged, this.multiline = false, this.hint, this.onCommit});
  final String label;
  final String value;
  final ValueChanged<String> onChanged;
  final VoidCallback? onCommit;
  final bool multiline;
  final String? hint;

  @override
  State<TextFieldRow> createState() => _TextFieldRowState();
}

class _TextFieldRowState extends State<TextFieldRow> {
  late final TextEditingController _c = TextEditingController(text: widget.value);
  final _f = FocusNode();

  @override
  void initState() {
    super.initState();
    _f.addListener(() {
      if (!_f.hasFocus) widget.onCommit?.call();
    });
  }

  @override
  void didUpdateWidget(covariant TextFieldRow old) {
    super.didUpdateWidget(old);
    if (!_f.hasFocus && _c.text != widget.value) _c.text = widget.value;
  }

  @override
  void dispose() {
    _c.dispose();
    _f.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(top: 6),
      child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: [
        if (widget.label.isNotEmpty) Padding(padding: const EdgeInsets.only(bottom: 4), child: Text(widget.label, style: _labelStyle)),
        TextField(
          controller: _c,
          focusNode: _f,
          minLines: widget.multiline ? 2 : 1,
          maxLines: widget.multiline ? 6 : 1,
          style: const TextStyle(fontSize: 13, color: AppColors.text),
          decoration: InputDecoration(
            isDense: true,
            hintText: widget.hint,
            hintStyle: const TextStyle(color: AppColors.muted, fontSize: 12),
            contentPadding: const EdgeInsets.all(10),
            border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
            enabledBorder:
                OutlineInputBorder(borderRadius: BorderRadius.circular(8), borderSide: const BorderSide(color: AppColors.border)),
          ),
          onChanged: widget.onChanged,
        ),
      ]),
    );
  }
}

class ChipSelect extends StatelessWidget {
  const ChipSelect({super.key, required this.options, required this.selected, required this.onTap, this.icons});
  final Map<String, String> options;
  final Set<String> selected;
  final ValueChanged<String> onTap;
  final Map<String, IconData>? icons;

  @override
  Widget build(BuildContext context) {
    return Wrap(spacing: 6, runSpacing: 6, children: [
      for (final e in options.entries)
        _Chip(
          label: e.value,
          icon: icons?[e.key],
          selected: selected.contains(e.key),
          onTap: () => onTap(e.key),
        ),
    ]);
  }
}

class _Chip extends StatelessWidget {
  const _Chip({required this.label, required this.selected, required this.onTap, this.icon});
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(20),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
          color: selected ? AppColors.accent.withValues(alpha: 0.18) : Colors.transparent,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: selected ? AppColors.accent : AppColors.border),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          if (icon != null) ...[Icon(icon, size: 14, color: selected ? AppColors.accent : AppColors.muted), const SizedBox(width: 4)],
          Text(label, style: TextStyle(fontSize: 12, color: selected ? AppColors.text : AppColors.muted)),
        ]),
      ),
    );
  }
}

// ---------------------------------------------------------------------------
// Colours
// ---------------------------------------------------------------------------

class ColorRow extends StatelessWidget {
  const ColorRow({super.key, required this.label, required this.color, required this.onChanged});
  final String label;
  final Color color;
  final ValueChanged<Color> onChanged;

  @override
  Widget build(BuildContext context) => LabeledRow(
        label: label,
        child: Align(alignment: Alignment.centerLeft, child: ColorSwatchButton(color: color, onChanged: onChanged)),
      );
}

class ColorSwatchButton extends StatelessWidget {
  const ColorSwatchButton({super.key, required this.color, required this.onChanged, this.size = 28, this.onRemove});
  final Color color;
  final ValueChanged<Color> onChanged;
  final VoidCallback? onRemove;
  final double size;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: () async {
        final c = await showColorPicker(context, color);
        if (c != null) onChanged(c);
      },
      onLongPress: onRemove,
      onSecondaryTap: onRemove,
      child: Tooltip(
        message: onRemove == null ? 'Pick colour' : 'Pick colour (right-click / long-press to remove)',
        child: Container(
          width: size,
          height: size,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(7),
            border: Border.all(color: Colors.white24, width: 1.5),
          ),
        ),
      ),
    );
  }
}

class ColorListRow extends StatelessWidget {
  const ColorListRow({super.key, required this.label, required this.colors, required this.onChanged, this.minCount = 1, this.maxCount = 8});
  final String label;
  final List<Color> colors;
  final ValueChanged<List<Color>> onChanged;
  final int minCount;
  final int maxCount;

  @override
  Widget build(BuildContext context) {
    return LabeledRow(
      label: label,
      child: Wrap(spacing: 6, runSpacing: 6, crossAxisAlignment: WrapCrossAlignment.center, children: [
        for (var i = 0; i < colors.length; i++)
          ColorSwatchButton(
            color: colors[i],
            onChanged: (c) => onChanged(List.of(colors)..[i] = c),
            onRemove: colors.length > minCount ? () => onChanged(List.of(colors)..removeAt(i)) : null,
          ),
        if (colors.length < maxCount)
          InkWell(
            onTap: () async {
              final c = await showColorPicker(context, colors.isEmpty ? Colors.white : colors.last);
              if (c != null) onChanged([...colors, c]);
            },
            child: Container(
              width: 28,
              height: 28,
              decoration: BoxDecoration(borderRadius: BorderRadius.circular(7), border: Border.all(color: AppColors.border)),
              child: const Icon(Icons.add, size: 16, color: AppColors.muted),
            ),
          ),
      ]),
    );
  }
}

const _palette = [
  Color(0xFFFFFFFF), Color(0xFF000000), Color(0xFFFF4F8B), Color(0xFFFF2E63), Color(0xFFE0234E), Color(0xFFFF8FC0),
  Color(0xFFFFD36F), Color(0xFFFFC93C), Color(0xFFFF7A2E), Color(0xFF4FE3A1), Color(0xFF3FAE5A), Color(0xFF3FD0FF),
  Color(0xFF2A7BFF), Color(0xFF7B5CFF), Color(0xFFB98CFF), Color(0xFF14082E), Color(0xFFFFF3B0), Color(0xFFE3F2FF),
];

Future<Color?> showColorPicker(BuildContext context, Color initial) {
  return showDialog<Color>(context: context, builder: (_) => _ColorPickerDialog(initial: initial));
}

class _ColorPickerDialog extends StatefulWidget {
  const _ColorPickerDialog({required this.initial});
  final Color initial;

  @override
  State<_ColorPickerDialog> createState() => _ColorPickerDialogState();
}

class _ColorPickerDialogState extends State<_ColorPickerDialog> {
  late HSVColor hsv = HSVColor.fromColor(widget.initial);
  late final TextEditingController hex = TextEditingController(text: _hex(widget.initial));

  static String _hex(Color c) => c.toARGB32().toRadixString(16).padLeft(8, '0').toUpperCase();

  void _set(HSVColor h) {
    setState(() => hsv = h);
    hex.text = _hex(h.toColor());
  }

  @override
  void dispose() {
    hex.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = hsv.toColor();
    return AlertDialog(
      backgroundColor: AppColors.panel,
      contentPadding: const EdgeInsets.all(16),
      content: SizedBox(
        width: 280,
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          LayoutBuilder(builder: (context, c) {
            const h = 180.0;
            void pick(Offset p) =>
                _set(hsv.withSaturation((p.dx / c.maxWidth).clamp(0.0, 1.0)).withValue(1 - (p.dy / h).clamp(0.0, 1.0)));
            return GestureDetector(
              onPanDown: (d) => pick(d.localPosition),
              onPanUpdate: (d) => pick(d.localPosition),
              child: SizedBox(
                height: h,
                width: c.maxWidth,
                child: CustomPaint(painter: _SvPainter(hsv)),
              ),
            );
          }),
          const SizedBox(height: 12),
          _GradientSlider(
            value: hsv.hue / 360,
            colors: [for (var i = 0; i <= 6; i++) HSVColor.fromAHSV(1, i * 60.0 % 360, 1, 1).toColor()],
            onChanged: (v) => _set(hsv.withHue(v * 359.9)),
          ),
          const SizedBox(height: 8),
          _GradientSlider(
            value: hsv.alpha,
            colors: [color.withValues(alpha: 0), color.withValues(alpha: 1)],
            onChanged: (v) => _set(hsv.withAlpha(v)),
          ),
          const SizedBox(height: 12),
          Row(children: [
            Container(width: 36, height: 36, decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.white24))),
            const SizedBox(width: 10),
            Expanded(
              child: TextField(
                controller: hex,
                style: const TextStyle(fontSize: 13, fontFamily: 'monospace'),
                decoration: const InputDecoration(isDense: true, prefixText: '#', labelText: 'AARRGGBB'),
                inputFormatters: [FilteringTextInputFormatter.allow(RegExp('[0-9a-fA-F]')), LengthLimitingTextInputFormatter(8)],
                onSubmitted: (s) {
                  var v = s;
                  if (v.length == 6) v = 'FF$v';
                  final n = int.tryParse(v, radix: 16);
                  if (n != null) setState(() => hsv = HSVColor.fromColor(Color(n)));
                },
              ),
            ),
          ]),
          const SizedBox(height: 12),
          Wrap(spacing: 6, runSpacing: 6, children: [
            for (final c in _palette)
              GestureDetector(
                onTap: () => _set(HSVColor.fromColor(c)),
                child: Container(width: 24, height: 24, decoration: BoxDecoration(color: c, borderRadius: BorderRadius.circular(6), border: Border.all(color: Colors.white24))),
              ),
          ]),
        ]),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.pop(context), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(context, color), child: const Text('Apply')),
      ],
    );
  }
}

class _SvPainter extends CustomPainter {
  _SvPainter(this.hsv);
  final HSVColor hsv;

  @override
  void paint(Canvas canvas, Size size) {
    final r = Offset.zero & size;
    final rr = RRect.fromRectAndRadius(r, const Radius.circular(8));
    canvas.save();
    canvas.clipRRect(rr);
    canvas.drawRect(r, Paint()..color = HSVColor.fromAHSV(1, hsv.hue, 1, 1).toColor());
    canvas.drawRect(r, Paint()..shader = const LinearGradient(colors: [Colors.white, Color(0x00FFFFFF)]).createShader(r));
    canvas.drawRect(
        r,
        Paint()
          ..shader = const LinearGradient(begin: Alignment.topCenter, end: Alignment.bottomCenter, colors: [Color(0x00000000), Colors.black])
              .createShader(r));
    canvas.restore();
    final p = Offset(hsv.saturation * size.width, (1 - hsv.value) * size.height);
    canvas.drawCircle(p, 8, Paint()..style = PaintingStyle.stroke..strokeWidth = 2.5..color = Colors.white);
    canvas.drawCircle(p, 9.5, Paint()..style = PaintingStyle.stroke..strokeWidth = 1..color = Colors.black45);
  }

  @override
  bool shouldRepaint(covariant _SvPainter old) => old.hsv != hsv;
}

class _GradientSlider extends StatelessWidget {
  const _GradientSlider({required this.value, required this.colors, required this.onChanged});
  final double value;
  final List<Color> colors;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(builder: (context, c) {
      void pick(Offset p) => onChanged((p.dx / c.maxWidth).clamp(0.0, 1.0));
      return GestureDetector(
        onPanDown: (d) => pick(d.localPosition),
        onPanUpdate: (d) => pick(d.localPosition),
        child: SizedBox(
          height: 20,
          child: Stack(clipBehavior: Clip.none, children: [
            Positioned.fill(
              top: 4,
              bottom: 4,
              child: DecoratedBox(
                decoration: BoxDecoration(
                  borderRadius: BorderRadius.circular(6),
                  gradient: LinearGradient(colors: colors),
                  border: Border.all(color: Colors.white24),
                ),
              ),
            ),
            Positioned(
              left: value * c.maxWidth - 7,
              top: 0,
              child: Container(
                width: 14,
                height: 20,
                decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(4), boxShadow: const [BoxShadow(color: Colors.black54, blurRadius: 3)]),
              ),
            ),
          ]),
        ),
      );
    });
  }
}

/// Small icon button used throughout the editor chrome.
class IconBtn extends StatelessWidget {
  const IconBtn({super.key, required this.icon, required this.onTap, this.tooltip = '', this.active = false, this.size = 18, this.color});
  final IconData icon;
  final VoidCallback? onTap;
  final String tooltip;
  final bool active;
  final double size;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final b = InkWell(
      borderRadius: BorderRadius.circular(8),
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 150),
        padding: const EdgeInsets.all(6),
        decoration: BoxDecoration(
          color: active ? AppColors.accent.withValues(alpha: 0.2) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Icon(icon,
            size: size,
            color: onTap == null ? AppColors.muted.withValues(alpha: 0.4) : (color ?? (active ? AppColors.accent : AppColors.text))),
      ),
    );
    return tooltip.isEmpty ? b : Tooltip(message: tooltip, child: b);
  }
}

/// Curated Google Fonts; any other Google Font name can be typed in.
const fontChoices = [
  'Poppins', 'Montserrat', 'Raleway', 'Nunito', 'Quicksand', 'Comfortaa', 'Fredoka',
  'Playfair Display', 'Cormorant Garamond', 'Cinzel', 'Abril Fatface',
  'Great Vibes', 'Dancing Script', 'Pacifico', 'Lobster', 'Satisfy', 'Sacramento', 'Parisienne',
  'Alex Brush', 'Allura', 'Kaushan Script', 'Caveat', 'Amatic SC', 'Permanent Marker', 'Shadows Into Light',
  'Bebas Neue', 'Righteous', 'Orbitron', 'Press Start 2P', 'Roboto Mono',
];
