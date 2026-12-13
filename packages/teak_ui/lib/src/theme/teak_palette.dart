import 'dart:ui' show Color;

import 'package:flutter_miuix/miuix.dart';

import 'teak_style.dart';

/// bdFun 品牌色与 HyperOS 调色板，不持有设置或进程状态。
///
/// 移植自 bdFun `BdFunPalette.kt`：品牌色随风格切换（经典=Hyper 蓝，
/// 其余=B 站粉），明暗两套 27 角色映射到 flutter_miuix 的 [MiuixColors]。
abstract final class TeakPalette {
  static const Color acPink = Color(0xFFFB7299);
  static const Color acPinkDeep = Color(0xFFE45C82);
  static const Color hyperBlue = Color(0xFF3482FF);
  static const Color hyperBlueDeep = Color(0xFF1D63D8);

  static Color brand(TeakStyle style) =>
      style == TeakStyle.classic ? hyperBlue : acPink;

  static Color brandDeep(TeakStyle style) =>
      style == TeakStyle.classic ? hyperBlueDeep : acPinkDeep;

  static Color pageBackground({required bool dark}) =>
      dark ? const Color(0xFF000000) : const Color(0xFFF3F3F3);

  /// HyperOS 浅色配色（与 bdFun `hyperLightColors` 逐字段一致）。
  static MiuixColors hyperLightColors(Color brand) => lightColorScheme().copy(
        primary: brand,
        onPrimary: const Color(0xFFFFFFFF),
        primaryVariant: brand,
        onPrimaryVariant: const Color(0xFF5A2735),
        secondaryVariant: brand,
        onSecondaryVariant: const Color(0xFFFFFFFF),
        background: const Color(0xFFF3F3F3),
        onBackground: const Color(0xFF191919),
        onBackgroundVariant: const Color(0xFF6F6F6F),
        surface: const Color(0xFFF3F3F3),
        onSurface: const Color(0xFF191919),
        surfaceVariant: const Color(0xFFECECEC),
        onSurfaceSecondary: const Color(0xFF191919).withValues(alpha: 0.8),
        onSurfaceVariantSummary: const Color(0xFF6F6F6F),
        disabledOnSurface: const Color(0xFF6F6F6F).withValues(alpha: 0.5),
        surfaceContainer: const Color(0xFFFFFFFF),
        onSurfaceContainer: const Color(0xFF191919),
        onSurfaceContainerVariant: const Color(0xFF6F6F6F),
        surfaceContainerHigh: const Color(0xFFE8E8E8),
        onSurfaceContainerHigh: const Color(0xFF191919),
        surfaceContainerHighest: const Color(0xFFE8E8E8),
        onSurfaceContainerHighest: const Color(0xFF191919),
        outline: const Color(0xFFD9D9D9),
        dividerLine: const Color(0xFFE0E0E0),
      );

  /// HyperOS 深色配色（与 bdFun `hyperDarkColors` 逐字段一致）。
  static MiuixColors hyperDarkColors(Color brand, Color brandDeep) =>
      darkColorScheme().copy(
        primary: brand,
        onPrimary: const Color(0xFFFFFFFF),
        primaryVariant: brandDeep,
        onPrimaryVariant: const Color(0xFFFFD9E3),
        secondaryVariant: brandDeep,
        onSecondaryVariant: const Color(0xFFFFFFFF),
        background: const Color(0xFF000000),
        onBackground: const Color(0xFFF2F2F2),
        onBackgroundVariant: const Color(0xFFA6A6A6),
        surface: const Color(0xFF000000),
        onSurface: const Color(0xFFF2F2F2),
        surfaceVariant: const Color(0xFF333333),
        onSurfaceSecondary: const Color(0xFFF2F2F2).withValues(alpha: 0.8),
        onSurfaceVariantSummary: const Color(0xFFA6A6A6),
        disabledOnSurface: const Color(0xFFA6A6A6).withValues(alpha: 0.5),
        surfaceContainer: const Color(0xFF242424),
        onSurfaceContainer: const Color(0xFFF2F2F2),
        onSurfaceContainerVariant: const Color(0xFFA6A6A6),
        surfaceContainerHigh: const Color(0xFF242424),
        onSurfaceContainerHigh: const Color(0xFFF2F2F2),
        surfaceContainerHighest: const Color(0xFF2D2D2D),
        onSurfaceContainerHighest: const Color(0xFFF2F2F2),
        outline: const Color(0xFF404040),
        dividerLine: const Color(0xFF393939),
      );
}
