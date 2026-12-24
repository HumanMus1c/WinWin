import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'adaptive_breakpoints.dart';

/// 一次 [AdaptiveBuilder] 解析出的内容宽度与派生度量。
@immutable
class AdaptiveMetrics {
  const AdaptiveMetrics({required this.contentWidth});

  /// 当前布局可用内容宽度（LayoutBuilder 约束宽度，非窗口宽度）。
  final double contentWidth;

  AdaptiveSizeClass get sizeClass =>
      AdaptiveBreakpoints.sizeClassOf(contentWidth);

  bool atLeast(AdaptiveSizeClass size) => sizeClass.index >= size.index;

  int columns({
    required double minItemWidth,
    double gap = 12,
    int? maxColumns,
  }) =>
      AdaptiveBreakpoints.columns(
        contentWidth: contentWidth,
        minItemWidth: minItemWidth,
        gap: gap,
        maxColumns: maxColumns,
      );

  int steppedColumns(List<AdaptiveStep> steps) =>
      AdaptiveBreakpoints.steppedColumns(contentWidth, steps);
}

/// 页面级自适应作用域：把「页面内容宽度」注入整棵子树。
///
/// 与 CSS 容器查询（`.page{container-type:inline-size}`）等价：断点与形态切换
/// 统一按页面内容宽判定，不因子树内边距（如卡片 padding）而偏移。
class AdaptiveScope extends InheritedWidget {
  const AdaptiveScope({super.key, required this.metrics, required super.child});

  final AdaptiveMetrics metrics;

  static AdaptiveMetrics? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AdaptiveScope>()?.metrics;

  @override
  bool updateShouldNotify(AdaptiveScope oldWidget) =>
      oldWidget.metrics.contentWidth != metrics.contentWidth;
}

/// 自适应容器：测量自身可用宽度并建立 [AdaptiveScope]（页面根节点使用一次）。
class AdaptiveContainer extends StatelessWidget {
  const AdaptiveContainer({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width =
            constraints.hasBoundedWidth ? constraints.maxWidth : 0.0;
        return AdaptiveScope(
          metrics: AdaptiveMetrics(contentWidth: width),
          child: child,
        );
      },
    );
  }
}

/// 自适应构建器：优先读取 [AdaptiveScope] 的页面内容宽度；未建立作用域时
/// 回退为自身可用宽度。页面需要按档位做分支（如决定展示条数）时使用。
class AdaptiveBuilder extends StatelessWidget {
  const AdaptiveBuilder({super.key, required this.builder});

  final Widget Function(BuildContext context, AdaptiveMetrics metrics) builder;

  @override
  Widget build(BuildContext context) {
    final AdaptiveMetrics? scoped = AdaptiveScope.maybeOf(context);
    if (scoped != null) return builder(context, scoped);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width =
            constraints.hasBoundedWidth ? constraints.maxWidth : 0.0;
        return builder(context, AdaptiveMetrics(contentWidth: width));
      },
    );
  }
}

/// 原语一 AdaptiveStack：一行 1 个 ↔ 一行 N 个。
///
/// 默认阶梯 [kAdaptiveOneToThreeSteps]（MD 起 1 → 3）；子项不足 N 个时
/// 按实际数量均分，避免隐藏项留下空列。子项超过 N 个时自动换行。
class AdaptiveStack extends StatelessWidget {
  const AdaptiveStack({
    super.key,
    required this.children,
    this.steps = kAdaptiveOneToThreeSteps,
    this.spacing = 12,
    this.wideSpacing,
    this.runSpacing = 12,
  });

  final List<Widget> children;
  final List<AdaptiveStep> steps;

  /// 窄窗（单列）纵向间距；宽窗多列时作为列间距（可被 [wideSpacing] 覆盖）。
  final double spacing;

  /// 多列形态下的列间距；null 时沿用 [spacing]。
  final double? wideSpacing;

  /// 换行时的行间距。
  final double runSpacing;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return AdaptiveBuilder(
      builder: (BuildContext context, AdaptiveMetrics metrics) {
        final int rawColumns = metrics.steppedColumns(steps);
        final int columns = rawColumns.clamp(1, children.length);
        final double gap = columns > 1 ? (wideSpacing ?? spacing) : spacing;
        final double width = metrics.contentWidth;
        final double itemWidth =
            math.max(0.0, (width - gap * (columns - 1)) / columns);
        return Wrap(
          spacing: gap,
          runSpacing: runSpacing,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// 原语二 AdaptiveGrid：列数 = floor((宽 + 间距) / (最小项宽 + 间距))。
///
/// 列数基于网格自身可用宽度（卡内宽度）计算，随内容宽度自动变列；子项不足列数
/// 时按实际数量均分（等同 CSS auto-fit）。[columns] 非空时显式指定列数
/// （如三列形态内卡片强制 2 列）。
class AdaptiveGrid extends StatelessWidget {
  const AdaptiveGrid({
    super.key,
    required this.children,
    this.minItemWidth = 170,
    this.spacing = 12,
    this.runSpacing = 14,
    this.maxColumns,
    this.columns,
  });

  final List<Widget> children;
  final double minItemWidth;
  final double spacing;
  final double runSpacing;
  final int? maxColumns;

  /// 显式列数（非空时覆盖按 [minItemWidth] 自动计算的列数）。
  final int? columns;

  @override
  Widget build(BuildContext context) {
    if (children.isEmpty) return const SizedBox.shrink();
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width =
            constraints.hasBoundedWidth ? constraints.maxWidth : 0.0;
        final int rawColumns = columns ??
            AdaptiveBreakpoints.columns(
              contentWidth: width,
              minItemWidth: minItemWidth,
              gap: spacing,
              maxColumns: maxColumns,
            );
        final int effectiveColumns = rawColumns.clamp(1, children.length);
        final double itemWidth = math.max(
          0.0,
          (width - spacing * (effectiveColumns - 1)) / effectiveColumns,
        );
        return Wrap(
          spacing: spacing,
          runSpacing: runSpacing,
          children: <Widget>[
            for (final Widget child in children)
              SizedBox(width: itemWidth, child: child),
          ],
        );
      },
    );
  }
}

/// 原语三 AdaptiveInline：窄窗纵向堆叠 ↔ 宽窗（≥ [breakpoint]）横向并排。
///
/// 宽窗时 leading 按 [leadingFactor] 压缩（下限 [leadingMinWidth]），
/// trailing 占据剩余宽度；中间可插入竖向分隔线 [wideDivider]。
/// 窄窗时按 leading → [stackedDivider] → trailing 纵向排列。
class AdaptiveInline extends StatelessWidget {
  const AdaptiveInline({
    super.key,
    required this.leading,
    required this.trailing,
    this.breakpoint = AdaptiveBreakpoints.md,
    this.leadingFactor = 0.32,
    this.leadingMinWidth = 280,
    this.gap = 14,
    this.stackedTopGap = 0,
    this.stackedDivider,
    this.wideDivider,
  });

  final Widget leading;
  final Widget trailing;

  /// 触发并排的内容宽度阈值（默认 MD = 1152，对应窗口 ≥ 1280）。
  final double breakpoint;

  /// 宽窗时 leading 占内容宽度的比例。
  final double leadingFactor;

  /// 宽窗时 leading 的最小宽度。
  final double leadingMinWidth;

  /// 宽窗并排时的水平间距。
  final double gap;

  /// 窄窗堆叠时 leading 上方的额外留白。
  final double stackedTopGap;

  /// 窄窗堆叠时的横向分隔线（可选）。
  final Widget? stackedDivider;

  /// 宽窗并排时的竖向分隔线（可选）。
  final Widget? wideDivider;

  @override
  Widget build(BuildContext context) {
    final AdaptiveMetrics? scoped = AdaptiveScope.maybeOf(context);
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double localWidth =
            constraints.hasBoundedWidth ? constraints.maxWidth : 0.0;
        // 形态判定按页面内容宽度（作用域优先）；leading 比例按本组件实际宽度压缩。
        final double pageWidth = scoped?.contentWidth ?? localWidth;
        if (pageWidth >= breakpoint) {
          final double maxLeading = localWidth * 0.6;
          final double leadingWidth = math.min(
            math.max(leadingMinWidth, localWidth * leadingFactor),
            maxLeading,
          );
          return Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: <Widget>[
              SizedBox(width: leadingWidth, child: leading),
              SizedBox(width: gap),
              ?wideDivider,
              if (wideDivider != null) SizedBox(width: gap),
              Expanded(child: trailing),
            ],
          );
        }
        return Padding(
          padding: EdgeInsets.only(top: stackedTopGap),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: <Widget>[
              leading,
              ?stackedDivider,
              trailing,
            ],
          ),
        );
      },
    );
  }
}
