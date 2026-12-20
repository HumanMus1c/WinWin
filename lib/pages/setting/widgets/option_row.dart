import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_typography.dart';

/// 枚举设置行：文本 label 在左、行末横排一组单选钮，两端对齐。
///
/// 仅用于选项少且标签短的枚举（如主题模式三选一）；选项多或标签长时，
/// 由调用方回落到「当前值 + 选项弹窗」形态（见 `OptionModel`）。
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
            for (var i = 0; i < widget.values.length; i++) ...[
              if (i > 0) const SizedBox(width: 14),
              _RadioOption(
                label: widget.values[i].$2,
                selected: widget.values[i].$1 == _value,
                enabled: widget.enabled,
                onTap: () => _select(widget.values[i].$1),
              ),
            ],
          ],
        ),
      ],
      insideMargin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
    );
  }
}

class _RadioOption extends StatelessWidget {
  const _RadioOption({
    required this.label,
    required this.selected,
    required this.enabled,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final bool enabled;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final colors = TeakTheme.of(context).colors;
    final Color labelColor = !enabled
        ? colors.onSurfaceVariant.withValues(alpha: 0.38)
        : (selected ? colors.primary : colors.onSurfaceVariant);
    return Semantics(
      inMutuallyExclusiveGroup: true,
      checked: selected,
      enabled: enabled,
      label: label,
      child: MouseRegion(
        cursor: enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: enabled && !selected ? onTap : null,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2, vertical: 4),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                TeakRadioButton(selected: selected, enabled: enabled),
                const SizedBox(width: 6),
                Text(
                  label,
                  style: TextStyle(
                    fontSize: AppFontSizes.bodyMedium,
                    color: labelColor,
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
