import 'dart:math' as math;

import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';

/// 基础行颜色配置。
@immutable
class TeakBasicComponentColors {
  const TeakBasicComponentColors({
    required this.color,
    required this.disabledColor,
  });

  final Color color;
  final Color disabledColor;

  /// 根据 [enabled] 返回当前颜色。
  Color resolve(bool enabled) => enabled ? color : disabledColor;
}

/// 基础行默认值（HyperOS 4 口径）。
class TeakBasicComponentDefaults {
  TeakBasicComponentDefaults._();

  /// 组件四周默认内边距。
  static const EdgeInsets insideMargin = EdgeInsets.all(16);

  /// 标题字号。
  static const double titleFontSize = 16;

  /// 摘要字号。
  static const double summaryFontSize = 13;

  /// 悬停遮罩透明度。
  ///
  /// 刻意比 Miuix `MiuixPressable` 的 0.06 更淡：HyperOS 浅色选中面
  /// `secondaryContainer`（#F0F0F0）铺在白卡 `surfaceContainer`（#FFFFFF）上
  /// 等效约 `onSurface` 6%，hover 若仍取 0.06 会与选中态几乎同色、无法区分；
  /// 0.04 在浅 / 深色下都明显淡于选中态。
  static const double hoverAlpha = 0.04;

  /// 键盘焦点高亮透明度（对齐 Miuix `MiuixPressable` 的 focus 口径）。
  static const double focusAlpha = 0.08;

  /// 按压遮罩透明度（对齐 Miuix `MiuixPressable` 的 press 口径，可与 hover 叠加）。
  static const double pressAlpha = 0.10;

  /// 标题默认颜色。
  static TeakBasicComponentColors titleColor(BuildContext context) {
    final colors = TeakTheme.of(context).colors;
    return TeakBasicComponentColors(
      color: colors.onSurface,
      disabledColor: colors.onSurfaceVariant.withValues(alpha: 0.38),
    );
  }

  /// 摘要默认颜色。
  static TeakBasicComponentColors summaryColor(BuildContext context) {
    final colors = TeakTheme.of(context).colors;
    return TeakBasicComponentColors(
      color: colors.onSurfaceVariant,
      disabledColor: colors.onSurfaceVariant.withValues(alpha: 0.38),
    );
  }
}

/// 基础行的无障碍角色。
enum TeakBasicComponentRole {
  button,
  checkbox,
  radioButton,
  switchControl,
  tab,
  dropdownList,
}

/// 设置行 / 列表行的通用基础组件（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// 可直接传入 [title]/[summary]，也可用 [content] 替换中心内容。存在起始或
/// 结束操作时，内部 RenderBox 会先测量起始项，再把“剩余宽度减 8”中的最多
/// 60% 分给结束项，余量交给中心项；这正是源组件防止溢出破坏 2:5:3 布局的
/// 测量方式，而不是普通 `Row + Expanded`。
///
/// 桌面交互与 Miuix `MiuixPressable` 同源：hover 4% / 键盘焦点 8% / 按压 10%
/// 弹簧遮罩（可叠加），Enter/Space 激活；仅 `enabled && onClick != null` 生效。
class TeakBasicComponent extends StatefulWidget {
  const TeakBasicComponent({
    super.key,
    this.title,
    this.titleColor,
    this.summary,
    this.summaryColor,
    this.startAction,
    this.endActions,
    this.bottomAction,
    this.insideMargin = TeakBasicComponentDefaults.insideMargin,
    this.onClick,
    this.onClickLabel,
    this.role,
    this.holdDownState = false,
    this.enabled = true,
    this.endMaxFraction = 0.6,
    this.content,
  });

  final String? title;
  final TeakBasicComponentColors? titleColor;
  final String? summary;
  final TeakBasicComponentColors? summaryColor;
  final Widget? startAction;
  final List<Widget>? endActions;
  final Widget? bottomAction;
  final EdgeInsetsGeometry insideMargin;
  final VoidCallback? onClick;
  final String? onClickLabel;
  final TeakBasicComponentRole? role;
  final bool holdDownState;
  final bool enabled;

  /// 结束项最多占「起始项之后剩余宽度」的比例（默认 0.6，即 2:5:3 口径）。
  ///
  /// 行末放分段栏等较宽控件时调大（如 0.75），避免被压到省略号。
  final double endMaxFraction;

  /// 自定义中心内容；为 null 时由 [title] 与 [summary] 构建。
  final List<Widget>? content;

  @override
  State<TeakBasicComponent> createState() => _TeakBasicComponentState();
}

/// 由阻尼比与响应时间构造弹簧（对应 Miuix `folmeSpring`：
/// stiffness = (2π / response)²）。
SpringDescription _interactionSpring(double damping, double response) {
  return SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: math.pow(2.0 * math.pi / response, 2).toDouble(),
    ratio: damping,
  );
}

class _TeakBasicComponentState extends State<TeakBasicComponent>
    with SingleTickerProviderStateMixin {
  late final AnimationController _overlay =
      AnimationController.unbounded(vsync: this);

  // 进 / 出弹簧规格对齐 Miuix `MiuixPressable`：
  // hover 1.0/0.6 ↔ 0.96/0.2，press 1.0/0.2 ↔ 0.95/0.35。
  static final SpringDescription _hoverEnterSpring =
      _interactionSpring(1.0, 0.6);
  static final SpringDescription _hoverExitSpring =
      _interactionSpring(0.96, 0.2);
  static final SpringDescription _pressEnterSpring =
      _interactionSpring(1.0, 0.2);
  static final SpringDescription _pressExitSpring =
      _interactionSpring(0.95, 0.35);

  bool _hovered = false;
  bool _focused = false;
  bool _pressed = false;

  /// 仅可点击行有 hover / 焦点 / 按压反馈（纯展示行不“假装”可点）。
  bool get _interactive => widget.enabled && widget.onClick != null;

  @override
  void initState() {
    super.initState();
    if (widget.holdDownState) {
      _overlay.value = TeakBasicComponentDefaults.pressAlpha;
    }
  }

  @override
  void didUpdateWidget(TeakBasicComponent oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.holdDownState != widget.holdDownState) {
      _animateOverlay(
        widget.holdDownState ? _pressEnterSpring : _pressExitSpring,
      );
    }
    if (!_interactive && (_hovered || _focused || _pressed)) {
      _hovered = false;
      _focused = false;
      _pressed = false;
      _animateOverlay(_hoverExitSpring);
    }
  }

  @override
  void dispose() {
    _overlay.dispose();
    super.dispose();
  }

  double get _targetAlpha {
    if (!_interactive) return 0;
    var alpha = 0.0;
    if (_hovered) alpha += TeakBasicComponentDefaults.hoverAlpha;
    if (_focused) alpha += TeakBasicComponentDefaults.focusAlpha;
    if (_pressed || widget.holdDownState) {
      alpha += TeakBasicComponentDefaults.pressAlpha;
    }
    return alpha;
  }

  void _animateOverlay(SpringDescription spring) {
    _overlay.animateWith(
      SpringSimulation(spring, _overlay.value, _targetAlpha, 0),
    );
  }

  void _setHovered(bool value) {
    if (_hovered == value) return;
    _hovered = value;
    _animateOverlay(value ? _hoverEnterSpring : _hoverExitSpring);
  }

  void _setFocused(bool value) {
    if (_focused == value) return;
    _focused = value;
    _animateOverlay(value ? _hoverEnterSpring : _hoverExitSpring);
  }

  void _setPressed(bool value) {
    if (_pressed == value) return;
    _pressed = value;
    _animateOverlay(value ? _pressEnterSpring : _pressExitSpring);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final effectiveEnabled = _interactive;
    final resolvedTitleColor =
        widget.titleColor ?? TeakBasicComponentDefaults.titleColor(context);
    final resolvedSummaryColor = widget.summaryColor ??
        TeakBasicComponentDefaults.summaryColor(context);
    final centerChildren = widget.content ??
        <Widget>[
          if (widget.title != null)
            Text(
              widget.title!,
              style: TextStyle(
                fontSize: TeakBasicComponentDefaults.titleFontSize,
                fontWeight: FontWeight.w500,
                color: resolvedTitleColor.resolve(widget.enabled),
              ),
            ),
          if (widget.summary != null)
            Text(
              widget.summary!,
              style: TextStyle(
                fontSize: TeakBasicComponentDefaults.summaryFontSize,
                color: resolvedSummaryColor.resolve(widget.enabled),
              ),
            ),
        ];

    final center = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.start,
      children: centerChildren,
    );
    final hasSideActions =
        widget.startAction != null || widget.endActions != null;
    Widget mainContent;
    if (!hasSideActions) {
      mainContent = Align(
        alignment: AlignmentDirectional.centerStart,
        child: center,
      );
    } else {
      mainContent = _BasicComponentRow(
        endMaxFraction: widget.endMaxFraction,
        start: widget.startAction == null
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [widget.startAction!],
              ),
        center: center,
        end: widget.endActions == null
            ? null
            : Column(
                mainAxisSize: MainAxisSize.min,
                mainAxisAlignment: MainAxisAlignment.center,
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  // 单项直接作为 Column 子项，保留外层下发的有界宽度（供内部
                  // Flexible/省略号生效）；多项才包一层 Row，避免 Row 的非弹性
                  // 子项按无界宽度测量导致行末内容溢出。
                  if (widget.endActions!.length == 1)
                    widget.endActions!.single
                  else
                    Row(
                      mainAxisSize: MainAxisSize.min,
                      children: widget.endActions!,
                    ),
                ],
              ),
      );
    }

    Widget body = Column(
      mainAxisSize: MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        mainContent,
        if (widget.bottomAction != null) ...[
          const SizedBox(height: 8),
          widget.bottomAction!,
        ],
      ],
    );
    body = Padding(padding: widget.insideMargin, child: body);
    body = ConstrainedBox(
      constraints: const BoxConstraints(minHeight: 56),
      child: body,
    );

    if (_interactive) {
      body = Stack(
        fit: StackFit.passthrough,
        children: [
          body,
          Positioned.fill(
            child: IgnorePointer(
              child: AnimatedBuilder(
                animation: _overlay,
                builder: (context, _) {
                  final alpha = _overlay.value;
                  if (alpha <= 0.001) return const SizedBox.shrink();
                  return ColoredBox(
                    color: tokens.colors.onSurface.withValues(
                      alpha: alpha.clamp(0.0, 1.0),
                    ),
                  );
                },
              ),
            ),
          ),
        ],
      );
    }

    body = MouseRegion(
      cursor: effectiveEnabled
          ? SystemMouseCursors.click
          : SystemMouseCursors.basic,
      onEnter: _interactive ? (_) => _setHovered(true) : null,
      onExit: _interactive ? (_) => _setHovered(false) : null,
      child: FocusableActionDetector(
        enabled: _interactive,
        onShowFocusHighlight: _interactive ? _setFocused : null,
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.numpadEnter): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onClick!();
              return null;
            },
          ),
        },
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: effectiveEnabled ? widget.onClick : null,
          onTapDown: _interactive ? (_) => _setPressed(true) : null,
          onTapUp: _interactive ? (_) => _setPressed(false) : null,
          onTapCancel: _interactive ? () => _setPressed(false) : null,
          child: body,
        ),
      ),
    );

    return Semantics(
      container: true,
      label: widget.onClickLabel,
      enabled: effectiveEnabled,
      button: widget.role == TeakBasicComponentRole.button ||
          widget.role == TeakBasicComponentRole.dropdownList,
      checked: widget.role == TeakBasicComponentRole.checkbox ||
              widget.role == TeakBasicComponentRole.radioButton ||
              widget.role == TeakBasicComponentRole.switchControl
          ? false
          : null,
      onTap: effectiveEnabled ? widget.onClick : null,
      child: SizedBox(width: double.infinity, child: body),
    );
  }
}

enum _BasicSlotType { start, center, end }

class _BasicComponentRow extends MultiChildRenderObjectWidget {
  _BasicComponentRow({
    required double endMaxFraction,
    Widget? start,
    required Widget center,
    Widget? end,
    // ignore: prefer_initializing_formals
  })  : _endMaxFraction = endMaxFraction,
        super(children: [
          if (start != null)
            _BasicSlot(slot: _BasicSlotType.start, child: start),
          _BasicSlot(slot: _BasicSlotType.center, child: center),
          if (end != null) _BasicSlot(slot: _BasicSlotType.end, child: end),
        ]);

  final double _endMaxFraction;

  @override
  RenderObject createRenderObject(BuildContext context) => _RenderBasicComponentRow(
        Directionality.of(context),
        _endMaxFraction,
      );

  @override
  void updateRenderObject(
    BuildContext context,
    covariant _RenderBasicComponentRow renderObject,
  ) {
    renderObject
      ..textDirection = Directionality.of(context)
      ..endMaxFraction = _endMaxFraction;
  }
}

class _BasicSlot extends ParentDataWidget<_BasicParentData> {
  const _BasicSlot({required this.slot, required super.child});

  final _BasicSlotType slot;

  @override
  void applyParentData(RenderObject renderObject) {
    final parentData = renderObject.parentData! as _BasicParentData;
    if (parentData.slot != slot) {
      parentData.slot = slot;
      final parent = renderObject.parent;
      if (parent is RenderObject) parent.markNeedsLayout();
    }
  }

  @override
  Type get debugTypicalAncestorWidgetClass => _BasicComponentRow;
}

class _BasicParentData extends ContainerBoxParentData<RenderBox> {
  _BasicSlotType? slot;
}

class _RenderBasicComponentRow extends RenderBox
    with
        ContainerRenderObjectMixin<RenderBox, _BasicParentData>,
        RenderBoxContainerDefaultsMixin<RenderBox, _BasicParentData> {
  _RenderBasicComponentRow(this._textDirection, this._endMaxFraction);

  static const double _spacer = 8;
  TextDirection _textDirection;
  double _endMaxFraction;

  set textDirection(TextDirection value) {
    if (_textDirection == value) return;
    _textDirection = value;
    markNeedsLayout();
  }

  set endMaxFraction(double value) {
    if (_endMaxFraction == value) return;
    _endMaxFraction = value;
    markNeedsLayout();
  }

  @override
  void setupParentData(RenderBox child) {
    if (child.parentData is! _BasicParentData) {
      child.parentData = _BasicParentData();
    }
  }

  RenderBox? _childFor(_BasicSlotType slot) {
    RenderBox? child = firstChild;
    while (child != null) {
      final data = child.parentData! as _BasicParentData;
      if (data.slot == slot) return child;
      child = data.nextSibling;
    }
    return null;
  }

  @override
  void performLayout() {
    final start = _childFor(_BasicSlotType.start);
    final center = _childFor(_BasicSlotType.center)!;
    final end = _childFor(_BasicSlotType.end);
    final maxWidth = constraints.hasBoundedWidth ? constraints.maxWidth : 0.0;
    final loose = constraints.copyWith(minWidth: 0, minHeight: 0);

    start?.layout(loose, parentUsesSize: true);
    final startWidth = start?.size.width ?? 0;
    final startSpacer = startWidth > 0 ? _spacer : 0.0;
    final widthAfterStart = math.max(0.0, maxWidth - startWidth - startSpacer);

    // 结束项直接按「剩余宽度的 [endMaxFraction]」上限松约束布局：
    // 自然尺寸的子项仍按内容取宽，只有贪婪撑满的子项才吃到上限。
    // 这里刻意不查结束项的固有宽度——Ticker/LayoutBuilder 型子项
    // （如行内 TeakSlider）不支持固有尺寸查询，一查就抛断言。
    final endHardCap =
        (math.max(0.0, widthAfterStart - _spacer) * _endMaxFraction)
            .floorToDouble();
    end?.layout(
      loose.copyWith(maxWidth: endHardCap),
      parentUsesSize: true,
    );
    final endWidth = end?.size.width ?? 0;
    final endSpacer = endWidth > 0 ? _spacer : 0.0;
    final centerWidth = math.max(0.0, widthAfterStart - endWidth - endSpacer);
    center.layout(
      loose.copyWith(maxWidth: centerWidth),
      parentUsesSize: true,
    );

    final startHeight = start?.size.height ?? 0;
    final endHeight = end?.size.height ?? 0;
    final rowHeight = math.max(
      startHeight,
      math.max(center.size.height, endHeight),
    );
    final layoutHeight = constraints.constrainHeight(rowHeight);
    final layoutWidth = constraints.hasBoundedWidth
        ? constraints.maxWidth
        : constraints.constrainWidth(startWidth +
            startSpacer +
            center.size.width +
            endSpacer +
            endWidth);
    size = Size(layoutWidth, layoutHeight);

    void place(RenderBox? child, double logicalX, double y) {
      if (child == null) return;
      final x = _textDirection == TextDirection.ltr
          ? logicalX
          : size.width - logicalX - child.size.width;
      (child.parentData! as _BasicParentData).offset = Offset(x, y);
    }

    place(start, 0, math.max(0.0, rowHeight - startHeight) / 2);
    place(
      center,
      startWidth + startSpacer,
      (rowHeight - center.size.height) / 2,
    );
    place(
      end,
      size.width - endWidth,
      math.max(0.0, rowHeight - endHeight) / 2,
    );
  }

  @override
  double computeMinIntrinsicWidth(double height) {
    final start = _childFor(_BasicSlotType.start);
    final center = _childFor(_BasicSlotType.center)!;
    final end = _childFor(_BasicSlotType.end);
    final startWidth = start?.getMinIntrinsicWidth(height) ?? 0;
    final centerWidth = center.getMinIntrinsicWidth(height);
    final endWidth = end?.getMinIntrinsicWidth(height) ?? 0;
    return startWidth +
        (startWidth > 0 ? _spacer : 0) +
        centerWidth +
        (endWidth > 0 ? _spacer : 0) +
        endWidth;
  }

  @override
  double computeMaxIntrinsicWidth(double height) {
    final start = _childFor(_BasicSlotType.start);
    final center = _childFor(_BasicSlotType.center)!;
    final end = _childFor(_BasicSlotType.end);
    final startWidth = start?.getMaxIntrinsicWidth(height) ?? 0;
    final centerWidth = center.getMaxIntrinsicWidth(height);
    final endWidth = end?.getMaxIntrinsicWidth(height) ?? 0;
    return startWidth +
        (startWidth > 0 ? _spacer : 0) +
        centerWidth +
        (endWidth > 0 ? _spacer : 0) +
        endWidth;
  }

  @override
  double computeMinIntrinsicHeight(double width) =>
      _intrinsicHeight(width, minimum: true);

  @override
  double computeMaxIntrinsicHeight(double width) =>
      _intrinsicHeight(width, minimum: false);

  double _intrinsicHeight(double width, {required bool minimum}) {
    double heightFor(RenderBox? child) {
      if (child == null) return 0;
      return minimum
          ? child.getMinIntrinsicHeight(width)
          : child.getMaxIntrinsicHeight(width);
    }

    return math.max(
      heightFor(_childFor(_BasicSlotType.start)),
      math.max(
        heightFor(_childFor(_BasicSlotType.center)),
        heightFor(_childFor(_BasicSlotType.end)),
      ),
    );
  }

  @override
  void paint(PaintingContext context, Offset offset) {
    defaultPaint(context, offset);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      defaultHitTestChildren(result, position: position);
}
