import 'package:flutter/widgets.dart';
import 'package:flutter/services.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/theme/app_chrome.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/theme/app_icons.dart';

export 'app_desktop_interaction.dart';
export 'app_press_feedback.dart';
export 'official_verify_badge.dart';
export 'user_vip_badge.dart';

/// ─────────────────────────────────────────────────────────────────
/// 自适应基础控件集合（对齐 BiliPai 主题架构）
///
/// 参照 BiliPai 的「同一 API、双套渲染」模式：每个控件入口读取
/// [InheritedUiStyle.of] 获取 [UiStyle]，再用 [resolvePrimitiveRenderer]
/// 分发到 `MATERIAL3 / MIUIX` 两条渲染路径。形状 / 阴影 / 字间距
/// 由 [AppShapes] / [AppChrome] / [AppTypography] Token 提供。
///
/// 切换 [UiStyleNotifier] 时整棵树重建，控件即时呈现对应风格。
/// ─────────────────────────────────────────────────────────────────

/// 从 context 读取两套 Token 的便捷封装。
class _Tokens {
  const _Tokens()
      : shapes = AppShapes.miuix,
        chrome = AppChrome.miuix,
        typo = AppTypography.miuix;

  final AppShapes shapes;
  final AppChrome chrome;
  final AppTypography typo;
}

// ════════════════════════════════════════════════════════════════
// AppCard
// ════════════════════════════════════════════════════════════════

/// 自适应卡片容器。
///
/// - MD3：surfaceContainerHighest + M3 tonal elevation。
/// - Miuix：[MiuixCard]（surfaceContainer + 无阴影扁平 + squircle 圆角，
///   flutter_miuix 阶段1 起替换原手绘圆角近似实现）。
class AppCard extends StatelessWidget {
  const AppCard({
    super.key,
    required this.child,
    this.onTap,
    this.padding,
    this.margin,
    this.color,
    this.radius,
  });

  final Widget child;
  final VoidCallback? onTap;
  final EdgeInsetsGeometry? padding;
  final EdgeInsetsGeometry? margin;
  final Color? color;
  final double? radius;

  @override
  Widget build(BuildContext context) {
    const t = _Tokens();
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final r = radius ?? t.shapes.medium.x;

    // 阶段5d-L1：M3 分支已移除；原生 MiuixCard（squircle 圆角 + 无阴影扁平）。
    // 颜色显式取自 WinWin colorScheme（含 miuix 调色板），与替换前保持一致。
    final card = MiuixCard(
      cornerRadius: r,
      insideMargin: padding ?? const EdgeInsets.all(12),
      colors: MiuixCardColors(
        color: color ?? cs.surfaceContainer,
        contentColor: cs.onSurface,
      ),
      onPressed: onTap,
      child: child,
    );
    return margin == null ? card : Padding(padding: margin!, child: card);
  }
}

// ════════════════════════════════════════════════════════════════
// AppGroup
// ════════════════════════════════════════════════════════════════

/// 自适应分组容器（设置页 / 表单用）。
///
/// - MD3：surfaceContainer + 24dp 圆角，无分割线（靠间距分隔）。
/// - Miuix：[MiuixCard]（surface + squircle 圆角 + 0 elevation；外层
///   ClipPath 裁四角，保证行内按压反馈不溢出；flutter_miuix 阶段2 起替换）。
class AppGroup extends StatelessWidget {
  const AppGroup({super.key, required this.children, this.margin});

  final List<Widget> children;
  final EdgeInsetsGeometry? margin;

  @override
  Widget build(BuildContext context) {
    const t = _Tokens();
    final cs = TeakTheme.of(context).colors;
    // 阶段5d-L1：M3 分支已移除；MiuixCard + squircle 裁角（防按压溢出）。
    final r = t.shapes.large.x;
    return Container(
      margin: margin,
      child: ClipPath(
        clipper: ShapeBorderClipper(
          shape: MiuixSquircleBorder(cornerRadius: r),
        ),
        child: MiuixCard(
          cornerRadius: r,
          insideMargin: EdgeInsets.zero,
          colors: MiuixCardColors(
            color: cs.surface,
            contentColor: cs.onSurface,
          ),
          child: Column(children: children),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// AppPrimaryButton
// ════════════════════════════════════════════════════════════════

/// 自适应主按钮。
///
/// - MD3：渐变 primary→tertiary + 按压 0.96 弹簧（[AppPressFeedback] 触感）。
/// - Teak：[TeakButton]（主色纯色 + 超椭圆圆角 + 按压下沉反馈，
///   阶段5B-实现替换起由 teak_ui 自绘）。
class AppPrimaryButton extends StatefulWidget {
  const AppPrimaryButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.expanded = false,
    this.minWidth,
    this.minHeight,
    this.insideMargin,
    this.cornerRadius,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool expanded;

  /// 紧凑尺寸参数（null = Teak 默认）；用于发送栏等低矮输入条内，
  /// 避免按钮高于容器导致不和谐/裁切（B7-b 实机反馈）。
  final double? minWidth;
  final double? minHeight;
  final EdgeInsetsGeometry? insideMargin;
  final double? cornerRadius;

  @override
  State<AppPrimaryButton> createState() => _AppPrimaryButtonState();
}

class _AppPrimaryButtonState extends State<AppPrimaryButton> {
  @override
  Widget build(BuildContext context) {
    // 阶段5B：主按钮改经 TeakButton（暂委托 flutter_miuix 实现）。
    final button = TeakButton(
      onPressed: widget.onPressed,
      colors: TeakButtonDefaults.primaryColors(context),
      minWidth: widget.minWidth ?? TeakButtonDefaults.minWidth,
      minHeight: widget.minHeight ?? TeakButtonDefaults.minHeight,
      insideMargin: widget.insideMargin ?? TeakButtonDefaults.insideMargin,
      cornerRadius: widget.cornerRadius ?? TeakButtonDefaults.cornerRadius,
      child: widget.child,
    );
    return widget.expanded
        ? SizedBox(width: double.infinity, child: button)
        : button;
  }
}

// ════════════════════════════════════════════════════════════════
// AppSwitch
// ════════════════════════════════════════════════════════════════

/// 自适应开关。
///
/// - MD3：[Switch]（M3 标准 thumb 与轨道）。
/// - Teak：[TeakSwitch]（49×28 胶囊轨道 + 20dp thumb，点击/拖拽/键盘切换，
///   阶段5C 起由 teak_ui 自绘）。
class AppSwitch extends StatelessWidget {
  const AppSwitch({super.key, required this.value, this.onChanged});

  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) {
    // 阶段5C：开关改经 TeakSwitch（teak_ui 原生实现）。
    return TeakSwitch(value: value, onChanged: onChanged);
  }
}

// ════════════════════════════════════════════════════════════════
// AppListItem
// ════════════════════════════════════════════════════════════════

/// 自适应列表项 — 图标 + 标题 + 副标题 + 尾部。
///
/// - MD3：标准 [ListTile] + M3 ripple。
/// - Miuix：[MiuixBasicComponent]（标题/摘要 + 起始图标 + 尾部自定义，
///   整行按压反馈；flutter_miuix 阶段2 起替换原手绘行）。
class AppListItem extends StatelessWidget {
  const AppListItem({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.iconTint,
    this.trailing,
    this.onTap,
    this.borderRadius,
  });

  final Widget icon;
  final String title;
  final String? subtitle;
  final Color? iconTint;
  final Widget? trailing;
  final VoidCallback? onTap;
  final BorderRadius? borderRadius;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final tint = iconTint ?? cs.primary;

    // 阶段5d-L1：M3 分支已移除；MiuixBasicComponent 恒用。
    return MiuixBasicComponent(
      title: title,
      summary: subtitle,
      startAction: IconTheme(
        data: IconThemeData(
          color: tint,
          // 图标对齐行标题字号：MiuixBasicComponent 标题取 headline1；
          // 经 TextScaler 换算，与行标签实际渲染高度一致。
          size: appRowIconSize(context),
        ),
        child: icon,
      ),
      endActions: trailing == null ? null : [trailing!],
      insideMargin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      onClick: onTap,
    );
  }
}

// ════════════════════════════════════════════════════════════════
// AppSegmentedControl
// ════════════════════════════════════════════════════════════════

/// 自适应分段控件。
///
/// 恒用 flutter_miuix [MiuixTabRow]，但**容器背景透明**（2026-12-19）：
/// 四个分段直接渲染在宿主面（登录弹窗卡片）上，不再出现与卡片不同色的
/// 整条背景带；选中胶囊改用 `secondaryContainer`（与输入框默认填充同档灰），
/// 保证去掉背景带后选中态在卡片面上仍然可读（明暗两套均有对比）。
/// 未选中项保留库的 1px 内描边。
class AppSegmentedControl<T extends Object> extends StatelessWidget {
  const AppSegmentedControl({
    super.key,
    required this.segments,
    required this.value,
    required this.onChanged,
  });

  final List<(T, String)> segments;
  final T value;
  final ValueChanged<T> onChanged;

  @override
  Widget build(BuildContext context) {
    final index = segments.indexWhere((e) => e.$1 == value);
    final cs = TeakTheme.of(context).colors;
    return MiuixTabRow(
      // 容器透明：TAB 直接落在弹窗卡片面上（不再有页面底色的整条色带）。
      // 选中胶囊取 secondaryContainer，避免沿用 surfaceContainer（与卡片
      // 同色）导致选中态不可见。
      colors: MiuixTabRowColors(
        backgroundColor: AppColors.transparent,
        contentColor: cs.onSurfaceVariant,
        selectedBackgroundColor: cs.secondaryContainer,
        selectedContentColor: cs.onSecondaryContainer,
      ),
      tabs: segments.map((e) => e.$2).toList(),
      selectedTabIndex: index < 0 ? 0 : index,
      onTabSelected: (i) => onChanged(segments[i].$1),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// AppTextField / AppSearchField
// ════════════════════════════════════════════════════════════════

/// 自适应文本输入框。
///
/// - MD3：outlined + M3 label（原生 [TextField]，格式化器直传）。
/// - Teak：[TeakTextField]（Miuix 浮动标签 + 聚焦超椭圆描边，尺寸恒定；
///   阶段5B-实现替换起由 teak_ui 自绘）。
///
/// 桥接说明：`TeakTextField` 暂未暴露 `inputFormatters` 参数，而调用侧需要
/// 过滤输入；此处以 [_FormatterProxyController] 在控制器层应用格式化器——
/// 复用 Flutter 官方 [TextInputFormatter.formatEditUpdate]（与 EditableText
/// 内部同一机制），组件补齐该参数后可整体移除。
class AppTextField extends StatefulWidget {
  const AppTextField({
    super.key,
    this.controller,
    this.label,
    this.hint,
    this.prefix,
    this.suffix,
    this.obscureText = false,
    this.onChanged,
    this.onSubmitted,
    this.focusNode,
    this.keyboardType,
    this.inputFormatters,
    this.minLines,
    this.maxLines = 1,
    this.autofocus = false,
    this.enabled = true,
    this.readOnly = false,
    this.textInputAction,
    this.textStyle,
    this.cursorColor,
    this.colors,
  });

  final TextEditingController? controller;
  final String? label;
  final String? hint;
  final Widget? prefix;
  final Widget? suffix;
  final bool obscureText;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;
  final FocusNode? focusNode;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int? minLines;
  final int? maxLines;

  /// 挂载后自动聚焦（对话框内输入常用）。
  final bool autofocus;

  /// 是否可交互（false = 禁用态）。
  final bool enabled;

  /// 只读（可聚焦选中但不可编辑）。
  final bool readOnly;

  /// 键盘 action 按钮类型（send / search 等）。
  final TextInputAction? textInputAction;

  /// 输入文本样式（null 取上游默认）。
  final TextStyle? textStyle;

  /// 光标颜色（null 取上游默认）。
  final Color? cursorColor;

  /// 上游配色覆盖（深色弹窗等定制场景；null 取 Miuix 主题色）。
  final TeakTextFieldColors? colors;

  @override
  State<AppTextField> createState() => _AppTextFieldState();
}

class _AppTextFieldState extends State<AppTextField>
    with _FormatterBridgeMixin<AppTextField> {
  @override
  void didUpdateWidget(AppTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleBridgeUpdate(
      oldWidget.controller,
      oldWidget.inputFormatters,
      widget.controller,
      widget.inputFormatters,
    );
  }

  @override
  Widget build(BuildContext context) {
    // 阶段5B：输入框改经 TeakTextField（暂委托 flutter_miuix 实现）。
    final formatters = widget.inputFormatters;
    final hasFormatters = formatters?.isNotEmpty ?? false;
    final field = TeakTextField(
      controller: hasFormatters
          ? ensureBridge(widget.controller, formatters!)
          : widget.controller,
      focusNode: widget.focusNode,
      onChanged: widget.onChanged,
      label: widget.label ?? widget.hint ?? '',
      useLabelAsPlaceholder: widget.label == null && widget.hint != null,
      leadingIcon: widget.prefix,
      trailingIcon: widget.suffix,
      singleLine: (widget.maxLines ?? 1) == 1,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      keyboardType: widget.keyboardType,
      onSubmitted: widget.onSubmitted,
      obscureText: widget.obscureText,
      autofocus: widget.autofocus,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      textInputAction: widget.textInputAction,
      textStyle: widget.textStyle,
      cursorColor: widget.cursorColor,
      colors: widget.colors,
    );
    // TeakTextField 自含 SDK TextField 所需的 Material 祖先 / Theme /
    // 本地化（原 MiuixCompat 桥接已内化进 teak_ui），此处无需再包一层。
    return field;
  }
}

/// 格式化桥接状态基类：控制器层 formatter 桥接的生命周期（[AppTextField]
/// 与 [AppCapsuleTextField] 共用）。
///
/// `TeakTextField` 暂无 `inputFormatters` 参数，以
/// [_FormatterProxyController] 在控制器层应用格式化器链——复用 Flutter 官方
/// [TextInputFormatter.formatEditUpdate]（与 EditableText 内部同一机制），
/// 组件补齐该参数后可整体移除。
mixin _FormatterBridgeMixin<T extends StatefulWidget> on State<T> {
  /// 内部自建的基础控制器（外部未传入 controller 且需要格式化桥接时）。
  TextEditingController? _ownedController;

  /// 格式化桥接控制器（有格式化器时启用）。
  _FormatterProxyController? _bridge;

  /// 取得启用格式化桥接的控制器（惰性创建）。
  TextEditingController ensureBridge(
    TextEditingController? base,
    List<TextInputFormatter> formatters,
  ) {
    final existing = _bridge;
    if (existing != null) return existing;
    final resolved = base ?? (_ownedController ??= TextEditingController());
    return _bridge = _FormatterProxyController(resolved, formatters);
  }

  /// 在 [didUpdateWidget] 中调用：控制器或格式化器集合变化时重建桥接。
  void handleBridgeUpdate(
    TextEditingController? oldController,
    List<TextInputFormatter>? oldFormatters,
    TextEditingController? newController,
    List<TextInputFormatter>? newFormatters,
  ) {
    final oldHas = oldFormatters?.isNotEmpty ?? false;
    final newHas = newFormatters?.isNotEmpty ?? false;
    if (oldController != newController || oldHas != newHas) {
      _disposeBridge();
      return;
    }
    _bridge?.formatters = newFormatters ?? const [];
  }

  void _disposeBridge() {
    _bridge?.dispose();
    _bridge = null;
    _ownedController?.dispose();
    _ownedController = null;
  }

  @override
  void dispose() {
    _disposeBridge();
    super.dispose();
  }
}

/// 控制器层格式化桥接（flutter_miuix 1.3.0 缺 `inputFormatters` 参数的临时
/// 补偿）：在写入前经官方 formatter 链过滤，行为与 EditableText 内部一致。
class _FormatterProxyController extends TextEditingController {
  _FormatterProxyController(this._inner, List<TextInputFormatter> formatters)
    : formatters = List.of(formatters);

  final TextEditingController _inner;
  List<TextInputFormatter> formatters;

  @override
  TextEditingValue get value => _inner.value;

  @override
  set value(TextEditingValue newValue) {
    var formatted = newValue;
    for (final formatter in formatters) {
      formatted = formatter.formatEditUpdate(_inner.value, formatted);
    }
    _inner.value = formatted;
    // 同步通知本代理的监听者（EditableText 依赖 read-back 取过滤结果）。
    notifyListeners();
  }
}

/// 胶囊输入条替身（评论条 / 弹幕条 / 搜索框 / 聊天输入等"扁平胶囊"形态）。
///
/// 以 [TeakTextField] 的 [cornerRadius]/[insideMargin]/[colors] 复刻
/// "圆角 100 + 无边框填充"口径：
/// - 默认档：填充 `surfaceContainer` α0.5 + 紧凑内边距（评论条口径）；
/// - 透明档（[fillColor] 传透明、[insideMargin] 传 [EdgeInsets.zero]）：
///   外层容器已提供样式的场景（直播弹幕条 / 发弹幕面板），输入框自身不绘制。
///
/// [onPressed] 为"点击守卫"（登录态检查等）：TeakTextField 无 onTap，经
/// [Listener] 捕获指针按下（不参与手势竞技，输入框自身手势不受影响）。
class AppCapsuleTextField extends StatefulWidget {
  const AppCapsuleTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.hint,
    this.prefix,
    this.suffix,
    this.enabled = true,
    this.autofocus = false,
    this.obscureText = false,
    this.readOnly = false,
    this.onChanged,
    this.onSubmitted,
    this.onPressed,
    this.keyboardType,
    this.textInputAction,
    this.inputFormatters,
    this.minLines,
    this.maxLines = 1,
    this.textStyle,
    this.hintStyle,
    this.fillColor,
    this.insideMargin,
    this.cornerRadius,
    this.borderColor,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final String? hint;
  final Widget? prefix;
  final Widget? suffix;
  final bool enabled;
  final bool autofocus;
  final bool obscureText;
  final bool readOnly;
  final ValueChanged<String>? onChanged;
  final ValueChanged<String>? onSubmitted;

  /// 点击守卫（TeakTextField 无 onTap，以 [Listener] 指针事件捕获）。
  final VoidCallback? onPressed;

  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final List<TextInputFormatter>? inputFormatters;
  final int? minLines;
  final int? maxLines;

  /// 输入文本样式（null 取上游默认）。
  final TextStyle? textStyle;

  /// 占位文本样式；默认 13px `onSurfaceVariant`（原 material hint 口径）。
  final TextStyle? hintStyle;

  /// 填充色；默认 `surfaceContainer` α0.5（评论条口径）；传透明即透明档。
  final Color? fillColor;

  /// 内边距；默认紧凑（水平 [Style.md] / 垂直 [Style.sm]）。
  final EdgeInsets? insideMargin;

  final double? cornerRadius;

  /// 聚焦边框色；默认主题 primary；透明档可传透明关闭。
  final Color? borderColor;

  @override
  State<AppCapsuleTextField> createState() => _AppCapsuleTextFieldState();
}

class _AppCapsuleTextFieldState extends State<AppCapsuleTextField>
    with _FormatterBridgeMixin<AppCapsuleTextField> {
  /// 占位/格式化桥接所需的基础控制器（外部未传时自建）。
  TextEditingController? _fallbackController;

  TextEditingController get _effectiveController =>
      widget.controller ?? (_fallbackController ??= TextEditingController());

  @override
  void dispose() {
    _fallbackController?.dispose();
    super.dispose();
  }

  @override
  void didUpdateWidget(AppCapsuleTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    handleBridgeUpdate(
      oldWidget.controller,
      oldWidget.inputFormatters,
      widget.controller,
      widget.inputFormatters,
    );
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final controller = _effectiveController;
    final formatters = widget.inputFormatters;
    final hasFormatters = formatters?.isNotEmpty ?? false;
    final margin = widget.insideMargin ??
        const EdgeInsets.symmetric(horizontal: Style.md, vertical: Style.sm);
    final field = TeakTextField(
      controller: hasFormatters
          ? ensureBridge(controller, formatters!)
          : controller,
      focusNode: widget.focusNode,
      onChanged: widget.onChanged,
      // B7-c3 补丁：占位改由下方自绘——上游 label 占位起步 17px 且带过渡
      // 动画（实机反馈：字号偏大、输入时隐藏滞后）。
      label: '',
      leadingIcon: widget.prefix,
      trailingIcon: widget.suffix,
      singleLine: (widget.maxLines ?? 1) == 1,
      minLines: widget.minLines,
      maxLines: widget.maxLines,
      enabled: widget.enabled,
      readOnly: widget.readOnly,
      autofocus: widget.autofocus,
      obscureText: widget.obscureText,
      keyboardType: widget.keyboardType,
      textInputAction: widget.textInputAction,
      onSubmitted: widget.onSubmitted,
      textStyle: widget.textStyle,
      cornerRadius: widget.cornerRadius ?? AppShapes.miuix.pill.x,
      insideMargin: margin,
      colors: TeakTextFieldColors(
        backgroundColor: widget.fillColor ??
            tokens.colors.surfaceContainer.withValues(alpha: 0.5),
        labelColor: tokens.colors.onSurfaceVariant,
        borderColor: widget.borderColor ?? tokens.colors.primary,
      ),
    );
    // TeakTextField 自含 Material 兼容层，无需再经 MiuixCompat 桥接。
    Widget bridged = field;
    final hint = widget.hint;
    if (hint != null) {
      // 自绘占位（与上游文本区同构对齐）：prefix 透明副本占位宽度 +
      // 首行左对齐文本；controller 文本非空即即时隐藏（无动画）。
      bridged = Stack(
        // 显式居中：默认 topStart 会把"固有高 < 盒子高"的输入框钉在顶部，
        // 而占位叠加层(Positioned.fill + 对称 padding + Align.center)居中于
        // 整个盒子 ⇒ 输入内容与占位相差 (盒高−固有高)/2，切换状态时占位±位移。
        // 两子件同轴心（居中于盒）后，占位与输入文本/图标始终同高。
        alignment: Alignment.center,
        children: [
          bridged,
          Positioned.fill(
            child: IgnorePointer(
              child: Padding(
                padding:
                    EdgeInsets.only(top: margin.top, bottom: margin.bottom),
                child: Row(
                  children: [
                    if (widget.prefix != null)
                      // 与 TeakTextField 的 leadingIcon 前 insideMargin 对齐。
                      SizedBox(width: margin.left),
                    if (widget.prefix != null)
                      Visibility(
                        visible: false,
                        maintainSize: true,
                        maintainAnimation: true,
                        maintainState: true,
                        child: widget.prefix!,
                      ),
                    Expanded(
                      child: Padding(
                        padding: EdgeInsets.only(
                          // 与 TeakTextField 的 leadingIcon 后 8px 间距对齐，
                          // 保证自绘占位与输入文字左缘一致。
                          left: widget.prefix != null ? 8 : margin.left,
                          right: widget.suffix != null ? 0 : margin.right,
                        ),
                        child: Align(
                          alignment: Alignment.centerLeft,
                          child: ValueListenableBuilder<TextEditingValue>(
                            valueListenable: controller,
                            builder: (context, value, _) => value.text.isEmpty
                                ? Text(
                                    hint,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: widget.hintStyle ??
                                        TextStyle(
                                          fontSize: AppFontSizes.bodyMedium,
                                          color:
                                              tokens.colors.onSurfaceVariant,
                                        ),
                                  )
                                : const SizedBox.shrink(),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      );
    }
    final onPressed = widget.onPressed;
    if (onPressed == null) return bridged;
    return Listener(onPointerDown: (_) => onPressed(), child: bridged);
  }
}

/// 自适应搜索框 — 圆角填充 + 搜索图标 + 清除按钮。
class AppSearchField extends StatelessWidget {
  const AppSearchField({
    super.key,
    this.controller,
    this.hint = '搜索',
    this.onSubmitted,
    this.onChanged,
    this.focusNode,
  });

  final TextEditingController? controller;
  final String hint;
  final ValueChanged<String>? onSubmitted;
  final ValueChanged<String>? onChanged;
  final FocusNode? focusNode;

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return AppTextField(
      controller: controller,
      focusNode: focusNode,
      hint: hint,
      onChanged: onChanged,
      onSubmitted: onSubmitted,
      prefix: AppIcon(AppIcons.search(), color: cs.onSurfaceVariant, size: 20),
      suffix: controller == null
          ? null
          : ValueListenableBuilder<TextEditingValue>(
              valueListenable: controller!,
              builder: (context, value, _) {
                if (value.text.isEmpty) return const SizedBox.shrink();
                return MiuixIconButton(
                  minWidth: 32,
                  minHeight: 32,
                  child: AppIcon(AppIcons.clear(), size: 18),
                  onPressed: () {
                    controller!.clear();
                    onChanged?.call('');
                  },
                );
              },
            ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// AppActionTile
// ════════════════════════════════════════════════════════════════

/// 自适应方格动作项 — 个人页/动态页等"图标(或数值)+文字"网格用。
///
/// 通过 [icon] 或 [count] 二选一指定顶部内容：
/// - 传入 [icon]：渲染图标（动作入口，如离线缓存/历史记录）。
/// - 传入 [count]：渲染数值（统计项，如动态/关注/粉丝）。
///
/// 两套风格差异：
/// - MD3：图标/数值用 primary 色，InkWell 圆角 ripple，标准 spacing。
/// - Miuix：图标/数值用 onSurfaceVariant 色，扁平无 ripple，宽 spacing。
class AppActionTile extends StatelessWidget {
  const AppActionTile({
    super.key,
    this.icon,
    this.count,
    required this.label,
    this.onTap,
    this.iconTint,
    this.flexible = true,
  }) : assert(
         icon != null || count != null,
         'AppActionTile 需传入 icon 或 count 之一',
       );

  final IconData? icon;
  final String? count;
  final String label;
  final VoidCallback? onTap;
  final Color? iconTint;

  /// 是否自带 [Flexible] 外壳（默认 true，直接作为 Row 子项使用）。
  ///
  /// 演示模式的外壳会把组件包进多层 Widget，此时须置 false 并由调用方
  /// 自行在最外层提供 [Flexible]，否则会触发 ParentDataWidget 断言。
  final bool flexible;

  @override
  Widget build(BuildContext context) {
    const t = _Tokens();
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    // 阶段5d-L1：M3 分支已移除。
    final contentColor = iconTint ?? cs.onSurfaceVariant;
    const spacing = 8.0;

    final tile = ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 80),
      child: AspectRatio(
        aspectRatio: 1,
        child: Column(
          spacing: spacing,
          mainAxisSize: MainAxisSize.min,
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            if (icon != null)
              AppIcon(icon!, color: contentColor, size: 22)
            else
              Text(
                count ?? '-',
                style: tokens.ink.copyWith(
                  fontWeight: t.typo.titleWeight,
                  color: contentColor,
                ),
              ),
            Text(
              label,
              style: tokens.ink.copyWith(
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );

    // 阶段5d-L1：M3 分支已移除；按压反馈恒为原生 MiuixPressable。
    final pressed = MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: onTap,
      enabled: onTap != null,
      child: tile,
    );
    return flexible ? Flexible(child: pressed) : pressed;
  }
}

// ════════════════════════════════════════════════════════════════
// AppProgressBar
// ════════════════════════════════════════════════════════════════

/// 自适应线性进度条 — 个人页经验进度等细条场景。
///
/// 风格差异：
/// - MD3：primary 色，4px 标准 M3 高度，圆角 2。
/// - Miuix：[MiuixLinearProgressIndicator]（tertiary 色，3px 中等高度，
///   全圆角；flutter_miuix 阶段1 起替换原 LinearProgressIndicator 近似实现）。
class AppProgressBar extends StatelessWidget {
  const AppProgressBar({super.key, required this.value, this.height});

  /// 进度值 0.0–1.0。null 或非有限值视为 0。
  final double? value;

  /// 覆盖默认高度；不传则按风格解析。
  final double? height;

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    final v = (value == null || !value!.isFinite)
        ? 0.0
        : value!.clamp(0.0, 1.0);

    // 阶段5d-L1：M3 分支已移除；原生 Miuix 线性进度条（自带全圆角轨道），
    // 保留替换前的 tertiary 配色与 3px 高度。
    return MiuixLinearProgressIndicator(
      progress: v,
      height: height ?? 3.0,
      colors: MiuixProgressIndicatorColors(
        foregroundColor: cs.tertiary,
        disabledForegroundColor: cs.tertiary,
        backgroundColor: cs.surfaceContainerHighest,
      ),
    );
  }
}
