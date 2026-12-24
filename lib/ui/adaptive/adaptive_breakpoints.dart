import 'package:flutter/foundation.dart' show immutable;

/// 内容宽度档位（统一自适应布局逻辑的判定基准：页面可用内容宽度，而非窗口宽度）。
enum AdaptiveSizeClass { xs, sm, md, lg }

/// 断点阶梯的一档：内容宽 ≥ [minWidth] 时采用 [columns] 列。
@immutable
class AdaptiveStep {
  const AdaptiveStep({required this.minWidth, required this.columns});

  final double minWidth;
  final int columns;
}

/// 统一自适应断点 Token（单一真源）。
///
/// 数值与设计草稿 `profile_redesign_v5.html` 完全一致：
/// - XS  < 760        预留超窄形态
/// - SM  760 ~ 1151   900 最小窗：内容宽 772（900 − 80 侧栏 − 48 页边）
/// - MD  1152 ~ 1279  1280 标准窗：内容宽 1152（窗口 ≥ 1280 触发）
/// - LG  ≥ 1280       1440+ / 1920 最大化：内容宽 1312 / 1360
abstract final class AdaptiveBreakpoints {
  static const double xs = 0;
  static const double sm = 760;
  static const double md = 1152;
  static const double lg = 1280;

  static AdaptiveSizeClass sizeClassOf(double contentWidth) {
    if (contentWidth >= lg) return AdaptiveSizeClass.lg;
    if (contentWidth >= md) return AdaptiveSizeClass.md;
    if (contentWidth >= sm) return AdaptiveSizeClass.sm;
    return AdaptiveSizeClass.xs;
  }

  /// 自适应网格列数公式：floor((宽 + 间距) / (最小项宽 + 间距))，至少 1 列。
  static int columns({
    required double contentWidth,
    required double minItemWidth,
    double gap = 12,
    int? maxColumns,
  }) {
    if (contentWidth <= 0 || minItemWidth <= 0) return 1;
    final double safeGap = gap < 0 ? 0 : gap;
    var count = ((contentWidth + safeGap) / (minItemWidth + safeGap)).floor();
    if (count < 1) count = 1;
    if (maxColumns != null && count > maxColumns) count = maxColumns;
    return count;
  }

  /// 断点阶梯：返回满足 minWidth 的最大 columns；无匹配回退 1。
  static int steppedColumns(double contentWidth, List<AdaptiveStep> steps) {
    var columns = 1;
    for (final AdaptiveStep step in steps) {
      if (contentWidth >= step.minWidth) columns = step.columns;
    }
    return columns < 1 ? 1 : columns;
  }
}

/// 常用阶梯：一行 1 个 ↔ 一行 3 个（MD 起切换）。
const List<AdaptiveStep> kAdaptiveOneToThreeSteps = <AdaptiveStep>[
  AdaptiveStep(minWidth: AdaptiveBreakpoints.xs, columns: 1),
  AdaptiveStep(minWidth: AdaptiveBreakpoints.md, columns: 3),
];
