/// 统一自适应布局抽象层（Adaptive Layout Layer）。
///
/// 以页面「内容宽度」为判定基准（非窗口宽度），提供断点 Token 与三个布局原语：
/// - [AdaptiveBreakpoints]：XS < 760 / SM 760–1151 / MD 1152–1279 / LG ≥ 1280
/// - [AdaptiveStack]：一行 1 个 ↔ 一行 N 个（默认 1 ↔ 3，MD 起切换）
/// - [AdaptiveGrid]：按最小项宽自动算列数（floor((宽 + 间距) / (最小项宽 + 间距))）
/// - [AdaptiveInline]：窄窗纵向堆叠 ↔ 宽窗横向并排（可压缩 leading 比例）
///
/// 后续页面统一经本层获取形态，不再各写 LayoutBuilder 魔法数字。
library;

export 'adaptive_breakpoints.dart';
export 'adaptive_layout.dart';
