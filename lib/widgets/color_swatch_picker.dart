import 'package:flutter/material.dart';

import '../core/theme.dart';

class ColorSwatchPicker extends StatefulWidget {
  const ColorSwatchPicker({
    super.key,
    required this.value,
    required this.onChanged,
  });

  final int value;
  final ValueChanged<int> onChanged;

  @override
  State<ColorSwatchPicker> createState() => _ColorSwatchPickerState();
}

class _ColorSwatchPickerState extends State<ColorSwatchPicker> {
  bool get _isCustom => !pastelBookColors.contains(widget.value);

  Future<void> _chooseCustomColor() async {
    final initial = HSVColor.fromColor(Color(widget.value));
    var hue = initial.hue;
    var saturation = initial.saturation;
    var value = initial.value;
    final selected = await showDialog<Color>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) {
          final color = HSVColor.fromAHSV(1, hue, saturation, value).toColor();
          return AlertDialog(
            backgroundColor: AppPalette.card,
            title: const Text('Warna bebas'),
            content: SizedBox(
              width: 340,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    height: 48,
                    decoration: BoxDecoration(
                      color: color,
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  const SizedBox(height: 18),
                  _ColorSlider(
                    label: 'Warna',
                    value: hue,
                    max: 360,
                    activeColor: HSVColor.fromAHSV(1, hue, 1, 1).toColor(),
                    onChanged: (next) => setDialogState(() => hue = next),
                  ),
                  _ColorSlider(
                    label: 'Kejenuhan',
                    value: saturation * 100,
                    max: 100,
                    activeColor: color,
                    onChanged: (next) =>
                        setDialogState(() => saturation = next / 100),
                  ),
                  _ColorSlider(
                    label: 'Terang',
                    value: value * 100,
                    max: 100,
                    activeColor: color,
                    onChanged: (next) =>
                        setDialogState(() => value = next / 100),
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Batal'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(dialogContext, color),
                child: const Text('Pakai warna'),
              ),
            ],
          );
        },
      ),
    );
    if (selected != null) widget.onChanged(selected.toARGB32());
  }

  @override
  Widget build(BuildContext context) {
    return Wrap(
      spacing: 8,
      runSpacing: 8,
      children: [
        for (final value in pastelBookColors)
          _ColorChoice(
            color: Color(value),
            selected: widget.value == value,
            onTap: () => widget.onChanged(value),
          ),
        Tooltip(
          message: 'Warna bebas',
          child: _ColorChoice(
            color: _isCustom ? Color(widget.value) : null,
            selected: _isCustom,
            onTap: _chooseCustomColor,
            custom: true,
          ),
        ),
      ],
    );
  }
}

class _ColorChoice extends StatelessWidget {
  const _ColorChoice({
    required this.color,
    required this.selected,
    required this.onTap,
    this.custom = false,
  });

  final Color? color;
  final bool selected;
  final VoidCallback onTap;
  final bool custom;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.transparent,
      shape: const CircleBorder(),
      child: InkWell(
        onTap: onTap,
        customBorder: const CircleBorder(),
        child: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            color: color,
            gradient: custom && color == null
                ? const SweepGradient(
                    colors: [
                      Colors.red,
                      Colors.yellow,
                      Colors.green,
                      Colors.cyan,
                      Colors.blue,
                      Colors.purple,
                      Colors.red,
                    ],
                  )
                : null,
            shape: BoxShape.circle,
            border: Border.all(
              color: selected ? Colors.white : Colors.white24,
              width: selected ? 2.5 : 1,
            ),
          ),
          child: selected
              ? Icon(
                  Icons.check_rounded,
                  size: 20,
                  color: (color?.computeLuminance() ?? 0) > 0.42
                      ? AppPalette.lightText
                      : Colors.white,
                )
              : custom
              ? const Icon(
                  Icons.colorize_rounded,
                  size: 18,
                  color: Colors.white,
                )
              : null,
        ),
      ),
    );
  }
}

class _ColorSlider extends StatelessWidget {
  const _ColorSlider({
    required this.label,
    required this.value,
    required this.max,
    required this.activeColor,
    required this.onChanged,
  });

  final String label;
  final double value;
  final double max;
  final Color activeColor;
  final ValueChanged<double> onChanged;

  @override
  Widget build(BuildContext context) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          label,
          style: const TextStyle(fontSize: 12, color: AppPalette.textDim),
        ),
        Slider(
          value: value.clamp(0, max),
          min: 0,
          max: max,
          activeColor: activeColor,
          onChanged: onChanged,
        ),
      ],
    );
  }
}
