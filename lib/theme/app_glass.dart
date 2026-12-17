import 'package:flutter/widgets.dart';

/// 玻璃/毛玻璃材质 Token 的单一来源（HyperOS 迁移阶段 1 收口）。
///
/// 数值沿用迁移前各组件内的硬编码，本阶段只做集中，不改变现有观感；
/// 阶段 2 壳层改造时再按 bdFun 规范统一定值。
/// 关闭「高级材质」时，组件统一回退为半透明平面（不跑 BackdropFilter）。
abstract final class AppGlassTokens {
  /// 浮层（Toast / 弹层 / 面板）半透明底不透明度。
  static const double surfaceAlpha = 0.85;

  /// 顶部合并栏半透明底不透明度。
  static const double topBarSurfaceAlpha = 0.72;

  /// 悬浮控件玻璃底不透明度（深浅分档）。
  static const double floatingSurfaceAlphaLight = 0.72;
  static const double floatingSurfaceAlphaDark = 0.55;

  /// 浮层毛玻璃默认模糊半径。
  static const double panelBlurSigma = 16;

  /// 顶部合并栏模糊半径。
  static const double topBarBlurSigma = 20;

  /// 浮层面板默认圆角。
  static const double panelRadius = 12;

  /// 浮层毛玻璃默认中性底色。
  static const Color frostedSurfaceLight = Color(0xFFEAEAEA);
  static const Color frostedSurfaceDark = Color(0xFF262626);

  /// 浮层 1px 描边（压在已混合底色上，需要更高 alpha）。
  static const Color outlineLight = Color(0x1F000000); // black 12%
  static const Color outlineDark = Color(0x2EFFFFFF); // white 18%

  /// 面板内分隔线。
  static const Color panelDividerLight = Color(0x14000000); // black 8%
  static const Color panelDividerDark = Color(0x1AFFFFFF); // white 10%

  /// 深色顶栏浅描边不透明度（0 = 不画）。
  static const double darkRimAlpha = 0.26;

  /// 媒体上层玻璃胶囊（播放器控件）。
  static const Color mediaGlassBackground = Color(0x59000000); // black 35%
  static const Color mediaGlassBorder = Color(0x26FFFFFF); // white 15%
  static const Color mediaGlassHover = Color(0x38FFFFFF); // white 22%
  static const Color mediaControlHover = Color(0x24FFFFFF); // white 14%

  /// 高对比度字形阴影（四向锐利微距，防止浅底吞没）。
  static const List<Shadow> glyphShadows = [
    Shadow(offset: Offset(0, 1.0), blurRadius: 3.0, color: Color(0xCC000000)),
    Shadow(offset: Offset(0, -0.5), blurRadius: 2.0, color: Color(0x99000000)),
    Shadow(offset: Offset(1.0, 0), blurRadius: 2.0, color: Color(0x80000000)),
    Shadow(offset: Offset(-1.0, 0), blurRadius: 2.0, color: Color(0x80000000)),
  ];

  /// 强调型字形阴影（大尺寸反馈图标 / 重点提示）。
  static const List<Shadow> boldGlyphShadows = [
    Shadow(offset: Offset(0, 1.5), blurRadius: 4.0, color: Color(0xE6000000)),
    Shadow(offset: Offset(0, -1.0), blurRadius: 3.0, color: Color(0xB3000000)),
    Shadow(offset: Offset(1.5, 0), blurRadius: 3.0, color: Color(0x99000000)),
    Shadow(offset: Offset(-1.5, 0), blurRadius: 3.0, color: Color(0x99000000)),
  ];

  /// 浮层面板的 4px 下投影。
  static BoxShadow panelShadow({required bool isDark}) => BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: isDark ? 0.35 : 0.15),
        blurRadius: 16,
        offset: const Offset(0, 4),
      );

  /// 合并栏「常态悬浮」投影（浅色 / 深色分档）。
  static BoxShadow floatingShadow({required bool isDark}) => BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: isDark ? 0.85 : 0.26),
        blurRadius: isDark ? 24 : 20,
        spreadRadius: isDark ? 2 : 0,
        offset: Offset.zero,
      );

  /// 合并栏「抬起」投影（首页搜索态用）。
  static BoxShadow raisedShadow({required bool isDark}) => BoxShadow(
        color: const Color(0xFF000000).withValues(alpha: isDark ? 0.95 : 0.38),
        blurRadius: isDark ? 28 : 26,
        spreadRadius: isDark ? 3 : 1,
        offset: Offset.zero,
      );
}
