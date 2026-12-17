import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart' show TeakPalette;

/// 应用调色板（取代 Material `ColorScheme` 的读取面）。
///
/// 字段名与 `ColorScheme` **一一对齐**，便于迁移期做纯机械替换：
/// `Theme.of(context).colorScheme.X` → `AppThemeHost.of(context).colors.X`。
///
/// 取值**全部来自 `TeakPalette` 的 HyperOS 角色常量**
/// （`hyperLight*` / `hyperDark*`，与过渡期 ThemeData 的 ColorScheme 同源）
/// → 迁移零视觉漂移。
@immutable
class AppPalette {
  const AppPalette({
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

  /// 遮罩色（对话框/弹层 barrier）。
  final Color scrim;

  static const AppPalette light = AppPalette(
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
    // 阶段3F 语义统一：`surface` = **页面底色**（与 MiuixColors.surface 同义）；
    // 卡片/面板白面一律用 `surfaceContainer`。
    surface: TeakPalette.hyperLightBackground,
    // HyperOS 派生：页底与白卡之间的低层级容器
    surfaceContainerLow: TeakPalette.hyperLightSurfaceContainerLow,
    surfaceContainer: TeakPalette.hyperLightSurfaceContainer,
    // HyperOS surfaceContainerHigh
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
    // HyperOS 反色卡（Toast）：亮色主题用深卡
    inverseSurface: TeakPalette.hyperLightInverseSurface,
    onInverseSurface: TeakPalette.hyperLightOnInverseSurface,
    scrim: TeakPalette.scrim,
  );

  static const AppPalette dark = AppPalette(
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
    // 阶段3F 语义统一：`surface` = 页面底色（深色为纯黑），卡片用 surfaceContainer。
    surface: TeakPalette.hyperDarkBackground,
    // HyperOS 派生：纯黑页底与 #242424 卡片之间的低层级容器
    surfaceContainerLow: TeakPalette.hyperDarkSurfaceContainerLow,
    surfaceContainer: TeakPalette.hyperDarkSurfaceContainer,
    // HyperOS surfaceContainerHigh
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
    // HyperOS 反色卡（Toast）：深色主题用亮卡
    inverseSurface: TeakPalette.hyperDarkInverseSurface,
    onInverseSurface: TeakPalette.hyperDarkOnInverseSurface,
    scrim: TeakPalette.scrim,
  );

  /// 纯黑主题的深色变体：HyperOS 深色已恒为纯黑背景，故与 [dark] 同源。
  static const AppPalette darkPureBlack = dark;

  /// 按明暗取调色板（静态单例，供 [AppTokens] 直接引用）。
  static AppPalette forBrightness(Brightness brightness) =>
      brightness == Brightness.dark ? dark : light;
}

/// 应用主题取用通道（MD3 库级退役的"主题宿主"替身）。
///
/// 取代 `Theme.of(context).colorScheme` 通道：明暗、配色（[AppPalette]）与
/// 文本样式面由 [AppThemeHost] 供给；形状 / 外壳 / 字距为**静态单例**，
/// 直接读取 `AppShapes.miuix` / `AppChrome.miuix` / `AppTypography.miuix`，
/// 不再进入 InheritedWidget。
@immutable
class AppTokens {
  const AppTokens({
    required this.brightness,
    required this.colors,
  });

  /// 当前明暗（来源：ThemeNotifier 解析后的最终态）。
  final Brightness brightness;

  /// 项目调色板（取代 `colorScheme`）。
  final AppPalette colors;

  /// 统一墨色：正文 / 标题共用（字号、字重由调用点或 `AppFontSizes` 提供）。
  ///
  /// 原文本样式槽位实际只携带 `onSurface` 墨色与 decoration，
  /// 已收敛为单一 getter，避免消费点误以为槽位带字号。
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
      other is AppTokens &&
          other.brightness == brightness &&
          identical(other.colors, colors);

  @override
  int get hashCode => Object.hash(brightness, colors);
}

/// 主题宿主：把 [AppTokens] 注入整树（挂载于 Navigator 之上，覆盖全部路由）。
class AppThemeHost extends InheritedWidget {
  const AppThemeHost({super.key, required this.tokens, required super.child});

  final AppTokens tokens;

  /// 按明暗构造一套 Token（调色板取项目常量，Token 数据零改动）。
  static AppTokens tokensFor(Brightness brightness, {bool pureBlack = false}) =>
      AppTokens(
        brightness: brightness,
        colors: (brightness == Brightness.dark && pureBlack)
            ? AppPalette.darkPureBlack
            : AppPalette.forBrightness(brightness),
      );

  /// 取当前 Token；未挂宿主时按平台亮度回退（防测试/未包裹子树崩溃）。
  static AppTokens of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<AppThemeHost>()?.tokens ??
      tokensFor(MediaQuery.platformBrightnessOf(context));

  @override
  bool updateShouldNotify(AppThemeHost oldWidget) =>
      oldWidget.tokens != tokens;
}
