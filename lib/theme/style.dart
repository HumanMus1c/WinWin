/// Design tokens — ported from BiliPai's BiliDesign object.
/// iOS-inspired spacing, radius values.
class Style {
  // Spacing
  static const double xs = 4;
  static const double sm = 8;
  static const double md = 12;
  static const double lg = 16;
  static const double xl = 24;
  static const double xxl = 32;

  // Radius —— 阶段4D 起统一由 `AppShapes.miuix`（6/12/14/16/23/32）提供：
  // 旧圆角常量（Xs/Sm/Md/Lg/Xl/Floating/Full）已全部迁移到
  // `AppShapes.miuix.*.x`，此处不再保留副本，避免双源漂移。

  // Card aspect ratio (BiliPai default: 4:3)
  static const double cardAspectRatio = 4 / 3;

  // Top bar height
  static const double topBarHeight = 52;

  /// Material `kToolbarHeight` 的对等常量（= 56.0，逐位一致）。
  /// B7-c6-1b 起以此取代 `material_ui` 的 `kToolbarHeight`，供播放器 / 详情页顶栏复用。
  static const double toolbarHeight = 56;

  // Bottom bar
  static const double bottomBarHeight = 60;

  // Layout tokens (PiliPlus-compatible)
  static const double safeSpace = 12;
  static const double cardSpace = 8;
  static const double aspectRatio = 16 / 10;
}
