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

  // ── HyperOS 角色常量（TeakColorScheme 唯一取值来源）──
  // 迁移自 winwin `theme/colors.dart` 的 `miuixLight*/miuixDark*` 镜像；
  // 与本文件 `hyperLightColors` / `hyperDarkColors` 的逐字段取值保持一致。

  static const Color hyperLightPrimary = acPink;
  static const Color hyperLightOnPrimary = Color(0xFFFFFFFF);
  static const Color hyperLightPrimaryContainer = Color(0xFFFFD9E3);
  static const Color hyperLightOnPrimaryContainer = Color(0xFF5A2735);
  static const Color hyperLightSecondary = Color(0xFF6F6F6F);
  static const Color hyperLightSecondaryContainer = Color(0xFFF0F0F0);
  static const Color hyperLightTertiary = Color(0xFF6F6F6F);
  static const Color hyperLightTertiaryContainer = Color(0xFFE8E8E8);
  static const Color hyperLightSurface = Color(0xFFFFFFFF);
  static const Color hyperLightSurfaceContainerLow = Color(0xFFF8F8F8);
  static const Color hyperLightSurfaceContainer = Color(0xFFFFFFFF);
  static const Color hyperLightSurfaceContainerHighest = Color(0xFFE8E8E8);
  static const Color hyperLightBackground = Color(0xFFF3F3F3);
  static const Color hyperLightOnSurface = Color(0xFF191919);
  static const Color hyperLightOnSurfaceVariant = Color(0xFF6F6F6F);
  static const Color hyperLightOutline = Color(0xFFD9D9D9);
  static const Color hyperLightOutlineVariant = Color(0xFFE0E0E0);
  static const Color hyperLightError = Color(0xFFE94634);
  static const Color hyperLightInverseSurface = Color(0xFF242424);
  static const Color hyperLightOnInverseSurface = Color(0xFFF2F2F2);

  static const Color hyperDarkPrimary = acPink;
  static const Color hyperDarkOnPrimary = Color(0xFFFFFFFF);
  static const Color hyperDarkPrimaryContainer = Color(0xFF7D2945);
  static const Color hyperDarkOnPrimaryContainer = Color(0xFFFFD9E2);
  static const Color hyperDarkSecondary = Color(0xFFA6A6A6);
  static const Color hyperDarkSecondaryContainer = Color(0xFF434343);
  static const Color hyperDarkTertiary = Color(0xFFA6A6A6);
  static const Color hyperDarkTertiaryContainer = Color(0xFF2D2D2D);
  static const Color hyperDarkSurface = Color(0xFF000000);
  static const Color hyperDarkSurfaceContainerLow = Color(0xFF121212);
  static const Color hyperDarkSurfaceContainer = Color(0xFF242424);
  static const Color hyperDarkSurfaceContainerHighest = Color(0xFF2D2D2D);
  static const Color hyperDarkBackground = Color(0xFF000000);
  static const Color hyperDarkOnSurface = Color(0xFFF2F2F2);
  static const Color hyperDarkOnSurfaceVariant = Color(0xFFA6A6A6);
  static const Color hyperDarkOutline = Color(0xFF404040);
  static const Color hyperDarkOutlineVariant = Color(0xFF393939);
  static const Color hyperDarkError = Color(0xFFF12522);
  static const Color hyperDarkInverseSurface = Color(0xFFF2F2F2);
  static const Color hyperDarkOnInverseSurface = Color(0xFF191919);

  /// 遮罩色（对话框 / 弹层 barrier）。
  static const Color scrim = Color(0xFF000000);

  /// HyperOS 浅色配色（与 bdFun `hyperLightColors` 逐字段一致）。
  static MiuixColors hyperLightColors(Color brand) => lightColorScheme().copy(
        primary: brand,
        onPrimary: hyperLightOnPrimary,
        primaryVariant: brand,
        onPrimaryVariant: hyperLightOnPrimaryContainer,
        secondaryVariant: brand,
        onSecondaryVariant: hyperLightOnPrimary,
        background: hyperLightBackground,
        onBackground: hyperLightOnSurface,
        onBackgroundVariant: hyperLightOnSurfaceVariant,
        surface: hyperLightBackground,
        onSurface: hyperLightOnSurface,
        surfaceVariant: const Color(0xFFECECEC),
        onSurfaceSecondary: hyperLightOnSurface.withValues(alpha: 0.8),
        onSurfaceVariantSummary: hyperLightOnSurfaceVariant,
        disabledOnSurface: hyperLightOnSurfaceVariant.withValues(alpha: 0.5),
        surfaceContainer: hyperLightSurfaceContainer,
        onSurfaceContainer: hyperLightOnSurface,
        onSurfaceContainerVariant: hyperLightOnSurfaceVariant,
        surfaceContainerHigh: hyperLightSurfaceContainerHighest,
        onSurfaceContainerHigh: hyperLightOnSurface,
        surfaceContainerHighest: hyperLightSurfaceContainerHighest,
        onSurfaceContainerHighest: hyperLightOnSurface,
        outline: hyperLightOutline,
        dividerLine: hyperLightOutlineVariant,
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
        background: hyperDarkBackground,
        onBackground: hyperDarkOnSurface,
        onBackgroundVariant: hyperDarkOnSurfaceVariant,
        surface: hyperDarkBackground,
        onSurface: hyperDarkOnSurface,
        surfaceVariant: const Color(0xFF333333),
        onSurfaceSecondary: hyperDarkOnSurface.withValues(alpha: 0.8),
        onSurfaceVariantSummary: hyperDarkOnSurfaceVariant,
        disabledOnSurface: hyperDarkOnSurfaceVariant.withValues(alpha: 0.5),
        surfaceContainer: hyperDarkSurfaceContainer,
        onSurfaceContainer: hyperDarkOnSurface,
        onSurfaceContainerVariant: hyperDarkOnSurfaceVariant,
        surfaceContainerHigh: hyperDarkSurfaceContainer,
        onSurfaceContainerHigh: hyperDarkOnSurface,
        surfaceContainerHighest: hyperDarkSurfaceContainerHighest,
        onSurfaceContainerHighest: hyperDarkOnSurface,
        outline: hyperDarkOutline,
        dividerLine: hyperDarkOutlineVariant,
      );
}
