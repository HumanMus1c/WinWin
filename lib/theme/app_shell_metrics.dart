/// 应用壳层尺寸 Token（HyperOS 迁移阶段 2A）。
///
/// 宽屏侧栏与窄窗胶囊底栏共用；数值对齐 flutter_miuix 的
/// `MiuixGlassNavigationBarDefaults.height`（54）与 bdFun 的搜索键规格（48）。
abstract final class AppShellMetrics {
  /// 宽屏断点（≥ 此宽度启用侧边 [AppNavRail]，否则底部浮动栏）。
  static const double railBreakpoint = 900;

  /// 侧栏总宽。
  static const double railWidth = 80;

  /// 侧栏导航项尺寸与间距。
  static const double railItemWidth = 64;
  static const double railItemHeight = 56;
  static const double railItemGap = 4;

  /// 窄窗胶囊底栏高度（阶段 2B）。
  static const double capsuleHeight = 54;

  /// 胶囊底栏距窗口底部的外边距（阶段 2B）。
  static const double capsuleBottomMargin = 16;

  /// 圆形玻璃搜索键直径。
  static const double searchButtonSize = 48;

  /// 胶囊内搜索动作与导航项间距（阶段 2B）。
  static const double searchActionSpacing = 8;
}
