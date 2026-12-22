import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_typography.dart';

/// 下拉选择行外壳：标题在左、当前值 + 上下箭头在右（HyperOS 4 切换值控件）。
///
/// 对齐 Miuix `GlassDropdownPreference`：
/// - 行末展示当前值文本（`onSurfaceVariant`）+ 10×16 上下箭头；
/// - 点击整行以「当前值 + 箭头」区域为锚点弹出锚定玻璃下拉菜单
///   （[TeakDropdownMenu]），弹层展开期间该区域淡出、行保持按压态，
///   退场结束后恢复；
/// - 标题、副标题、起始图标与行内边距沿用 [TeakBasicComponent] 口径。
class DropdownSelectRow extends StatefulWidget {
  const DropdownSelectRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.titleTrailing,
    required this.valueText,
    required this.entries,
    this.enabled = true,
    this.menuTitle,
    this.searchHint,
    this.emptySearchText = '没有匹配的选项',
    this.lazyList = false,
    this.minWidth = 200,
    this.maxWidth = 288,
    this.maxHeight = 416,
    this.insideMargin = const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
  });

  final String title;
  final String? subtitle;
  final Widget? leading;

  /// 标题行尾随部件（如「尚未实现」角标），与标题同基线排布。
  final Widget? titleTrailing;

  /// 行末显示的当前值文本。
  final String valueText;

  /// 下拉列表条目（分组 + 选项，选中态由条目 `selected` 表达）。
  final List<TeakDropdownEntry> entries;

  final bool enabled;

  /// 弹层标题；null 时不渲染标题行（对齐 HyperOS 4 设置页下拉）。
  final String? menuTitle;

  /// 搜索占位；null 时不渲染搜索框。
  final String? searchHint;

  /// 搜索无匹配项时的空态文案。
  final String emptySearchText;

  /// 强制使用懒加载列表（超长列表如系统字体）。
  final bool lazyList;

  final double minWidth;
  final double maxWidth;
  final double maxHeight;
  final EdgeInsetsGeometry insideMargin;

  @override
  State<DropdownSelectRow> createState() => _DropdownSelectRowState();
}

class _DropdownSelectRowState extends State<DropdownSelectRow> {
  final GlobalKey _valueAnchorKey =
      GlobalKey(debugLabel: 'DropdownSelectRowValue');

  /// 弹层已展开或退场动画尚未结束：隐藏行末当前值并保持整行按压态。
  bool _menuMounted = false;

  void _onOpenChanged(bool open) {
    if (!open || !mounted) return;
    if (!_menuMounted) {
      setState(() => _menuMounted = true);
    }
    AppLogger.w(
      'Coverage',
      'DropdownRow open ${widget.title} (current=${widget.valueText})',
    );
  }

  void _onDismissFinished() {
    if (!mounted) return;
    if (_menuMounted) {
      setState(() => _menuMounted = false);
    }
    AppLogger.w('Coverage', 'DropdownRow close ${widget.title}');
  }

  Widget _buildValueAndArrow(TeakTokens tokens) {
    final color = widget.enabled
        ? tokens.colors.onSurfaceVariant
        : tokens.colors.onSurfaceVariant.withValues(alpha: 0.38);
    return KeyedSubtree(
      key: _valueAnchorKey,
      child: AnimatedOpacity(
        opacity: _menuMounted ? 0 : 1,
        duration: const Duration(milliseconds: 120),
        curve: Curves.easeOut,
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Flexible(
              child: Padding(
                padding: const EdgeInsets.only(right: 8),
                child: Text(
                  widget.valueText,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  textAlign: TextAlign.end,
                  style: TextStyle(
                    fontSize: AppFontSizes.bodyLarge,
                    color: color,
                  ),
                ),
              ),
            ),
            _DropdownArrow(color: color),
          ],
        ),
      ),
    );
  }

  /// 标题 + 尾随角标 + 副标题（口径与 [NormalItem] 一致）。
  List<Widget> _buildContent(
    BuildContext context,
    String? summary,
    TeakBasicComponentColors titleColors,
  ) {
    return [
      Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Flexible(
            child: Text(
              widget.title,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: TeakBasicComponentDefaults.titleFontSize,
                fontWeight: FontWeight.w500,
                color: titleColors.resolve(widget.enabled),
              ),
            ),
          ),
          const SizedBox(width: 6),
          widget.titleTrailing!,
        ],
      ),
      if (summary != null)
        Text(
          summary,
          style: TextStyle(
            fontSize: TeakBasicComponentDefaults.summaryFontSize,
            color: TeakBasicComponentDefaults.summaryColor(context)
                .resolve(widget.enabled),
          ),
        ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final hasBadge = widget.titleTrailing != null;
    return TeakDropdownMenu(
      entries: widget.entries,
      title: widget.menuTitle,
      searchHint: widget.searchHint,
      emptySearchText: widget.emptySearchText,
      lazyList: widget.lazyList,
      minWidth: widget.minWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
      valueAnchorKey: _valueAnchorKey,
      onOpenChanged: _onOpenChanged,
      onDismissFinished: _onDismissFinished,
      triggerBuilder: (context, toggle) {
        final titleColors = TeakBasicComponentDefaults.titleColor(context);
        return TeakBasicComponent(
          title: hasBadge ? null : widget.title,
          summary: hasBadge ? null : widget.subtitle,
          content: hasBadge
              ? _buildContent(context, widget.subtitle, titleColors)
              : null,
          titleColor: hasBadge ? null : titleColors,
          startAction: widget.leading == null
              ? null
              : IconTheme(
                  data: IconThemeData(
                    color: widget.enabled
                        ? tokens.colors.primary
                        : tokens.colors.onSurfaceVariant.withValues(
                            alpha: 0.38,
                          ),
                    size: appRowIconSize(
                      context,
                      TeakBasicComponentDefaults.titleFontSize,
                    ),
                  ),
                  child: widget.leading!,
                ),
          endActions: [_buildValueAndArrow(tokens)],
          insideMargin: widget.insideMargin,
          enabled: widget.enabled,
          onClick: widget.enabled ? toggle : null,
          role: TeakBasicComponentRole.dropdownList,
          holdDownState: _menuMounted,
        );
      },
    );
  }
}

/// 枚举设置行：标题在左、当前值 + 下拉箭头在右（HyperOS 4 切换值控件），
/// 点击整行弹出锚定玻璃下拉列表，点选即生效。
///
/// 行内保留本地选中值，选择后立即刷新右侧显示；持久化与副作用由
/// [onChanged] 负责。
class SelectRow<T> extends StatefulWidget {
  const SelectRow({
    super.key,
    required this.title,
    this.subtitle,
    this.leading,
    this.titleTrailing,
    required this.values,
    required this.value,
    required this.onChanged,
    this.valueText,
    this.enabled = true,
    this.menuTitle,
    this.searchHint,
    this.minWidth = 200,
    this.maxWidth = 288,
    this.maxHeight = 416,
  });

  final String title;
  final String? subtitle;
  final Widget? leading;
  final Widget? titleTrailing;
  final List<(T, String)> values;
  final T value;
  final ValueChanged<T> onChanged;

  /// 行末当前值的自定义显示文本；null 时按 [values] 匹配当前值标签。
  final String Function(T value)? valueText;

  final bool enabled;
  final String? menuTitle;
  final String? searchHint;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;

  @override
  State<SelectRow<T>> createState() => _SelectRowState<T>();
}

class _SelectRowState<T> extends State<SelectRow<T>> {
  late T _value = widget.value;

  @override
  void didUpdateWidget(SelectRow<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _value = widget.value;
    }
  }

  String _labelFor(T value) {
    for (final (v, text) in widget.values) {
      if (v == value) return text;
    }
    return '$value';
  }

  void _select(T value) {
    if (value == _value) return;
    setState(() => _value = value);
    AppLogger.w('Coverage', 'DropdownRow select ${widget.title} → $value');
    widget.onChanged(value);
  }

  @override
  Widget build(BuildContext context) {
    final entries = [
      TeakDropdownEntry(
        items: [
          for (final (value, text) in widget.values)
            TeakDropdownItem(
              text: text,
              selected: value == _value,
              onClick: () => _select(value),
            ),
        ],
      ),
    ];
    return DropdownSelectRow(
      title: widget.title,
      subtitle: widget.subtitle,
      leading: widget.leading,
      titleTrailing: widget.titleTrailing,
      valueText: widget.valueText?.call(_value) ?? _labelFor(_value),
      entries: entries,
      enabled: widget.enabled,
      menuTitle: widget.menuTitle,
      searchHint: widget.searchHint,
      minWidth: widget.minWidth,
      maxWidth: widget.maxWidth,
      maxHeight: widget.maxHeight,
    );
  }
}

/// HyperOS 4 切换值控件尾部上下箭头（10×16，对齐 Miuix `DropdownArrowEndAction`）。
class _DropdownArrow extends StatelessWidget {
  const _DropdownArrow({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 10,
      height: 16,
      child: CustomPaint(painter: _DropdownArrowPainter(color)),
    );
  }
}

class _DropdownArrowPainter extends CustomPainter {
  const _DropdownArrowPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final w = size.width;
    final h = size.height;
    final up = Path()
      ..moveTo(w * 0.15, h * 0.325)
      ..lineTo(w * 0.5, h * 0.085)
      ..lineTo(w * 0.85, h * 0.325);
    final down = Path()
      ..moveTo(w * 0.15, h * 0.675)
      ..lineTo(w * 0.5, h * 0.915)
      ..lineTo(w * 0.85, h * 0.675);
    canvas.drawPath(up, paint);
    canvas.drawPath(down, paint);
  }

  @override
  bool shouldRepaint(_DropdownArrowPainter oldDelegate) =>
      oldDelegate.color != color;
}
