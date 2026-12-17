import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart' show TeakPalette;
import 'package:winwin/core/shell/app_theme_host.dart';

/// AppPalette 一致性回归（MD3 库级退役 B2 起）。
///
/// 防漂移点：AppPalette 是 `colorScheme` 的取代面，取值必须与
/// `TeakPalette` 的 HyperOS 角色常量（`hyperLight*` / `hyperDark*`）
/// 完全一致——否则逐处迁移会引入不可见的配色漂移。
void main() {
  test('AppPalette 浅色取值与项目调色板常量一致', () {
    const p = AppPalette.light;
    expect(p.primary, TeakPalette.hyperLightPrimary);
    expect(p.onPrimary, TeakPalette.hyperLightOnPrimary);
    expect(p.primaryContainer, TeakPalette.hyperLightPrimaryContainer);
    expect(p.secondary, TeakPalette.hyperLightSecondary);
    expect(p.secondaryContainer, TeakPalette.hyperLightSecondaryContainer);
    expect(p.tertiary, TeakPalette.hyperLightTertiary);
    expect(p.tertiaryContainer, TeakPalette.hyperLightTertiaryContainer);
    // 阶段3F：`surface` 与背景同义（页面底色），卡片面走 `surfaceContainer`。
    expect(p.surface, TeakPalette.hyperLightBackground);
    expect(p.surface, p.background);
    expect(p.surfaceContainer, TeakPalette.hyperLightSurfaceContainer);
    expect(p.surfaceContainerHighest, TeakPalette.hyperLightSurfaceContainerHighest);
    expect(p.onSurface, TeakPalette.hyperLightOnSurface);
    expect(p.onSurfaceVariant, TeakPalette.hyperLightOnSurfaceVariant);
    expect(p.outline, TeakPalette.hyperLightOutline);
    expect(p.outlineVariant, TeakPalette.hyperLightOutlineVariant);
    expect(p.background, TeakPalette.hyperLightBackground);
    expect(p.onBackground, TeakPalette.hyperLightOnSurface);
    expect(p.error, TeakPalette.hyperLightError);
  });

  test('AppPalette 深色取值与项目调色板常量一致', () {
    const p = AppPalette.dark;
    expect(p.primary, TeakPalette.hyperDarkPrimary);
    expect(p.onPrimary, TeakPalette.hyperDarkOnPrimary);
    expect(p.primaryContainer, TeakPalette.hyperDarkPrimaryContainer);
    expect(p.secondary, TeakPalette.hyperDarkSecondary);
    expect(p.secondaryContainer, TeakPalette.hyperDarkSecondaryContainer);
    expect(p.tertiary, TeakPalette.hyperDarkTertiary);
    expect(p.tertiaryContainer, TeakPalette.hyperDarkTertiaryContainer);
    // 阶段3F：深色 `surface` 与背景同义（纯黑）。
    expect(p.surface, TeakPalette.hyperDarkBackground);
    expect(p.surface, p.background);
    expect(p.surfaceContainer, TeakPalette.hyperDarkSurfaceContainer);
    expect(p.surfaceContainerHighest, TeakPalette.hyperDarkSurfaceContainerHighest);
    expect(p.onSurface, TeakPalette.hyperDarkOnSurface);
    expect(p.onSurfaceVariant, TeakPalette.hyperDarkOnSurfaceVariant);
    expect(p.outline, TeakPalette.hyperDarkOutline);
    expect(p.outlineVariant, TeakPalette.hyperDarkOutlineVariant);
    expect(p.background, TeakPalette.hyperDarkBackground);
    expect(p.onBackground, TeakPalette.hyperDarkOnSurface);
    expect(p.error, TeakPalette.hyperDarkError);
  });

  test('AppPalette 基线字段已收口为 HyperOS 中性色', () {
    // 阶段1 Token 收口：M3 基线残留清零，此处显式钉住防静默漂移
    // （Toast 反色卡取 inverseSurface/onInverseSurface）。
    const p = AppPalette.light;
    expect(p.onSecondaryContainer, const Color(0xFF191919));
    expect(p.surfaceContainerLow, const Color(0xFFF8F8F8));
    expect(p.onError, TeakPalette.hyperLightOnPrimary);
    expect(p.inverseSurface, const Color(0xFF242424));
    expect(p.onInverseSurface, const Color(0xFFF2F2F2));
    expect(p.scrim, const Color(0xFF000000));

    const d = AppPalette.dark;
    expect(d.onSecondaryContainer, const Color(0xFFF2F2F2));
    expect(d.surfaceContainerLow, const Color(0xFF121212));
    expect(d.onError, TeakPalette.hyperDarkOnPrimary);
    expect(d.inverseSurface, const Color(0xFFF2F2F2));
    expect(d.onInverseSurface, const Color(0xFF191919));
    expect(d.scrim, const Color(0xFF000000));
  });

  test('AppThemeHost 按明暗装配对应单例（Token 通道口径）', () {
    final light = AppThemeHost.tokensFor(Brightness.light);
    expect(light.isDark, isFalse);
    expect(identical(light.colors, AppPalette.light), isTrue);
    expect(light.shapes, isNotNull);

    final dark = AppThemeHost.tokensFor(Brightness.dark);
    expect(dark.isDark, isTrue);
    expect(identical(dark.colors, AppPalette.dark), isTrue);
  });
}
