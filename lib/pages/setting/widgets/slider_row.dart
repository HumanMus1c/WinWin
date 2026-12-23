import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_typography.dart';

/// 数值设置行：文本 label 在左、[TeakSlider] 在右、行末显示当前值，两端对齐。
///
/// 拖动过程中只更新行内数值，松手（`onValueChangeFinished`）才回调
/// [onChanged] 落库，避免每帧写存储 / 每帧触发全局重建。
class SliderRow extends StatefulWidget {
  const SliderRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.value,
    required this.min,
    required this.max,
    this.divisions = 0,
    this.keyPoints,
    this.suffix = '',
    this.decimals,
    required this.onChanged,
    this.sliderWidth = 250,
    this.enabled = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final double value;
  final double min;
  final double max;

  /// 量化档数（与 `Slider.divisions` 同义）；0 或 1 表示连续。
  final int divisions;

  /// 语义关键点（值域坐标，如默认值 1.0），透传给 [TeakSlider]；为空不绘制点。
  final List<double>? keyPoints;
  final String suffix;

  /// 固定小数位；null 时按原样整数不带小数位。
  final int? decimals;
  final ValueChanged<double> onChanged;

  /// 滑块占用宽度（行内右段，固定值以免 2:5:3 测量拿到 0 宽）。
  final double sliderWidth;  final bool enabled;

  @override
  State<SliderRow> createState() => _SliderRowState();
}

class _SliderRowState extends State<SliderRow> {
  late double _value = widget.value;

  @override
  void didUpdateWidget(SliderRow oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  String get _valueLabel {
    final decimals =
        widget.decimals ?? (_value == _value.roundToDouble() ? 0 : 1);
    return '${_value.toStringAsFixed(decimals)}${widget.suffix}';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    return TeakBasicComponent(
      title: widget.title,
      summary: widget.subtitle,
      startAction: widget.leading == null
          ? null
          : IconTheme(
              data: IconThemeData(
                color: widget.enabled
                    ? tokens.colors.primary
                    : tokens.colors.onSurfaceVariant.withValues(alpha: 0.38),
                size: appRowIconSize(
                  context,
                  TeakBasicComponentDefaults.titleFontSize,
                ),
              ),
              child: widget.leading!,
            ),
      endActions: [
        Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: widget.sliderWidth,
              child: TeakSlider(
                value: _value,
                min: widget.min,
                max: widget.max,
                steps: widget.divisions > 1 ? widget.divisions - 1 : 0,
                keyPoints: widget.keyPoints,
                enabled: widget.enabled,
                onValueChanged: (v) => setState(() => _value = v),
                onValueChangeFinished: () => widget.onChanged(_value),
              ),
            ),
            const SizedBox(width: 12),
            SizedBox(
              width: 68,
              child: Text(
                _valueLabel,
                textAlign: TextAlign.end,
                style: TextStyle(
                  fontSize: AppFontSizes.bodyMedium,
                  color: widget.enabled
                      ? tokens.colors.onSurfaceVariant
                      : tokens.colors.onSurfaceVariant.withValues(alpha: 0.38),
                ),
              ),
            ),
          ],
        ),
      ],
      insideMargin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }
}
