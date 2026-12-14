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

  // Radius —— 阶段4C 起与 AppShapes.miuix 同一阶梯（6/12/14/16/23/32）：
  //   radiusXs → tiny(6)      radiusSm → tiny(6)
  //   radiusMd → small(12)    radiusLg → medium(14)
  //   radiusXl → extraLarge(23)   radiusFloating → floating(32)
  // 验收 `stage4c_os4_test.dart` 锁定两侧数值一致，防新代码引入阶梯外圆角。
  static const double radiusXs = 6;
  static const double radiusSm = 6;
  static const double radiusMd = 12;
  static const double radiusLg = 14;
  static const double radiusXl = 23;
  static const double radiusFloating = 32;
  static const double radiusFull = 100;

  // Card aspect ratio (BiliPai default: 4:3)
  static const double cardAspectRatio = 4 / 3;

  // Top bar height
  static const double topBarHeight = 52;

  /// Material `kToolbarHeight` 的对等常量（= 56.0，逐位一致）。
  /// B7-c6-1b 起以此取代 `material_ui` 的 `kToolbarHeight`，供播放器 / 详情页顶栏复用。
  static const double toolbarHeight = 56;

  // Bottom bar
  static const double bottomBarHeight = 60;
  static const double bottomBarRadius = 28;

  // Layout tokens (PiliPlus-compatible)
  static const double safeSpace = 12;
  static const double cardSpace = 8;
  static const double mdRadius = 12;
  static const double aspectRatio = 16 / 10;
}
