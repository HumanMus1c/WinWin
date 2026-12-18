/// 应用壳层尺寸 Token（HyperOS 迁移阶段 2A）。
///
/// 宽屏侧栏与窄窗胶囊底栏共用；数值对齐 flutter_miuix 的
/// `MiuixGlassNavigationBarDefaults.height`（54）与 bdFun 的搜索键规格（48）。
abstract final class AppShellMetrics {
  /// 窗口布局形态总开关（2026-12-19 立：桌面单形态）。
  ///
  /// Windows 桌面不存在真实窄屏场景；早期为对标 BiliPai 移动端而保留的
  /// 窄屏形态（底部浮动导航栏 / 宽体页签 / 详情页单列 / 直播间上下堆叠）
  /// 统一停用：`false` 时全应用窗口布局恒走宽屏形态，窄屏分支代码与注释
  /// 原样保留、仅不再参与窗口宽度判定。需要恢复双形态时改回 `true`。
  static const bool compactFormEnabled = false;

  /// 宽屏断点（双形态开关开启时：≥ 此宽度启用侧边 `AppNavRail`，否则
  /// 底部浮动栏；当前单形态策略下恒走侧栏）。
  static const double railBreakpoint = 900;

  /// 侧栏总宽。
  static const double railWidth = 80;

  /// 侧栏导航项尺寸与间距。
  static const double railItemWidth = 64;
  static const double railItemHeight = 56;
  static const double railItemGap = 4;

  /// 侧栏顶部内距（搜索键上方留白，`AppNavRail` 同源消费）。
  static const double railTopPadding = 12;

  /// 侧栏底部内距（最后一项导航下方留白）。
  static const double railBottomPadding = 8;

  /// 单个导航项占位总高：项高 + 上下各一档 [railItemGap] 内距。
  static const double railItemBlockHeight = railItemHeight + railItemGap * 2;

  /// 最小窗口宽度（逻辑像素）。
  ///
  /// 单形态策略下窗口不允许窄于宽屏断点，保证侧栏 + 宽屏双栏/TAB 布局
  /// 始终有完整空间。
  static const double minWindowWidth = railBreakpoint;

  /// 侧栏完整显示所需的最小**内容**高度（不含窗口标题条）。
  ///
  /// 组成：顶部内距 + 搜索键 + 导航项占位 × 数量 + 底部内距。
  /// **随导航项数量线性增长**：未来自定义导航栏增删 TAB 后，窗口最小高度
  /// 经 `WindowStateController.minimumWindowSize` 重新计算即可自动适配，
  /// 不需要再手改最小窗口尺寸常量。
  static double railMinContentHeight(int destinationCount) =>
      railTopPadding +
      searchButtonSize +
      railItemBlockHeight * destinationCount +
      railBottomPadding;

  /// 窄窗胶囊底栏高度（阶段 2B）。
  static const double capsuleHeight = 54;

  /// 胶囊底栏距窗口底部的外边距（阶段 2B）。
  static const double capsuleBottomMargin = 16;

  /// 圆形玻璃搜索键直径。
  static const double searchButtonSize = 48;

  /// 胶囊内搜索动作与导航项间距（阶段 2B）。
  static const double searchActionSpacing = 8;
}
