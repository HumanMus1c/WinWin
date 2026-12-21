import 'dart:math' as math;

import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixTheme;

import '../theme/teak_theme.dart';

/// Teak 分段栏默认值（HyperOS 4 口径）。
///
/// 高度对齐 bdFun 顶栏分段行（`HomeTopBarTabsHeight` 40dp）；指示器为
/// 12dp 超椭圆胶囊；指示器位移走弹簧（阻尼 0.8 / 响应 0.35，轻微过冲回弹）。
class TeakSegmentedBarDefaults {
  TeakSegmentedBarDefaults._();

  static const double height = 40;
  static const double itemGap = 8;
  static const double pillRadius = 12;

  /// 悬停提亮 / 按压下沉（与全局 TAB 轨道同口径）。
  static const double hoverAlpha = 0.06;
  static const double sinkAmount = 0.98;
  static const Duration pressDownDuration = Duration(milliseconds: 90);
  static const Duration pressUpDuration = Duration(milliseconds: 160);

  /// 指示器弹簧（bdFun 分段同档：低阻尼、中等响应，松手轻微过冲回弹）。
  static final SpringDescription spring = SpringDescription.withDampingRatio(
    mass: 1,
    stiffness: math.pow(2 * math.pi / 0.35, 2).toDouble(),
    ratio: 0.8,
  );
}

/// Teak 原生分段栏（HyperOS 4）。
///
/// 与 flutter_miuix `MiuixTabRow` 的差异（2026-12-19 登录弹窗批次）：
/// - **容器透明**：分段直接渲染在宿主面（弹窗卡片）上，不再有整条背景带；
/// - **无未选中描边**：去掉 MiuixTabRow 的逐项 1px 内描边，只保留选中胶囊；
/// - **弹簧指示器**：选中胶囊位移用 [SpringSimulation] 弹簧解算，带轻微
///   过冲回弹（MiuixTabRow 非 contour 分支为瞬时跳变）；
/// - **桌面交互**：hover 6% 提亮 + 按压 0.98 下沉 + 手型光标（以及语义标签）。
///
/// 布局为全宽等分（`(宽 - 间距) / 项数`），适合弹窗内的 3–5 个分段。
class TeakSegmentedBar extends StatefulWidget {
  const TeakSegmentedBar({
    super.key,
    required this.tabs,
    required this.selectedIndex,
    required this.onSelected,
    this.height = TeakSegmentedBarDefaults.height,
    this.itemGap = TeakSegmentedBarDefaults.itemGap,
    this.fontSize,
    this.pillColor,
    this.selectedContentColor,
    this.contentColor,
  });

  /// 分段文本（顺序与索引一一对应）。
  final List<String> tabs;

  /// 当前选中索引（越界自动夹取）。
  final int selectedIndex;

  /// 选中回调（传索引）。
  final ValueChanged<int> onSelected;

  final double height;
  final double itemGap;

  /// 分段文本字号；null 取 Miuix `body1`（弹窗内默认口径）。
  /// 设置行等紧凑场景传更小字号（如 13）。
  final double? fontSize;

  /// 选中胶囊底色；null 取 `secondaryContainer`（卡片面上可读的中性面）。
  final Color? pillColor;

  /// 选中文本色；null 取 `onSecondaryContainer`。
  final Color? selectedContentColor;

  /// 未选中文本色；null 取 `onSurfaceVariant`。
  final Color? contentColor;

  @override
  State<TeakSegmentedBar> createState() => _TeakSegmentedBarState();
}

class _TeakSegmentedBarState extends State<TeakSegmentedBar>
    with SingleTickerProviderStateMixin {
  /// 指示器位置（以「项」为单位，允许弹簧过冲越过 [0, count-1]）。
  late final AnimationController _indicator = AnimationController.unbounded(
    vsync: this,
    value: widget.tabs.isEmpty
        ? 0
        : widget.selectedIndex.clamp(0, widget.tabs.length - 1).toDouble(),
  );

  int? _hoverIndex;
  int? _pressIndex;

  @override
  void didUpdateWidget(TeakSegmentedBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final count = widget.tabs.length;
    final target =
        count == 0 ? 0.0 : widget.selectedIndex.clamp(0, count - 1).toDouble();
    final selectionChanged = oldWidget.selectedIndex != widget.selectedIndex;
    final countChanged = oldWidget.tabs.length != widget.tabs.length;
    if (!selectionChanged && !countChanged) return;
    if (count == 0) {
      _indicator.value = 0;
      return;
    }
    // 从当前（可能仍在过冲中的）位置与速度续接，避免连点时跳帧。
    _indicator.animateWith(
      SpringSimulation(
        TeakSegmentedBarDefaults.spring,
        _indicator.value,
        target,
        _indicator.velocity,
      ),
    );
  }

  @override
  void dispose() {
    _indicator.dispose();
    super.dispose();
  }

  void _setHover(int? index) {
    if (_hoverIndex == index) return;
    setState(() => _hoverIndex = index);
  }

  void _setPress(int? index) {
    if (_pressIndex == index) return;
    setState(() => _pressIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    final tabs = widget.tabs;
    final count = tabs.length;
    if (count == 0) {
      return SizedBox(height: widget.height);
    }
    final selected = widget.selectedIndex.clamp(0, count - 1);
    final fontSize = widget.fontSize ??
        MiuixTheme.of(context).textStyles.body1.fontSize ??
        16;
    return SizedBox(
      height: widget.height,
      child: LayoutBuilder(
        builder: (context, constraints) {
          final width =
              constraints.maxWidth.isFinite ? constraints.maxWidth : 0.0;
          final itemWidth = math.max(
            0.0,
            (width - widget.itemGap * (count - 1)) / count,
          );
          return ClipRect(
            child: AnimatedBuilder(
              animation: _indicator,
              // 文本行不随指示器每帧重建（仅在 hover/按压/选中变化时重建）。
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < count; i++) ...[
                    if (i > 0) SizedBox(width: widget.itemGap),
                    SizedBox(
                      width: itemWidth,
                      child: _buildItem(context, cs, i, selected, fontSize),
                    ),
                  ],
                ],
              ),
              builder: (context, child) {
                // 弹簧允许过冲：指示器可短暂越过目标项，ClipRect 收边。
                final position = _indicator.value;
                return Stack(
                  children: [
                    Positioned(
                      left: position * (itemWidth + widget.itemGap),
                      top: 0,
                      bottom: 0,
                      width: itemWidth,
                      child: DecoratedBox(
                        decoration: ShapeDecoration(
                          color: widget.pillColor ?? cs.secondaryContainer,
                          shape: RoundedSuperellipseBorder(
                            borderRadius: BorderRadius.circular(
                              TeakSegmentedBarDefaults.pillRadius,
                            ),
                          ),
                        ),
                      ),
                    ),
                    // 文本行仅在 hover / 按压 / 选中变化时重建。
                    ?child,
                  ],
                );
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildItem(
    BuildContext context,
    TeakColorScheme cs,
    int index,
    int selected,
    double fontSize,
  ) {
    final isSelected = index == selected;
    final hovered = _hoverIndex == index;
    final pressed = _pressIndex == index;
    final radius =
        BorderRadius.circular(TeakSegmentedBarDefaults.pillRadius);
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => _setHover(index),
      onExit: (_) => _setHover(null),
      child: Listener(
        behavior: HitTestBehavior.translucent,
        onPointerDown: (_) {
          _setHover(index);
          _setPress(index);
        },
        onPointerUp: (_) => _setPress(null),
        onPointerCancel: (_) => _setPress(null),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: () => widget.onSelected(index),
          child: AnimatedScale(
            scale: pressed ? TeakSegmentedBarDefaults.sinkAmount : 1.0,
            duration: pressed
                ? TeakSegmentedBarDefaults.pressDownDuration
                : TeakSegmentedBarDefaults.pressUpDuration,
            curve: Curves.easeOut,
            child: DecoratedBox(
              decoration: BoxDecoration(
                color: !isSelected && hovered
                    ? cs.onSurface
                        .withValues(alpha: TeakSegmentedBarDefaults.hoverAlpha)
                    : null,
                borderRadius: radius,
              ),
              child: Center(
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 8),
                  child: Text(
                    widget.tabs[index],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: fontSize,
                      // 显式行高收紧行盒，Center 后光学居中。
                      height: 1.2,
                      fontWeight:
                          isSelected ? FontWeight.w600 : FontWeight.normal,
                      color: isSelected
                          ? (widget.selectedContentColor ??
                              cs.onSecondaryContainer)
                          : (widget.contentColor ?? cs.onSurfaceVariant),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
