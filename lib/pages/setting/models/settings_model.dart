import 'package:flutter/widgets.dart';

import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/pages/setting/widgets/option_row.dart';
import 'package:winwin/pages/setting/widgets/select_row.dart';
import 'package:winwin/pages/setting/widgets/set_switch_item.dart';
import 'package:winwin/pages/setting/widgets/slider_row.dart';

/// 设置项数据模型基类（sealed）。
///
/// 移植自 PiliPlus 的 `SettingsModel`，去除 GetX 依赖。
/// 每个子类通过 [widget] getter 构造对应 UI。
@immutable
sealed class SettingsModel {
  final String? subtitle;
  final Widget? leading;
  final EdgeInsetsGeometry? contentPadding;
  final TextStyle? titleStyle;

  String? get title;
  Widget get widget;
  String get effectiveTitle;
  String? get effectiveSubtitle;

  const SettingsModel({
    this.subtitle,
    this.leading,
    this.contentPadding,
    this.titleStyle,
  });
}

/// 普通可点击项（标题 + 副标题 + leading + trailing + onTap）。
class NormalModel extends SettingsModel {
  @override
  final String? title;
  final ValueGetter<String>? getTitle;
  final ValueGetter<String>? getSubtitle;
  final Widget Function(TeakTokens tokens)? getTrailing;
  final void Function(BuildContext context, VoidCallback setState)? onTap;

  /// 是否可用；false 时整行置灰且不可点击（功能尚未实现）。
  final bool enabled;

  /// 标题行尾随部件（如「尚未实现」角标），与标题同基线排布。
  final Widget? titleTrailing;

  const NormalModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    this.title,
    this.getTitle,
    this.getSubtitle,
    this.getTrailing,
    this.onTap,
    this.enabled = true,
    this.titleTrailing,
  }) : assert(title != null || getTitle != null);

  const NormalModel.split({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    this.title,
    this.getTitle,
    this.getSubtitle,
    this.getTrailing,
    this.enabled = true,
    this.titleTrailing,
  }) : onTap = null,
       assert(title != null || getTitle != null);

  @override
  String get effectiveTitle => title ?? getTitle!();
  @override
  String? get effectiveSubtitle => subtitle ?? getSubtitle?.call();

  @override
  Widget get widget => NormalItem(
        title: title,
        getTitle: getTitle,
        subtitle: subtitle,
        getSubtitle: getSubtitle,
        leading: leading,
        getTrailing: getTrailing,
        onTap: onTap,
        contentPadding: contentPadding,
        titleStyle: titleStyle,
        enabled: enabled,
        titleTrailing: titleTrailing,
      );
}

/// 开关项（绑定 setKey + 默认值 + onChanged + needReboot）。
class SwitchModel extends SettingsModel {
  @override
  final String? title;
  final String setKey;
  final bool defaultVal;
  final ValueChanged<bool>? onChanged;
  final bool needReboot;
  final void Function(BuildContext context)? onTap;

  const SwitchModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    required String this.title,
    required this.setKey,
    this.defaultVal = false,
    this.onChanged,
    this.needReboot = false,
    this.onTap,
  });

  const SwitchModel.split({
    required this.setKey,
    this.defaultVal = false,
    this.needReboot = false,
    this.onChanged,
    this.onTap,
  }) : title = null;

  @override
  String get effectiveTitle => title!;
  @override
  String? get effectiveSubtitle => subtitle;

  @override
  Widget get widget => SetSwitchItem(
        title: title!,
        subtitle: subtitle,
        setKey: setKey,
        defaultVal: defaultVal,
        onChanged: onChanged,
        needReboot: needReboot,
        leading: leading,
        onTap: onTap,
        contentPadding: contentPadding,
        titleStyle: titleStyle,
      );
}

/// 复合项：左侧点击进入子设置 + 右侧独立开关。
class SplitModel extends SettingsModel {
  const SplitModel({
    super.contentPadding,
    super.titleStyle,
    required this.normalModel,
    required this.switchModel,
  });

  final NormalModel normalModel;
  final SwitchModel switchModel;

  @override
  String? get effectiveSubtitle => normalModel.effectiveSubtitle;
  @override
  String get effectiveTitle => normalModel.effectiveTitle;
  @override
  String? get title => normalModel.title;

  @override
  Widget get widget => SetSwitchItem(
        title: effectiveTitle,
        subtitle: effectiveSubtitle,
        setKey: switchModel.setKey,
        defaultVal: switchModel.defaultVal,
        onChanged: switchModel.onChanged,
        needReboot: switchModel.needReboot,
        leading: normalModel.leading,
        onTap: switchModel.onTap,
        contentPadding: contentPadding,
        titleStyle: titleStyle,
        isSplit: true,
      );
}

/// 枚举项：label 在左、控件在右（两端对齐）。
///
/// 选项 ≤3 个且每个标签 ≤5 字时，行末直接横排单选组（[OptionRow]），点选即生效；
/// 否则回落行末「当前值 + 上下箭头」的锚定玻璃下拉行（[SelectRow]），
/// 避免长选项挤爆行。
class OptionModel<T> extends SettingsModel {
  @override
  final String? title;
  final List<(T, String)> values;
  final T value;
  final ValueChanged<T> onChanged;

  const OptionModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    required String this.title,
    required this.values,
    required this.value,
    required this.onChanged,
  });

  bool get _fitsInline =>
      values.length <= 3 && values.every((e) => e.$2.length <= 5);

  @override
  String get effectiveTitle => title!;
  @override
  String? get effectiveSubtitle => subtitle;

  @override
  Widget get widget => _fitsInline
      ? OptionRow<T>(
          title: title!,
          subtitle: subtitle,
          leading: leading,
          values: values,
          value: value,
          onChanged: onChanged,
        )
      : SelectRow<T>(
          title: title!,
          subtitle: subtitle,
          leading: leading,
          values: values,
          value: value,
          onChanged: onChanged,
        );
}

/// 下拉选择项：标题在左、当前值与下拉箭头在右（HyperOS 4 切换值控件），
/// 点击整行弹出锚定玻璃下拉列表，点选即生效。
class SelectModel<T> extends SettingsModel {
  @override
  final String? title;
  final List<(T, String)> values;
  final T value;
  final ValueChanged<T> onChanged;

  /// 行末当前值的自定义显示文本；null 时按 [values] 匹配当前值标签。
  final String Function(T value)? valueText;

  /// 是否可用；false 时整行置灰且不可点击（功能尚未实现）。
  final bool enabled;

  /// 标题行尾随部件（如「尚未实现」角标）。
  final Widget? titleTrailing;

  const SelectModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    required String this.title,
    required this.values,
    required this.value,
    required this.onChanged,
    this.valueText,
    this.enabled = true,
    this.titleTrailing,
  });

  @override
  String get effectiveTitle => title!;
  @override
  String? get effectiveSubtitle => subtitle;

  @override
  Widget get widget => SelectRow<T>(
        title: title!,
        subtitle: subtitle,
        leading: leading,
        titleTrailing: titleTrailing,
        values: values,
        value: value,
        valueText: valueText,
        enabled: enabled,
        onChanged: onChanged,
      );
}

/// 自定义行项：由调用方直接提供行部件（如带搜索与导入操作的应用字体选择行）。
class CustomModel extends SettingsModel {
  @override
  final String? title;
  final Widget Function() builder;

  const CustomModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    this.title,
    required this.builder,
  });

  @override
  String get effectiveTitle => title ?? '';
  @override
  String? get effectiveSubtitle => subtitle;

  @override
  Widget get widget => builder();
}

/// 数值项：label 在左、滑块与当前值在右（两端对齐）。
///
/// 拖动中只更新行内数值，松手才回调 [onChanged] 落库。
class SliderModel extends SettingsModel {
  @override
  final String? title;
  final double value;
  final double min;
  final double max;
  final int divisions;

  /// 语义关键点（值域坐标，如默认值 1.0）：仅绘制这些锚点，步进点不绘制。
  final List<double>? keyPoints;
  final String suffix;
  final int? decimals;
  final ValueChanged<double> onChanged;

  const SliderModel({
    super.subtitle,
    super.leading,
    super.contentPadding,
    super.titleStyle,
    required String this.title,
    required this.value,
    required this.min,
    required this.max,
    this.divisions = 0,
    this.keyPoints,
    this.suffix = '',
    this.decimals,
    required this.onChanged,
  });

  @override
  String get effectiveTitle => title!;
  @override
  String? get effectiveSubtitle => subtitle;

  @override
  Widget get widget => SliderRow(
        title: title!,
        subtitle: subtitle,
        leading: leading,
        value: value,
        min: min,
        max: max,
        divisions: divisions,
        keyPoints: keyPoints,
        suffix: suffix,
        decimals: decimals,
        onChanged: onChanged,
      );
}
