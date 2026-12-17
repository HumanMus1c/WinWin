import 'package:flutter/widgets.dart';

import 'teak_palette.dart';

/// Teak 调色板（取代 Material `ColorScheme` 的读取面）。
///
/// 字段名与 `ColorScheme` 一一对齐，便于纯机械迁移：
/// `Theme.of(context).colorScheme.X` → `TeakTheme.of(context).colors.X`。
///
/// 取值全部来自 [TeakPalette] 的 HyperOS 角色常量：
/// - `surface` = 页面底色（与 `MiuixColors.surface` 同义）；
/// - 卡片 / 面板白面一律用 `surfaceContainer`。
@immutable
class TeakColorScheme {
  const TeakColorScheme({
    required this.primary,
    required this.onPrimary,
    required this.primaryContainer,
    required this.onPrimaryContainer,
    required this.secondary,
    required this.secondaryContainer,
    required this.onSecondaryContainer,
    required this.tertiary,
    required this.tertiaryContainer,
    required this.surface,
    required this.surfaceContainerLow,
    required this.surfaceContainer,
    required this.surfaceContainerHigh,
    required this.surfaceContainerHighest,
    required this.onSurface,
    required this.onSurfaceVariant,
    required this.outline,
    required this.outlineVariant,
    required this.background,
    required this.onBackground,
    required this.error,
    required this.onError,
    required this.inverseSurface,
    required this.onInverseSurface,
    required this.scrim,
  });

  final Color primary;
  final Color onPrimary;
  final Color primaryContainer;
  final Color onPrimaryContainer;
  final Color secondary;
  final Color secondaryContainer;
  final Color onSecondaryContainer;
  final Color tertiary;
  final Color tertiaryContainer;
  final Color surface;
  final Color surfaceContainerLow;
  final Color surfaceContainer;
  final Color surfaceContainerHigh;
  final Color surfaceContainerHighest;
  final Color onSurface;
  final Color onSurfaceVariant;
  final Color outline;
  final Color outlineVariant;
  final Color background;
  final Color onBackground;
  final Color error;
  final Color onError;

  /// 反色面（亮色主题用深卡、暗色主题用亮卡；Toast 等反色卡使用）。
  final Color inverseSurface;

  /// 反色面上的内容色。
  final Color onInverseSurface;

  /// 遮罩色（对话框 / 弹层 barrier）。
  final Color scrim;

  static const TeakColorScheme light = TeakColorScheme(
    primary: TeakPalette.hyperLightPrimary,
    onPrimary: TeakPalette.hyperLightOnPrimary,
    primaryContainer: TeakPalette.hyperLightPrimaryContainer,
    onPrimaryContainer: TeakPalette.hyperLightOnPrimaryContainer,
    secondary: TeakPalette.hyperLightSecondary,
    secondaryContainer: TeakPalette.hyperLightSecondaryContainer,
    // HyperOS 中性：选中容器上的可读前景
    onSecondaryContainer: TeakPalette.hyperLightOnSurface,
    tertiary: TeakPalette.hyperLightTertiary,
    tertiaryContainer: TeakPalette.hyperLightTertiaryContainer,
    surface: TeakPalette.hyperLightBackground,
    surfaceContainerLow: TeakPalette.hyperLightSurfaceContainerLow,
    surfaceContainer: TeakPalette.hyperLightSurfaceContainer,
    surfaceContainerHigh: TeakPalette.hyperLightSurfaceContainerHighest,
    surfaceContainerHighest: TeakPalette.hyperLightSurfaceContainerHighest,
    onSurface: TeakPalette.hyperLightOnSurface,
    onSurfaceVariant: TeakPalette.hyperLightOnSurfaceVariant,
    outline: TeakPalette.hyperLightOutline,
    outlineVariant: TeakPalette.hyperLightOutlineVariant,
    background: TeakPalette.hyperLightBackground,
    onBackground: TeakPalette.hyperLightOnSurface,
    error: TeakPalette.hyperLightError,
    onError: TeakPalette.hyperLightOnPrimary,
    inverseSurface: TeakPalette.hyperLightInverseSurface,
    onInverseSurface: TeakPalette.hyperLightOnInverseSurface,
    scrim: TeakPalette.scrim,
  );

  static const TeakColorScheme dark = TeakColorScheme(
    primary: TeakPalette.hyperDarkPrimary,
    onPrimary: TeakPalette.hyperDarkOnPrimary,
    primaryContainer: TeakPalette.hyperDarkPrimaryContainer,
    onPrimaryContainer: TeakPalette.hyperDarkOnPrimaryContainer,
    secondary: TeakPalette.hyperDarkSecondary,
    secondaryContainer: TeakPalette.hyperDarkSecondaryContainer,
    // HyperOS 中性：选中容器上的可读前景
    onSecondaryContainer: TeakPalette.hyperDarkOnSurface,
    tertiary: TeakPalette.hyperDarkTertiary,
    tertiaryContainer: TeakPalette.hyperDarkTertiaryContainer,
    surface: TeakPalette.hyperDarkBackground,
    surfaceContainerLow: TeakPalette.hyperDarkSurfaceContainerLow,
    surfaceContainer: TeakPalette.hyperDarkSurfaceContainer,
    surfaceContainerHigh: TeakPalette.hyperDarkSurfaceContainer,
    surfaceContainerHighest: TeakPalette.hyperDarkSurfaceContainerHighest,
    onSurface: TeakPalette.hyperDarkOnSurface,
    onSurfaceVariant: TeakPalette.hyperDarkOnSurfaceVariant,
    outline: TeakPalette.hyperDarkOutline,
    outlineVariant: TeakPalette.hyperDarkOutlineVariant,
    background: TeakPalette.hyperDarkBackground,
    onBackground: TeakPalette.hyperDarkOnSurface,
    error: TeakPalette.hyperDarkError,
    onError: TeakPalette.hyperDarkOnPrimary,
    inverseSurface: TeakPalette.hyperDarkInverseSurface,
    onInverseSurface: TeakPalette.hyperDarkOnInverseSurface,
    scrim: TeakPalette.scrim,
  );

  /// 纯黑主题的深色变体：HyperOS 深色已恒为纯黑背景，故与 [dark] 同源。
  static const TeakColorScheme darkPureBlack = dark;

  /// 按明暗取调色板。
  static TeakColorScheme forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// Teak 主题 Token（明暗 + 调色板 + 统一墨色）。
@immutable
class TeakTokens {
  const TeakTokens({
    required this.brightness,
    required this.colors,
  });

  /// 当前明暗。
  final Brightness brightness;

  /// 调色板。
  final TeakColorScheme colors;

  /// 统一墨色：正文 / 标题共用（字号、字重由调用点或字号 Token 提供）。
  TextStyle get ink => TextStyle(
        color: colors.onSurface,
        decoration: TextDecoration.none,
        decorationColor: colors.onSurface,
      );

  /// 是否深色。
  bool get isDark => brightness == Brightness.dark;

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is TeakTokens &&
          other.brightness == brightness &&
          identical(other.colors, colors);

  @override
  int get hashCode => Object.hash(brightness, colors);
}

/// Teak 主题宿主：把 [TeakTokens] 注入整树（挂载于 Navigator 之上）。
///
/// 形状 / 外壳 / 字距为静态单例，不经 InheritedWidget；
/// 仅明暗、调色板与墨色走本宿主。
class TeakTheme extends InheritedWidget {
  const TeakTheme({super.key, required this.tokens, required super.child});

  final TeakTokens tokens;

  /// 按明暗构造一套 Token。
  static TeakTokens tokensFor(Brightness brightness, {bool pureBlack = false}) =>
      TeakTokens(
        brightness: brightness,
        colors: (brightness == Brightness.dark && pureBlack)
            ? TeakColorScheme.darkPureBlack
            : TeakColorScheme.forBrightness(brightness),
      );

  /// 取当前 Token；未挂宿主时按平台亮度回退（防测试/未包裹子树崩溃）。
  static TeakTokens of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<TeakTheme>()?.tokens ??
      tokensFor(MediaQuery.platformBrightnessOf(context));

  @override
  bool updateShouldNotify(TeakTheme oldWidget) => oldWidget.tokens != tokens;
}
