import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/theme/app_icons.dart';

/// 枚举设置行：文本 label 在左、行末为「胶囊 + 滑块」分段选择器，两端对齐。
///
/// 分段栏用 [TeakSegmentedBar]（HyperOS 4 弹簧指示器）：所有选项同在一个
/// 胶囊里，指示器滑块停在哪一项就代表选中哪一项，点选即生效。
///
/// 仅用于选项少且标签短的枚举（如主题模式三选一）；选项多或标签长时，
/// 由调用方回落到「右侧当前值 + 锚定玻璃下拉」形态（见 `OptionModel`）。
class OptionRow<T> extends StatefulWidget {
  const OptionRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    required this.values,
    required this.value,
    required this.onChanged,
    this.enabled = true,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final List<(T, String)> values;
  final T value;
  final ValueChanged<T> onChanged;
  final bool enabled;

  @override
  State<OptionRow<T>> createState() => _OptionRowState<T>();
}

class _OptionRowState<T> extends State<OptionRow<T>> {
  /// 行内分段栏高度（比全宽分段栏更矮，贴合 56dp 行高）。
  static const double _barHeight = 30;

  /// 行内分段栏字号。
  static const double _barFontSize = 13;

  /// 分段项间距（与 [TeakSegmentedBar] 默认一致）。
  static const double _itemGap = 8;

  late T _value = widget.value;

  @override
  void didUpdateWidget(OptionRow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  void _select(T value) {
    if (!widget.enabled || value == _value) return;
    setState(() => _value = value);
    widget.onChanged(value);
  }

  /// 按最宽标签实测分段栏总宽：等分项宽 = 最宽标签 + 左右内距，
  /// 避免窄行里标签被省略号截断（行组件给 end 的宽度上限有限）。
  double _segmentedWidth(BuildContext context) {
    final textScaler = MediaQuery.textScalerOf(context);
    final fontSize = textScaler.scale(_barFontSize);
    var maxLabel = 0.0;
    for (final value in widget.values) {
      // 选中态是 w600，按最宽口径测量。
      final painter = TextPainter(
        text: TextSpan(
          text: value.$2,
          style: TextStyle(fontSize: fontSize, fontWeight: FontWeight.w600),
        ),
        maxLines: 1,
        textDirection: Directionality.of(context),
      )..layout();
      if (painter.width > maxLabel) maxLabel = painter.width;
    }
    final count = widget.values.length;
    return count * (maxLabel.ceilToDouble() + 16) + (count - 1) * _itemGap;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final index = widget.values.indexWhere((e) => e.$1 == _value);
    final selectedIndex = index < 0 ? 0 : index;

    Widget bar = SizedBox(
      width: _segmentedWidth(context),
      child: TeakSegmentedBar(
        tabs: [for (final value in widget.values) value.$2],
        selectedIndex: selectedIndex,
        height: _barHeight,
        fontSize: _barFontSize,
        onSelected: (i) => _select(widget.values[i].$1),
      ),
    );
    if (!widget.enabled) {
      bar = Opacity(
        opacity: 0.38,
        child: IgnorePointer(child: bar),
      );
    }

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
      endActions: [bar],
      // 行末放分段栏：放宽结束项占比，防止高文本缩放下标签被省略号截断。
      endMaxFraction: 0.75,
      insideMargin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }
}
