import 'package:flutter/widgets.dart';

/// Teak 下拉 / 弹层菜单中的一项。
///
/// 纯数据模型（不依赖 flutter_miuix），由 app 侧弹层壳自行渲染。
@immutable
class TeakDropdownItem {
  const TeakDropdownItem({
    required this.text,
    this.enabled = true,
    this.selected = false,
    this.onClick,
    this.icon,
    this.summary,
    this.textStyle,
    this.children,
  });

  /// 项显示的文本。
  final String text;

  /// 是否可点击。
  final bool enabled;

  /// 是否处于选中态。
  final bool selected;

  /// 点击回调。
  final VoidCallback? onClick;

  /// 前置图标。
  final Widget? icon;

  /// 标题下方的摘要文本。
  final String? summary;

  /// 项文本的附加样式（如字体预览的 fontFamily / fontWeight / fontStyle）。
  ///
  /// 仅覆盖给定字段；字号与颜色仍由弹层行按状态（选中 / 禁用 / 悬停）决定。
  final TextStyle? textStyle;

  /// 可选子菜单项（供后续级联菜单使用）。
  final List<TeakDropdownItem>? children;
}

/// Teak 下拉分组。
@immutable
class TeakDropdownEntry {
  const TeakDropdownEntry({
    required this.items,
    this.enabled = true,
  });

  /// 本组内展示的项。
  final List<TeakDropdownItem> items;

  /// 本组是否启用。
  final bool enabled;
}
