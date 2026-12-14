// 阶段1 补测·实机验收：Token 收口（真实窗口下的运行期取值与门控）。
//
// 锁定阶段1 的三条交付事实：
//   ① 应用侧 27 角色 Token 已切 HyperOS 取值（浅/深两套）；
//   ② 库级桥接颜色与 `TeakPalette` 同源（bdFun 移植）；
//   ③ 「高级材质」开关在真实树上真实生效：关闭后壳层不再创建 BackdropFilter。
//
// 运行：flutter test integration_test/acceptance/stage1_backfill_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/miuix_theme_bridge.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段1：HyperOS Token 取值 + 桥接同源 + 高级材质门控', (tester) async {
    final stopwatch = Stopwatch()..start();
    await bootRealApp(advancedMaterial: true);

    final shellReady = await pumpUntilFound<MainLayout>(
      tester,
      timeout: const Duration(seconds: 90),
    );
    expect(shellReady, isTrue, reason: '主壳层 90s 内未渲染');

    // ① 应用侧 Token（HyperOS 浅色）。
    final light = AppThemeHost.tokensFor(Brightness.light).colors;
    expect(light.background, const Color(0xFFF3F3F3));
    expect(light.surfaceContainer, const Color(0xFFFFFFFF));
    expect(light.surfaceContainerHighest, const Color(0xFFE8E8E8));
    expect(light.onSurface, const Color(0xFF191919));
    expect(light.onSurfaceVariant, const Color(0xFF6F6F6F));
    expect(light.outline, const Color(0xFFD9D9D9));
    expect(light.outlineVariant, const Color(0xFFE0E0E0));

    // ① 应用侧 Token（HyperOS 深色：纯黑页底 / #242424 卡片 / #2D2D2D 最高容器）。
    final dark = AppThemeHost.tokensFor(Brightness.dark).colors;
    expect(dark.background, const Color(0xFF000000));
    expect(dark.surfaceContainer, const Color(0xFF242424));
    expect(dark.surfaceContainerHighest, const Color(0xFF2D2D2D));
    expect(dark.onSurface, const Color(0xFFF2F2F2));
    expect(dark.outline, const Color(0xFF404040));
    expect(dark.outlineVariant, const Color(0xFF393939));

    // ② 库级桥接与 teak_ui 同源。
    final bridge = miuixBridgeLightColors();
    final teak = TeakPalette.hyperLightColors(TeakPalette.acPink);
    expect(bridge.primary, teak.primary);
    expect(bridge.background, teak.background);
    expect(bridge.surfaceContainer, teak.surfaceContainer);
    expect(bridge.outline, teak.outline);

    // ③ 高级材质关闭：壳层玻璃回退为平面，不再有 BackdropFilter。
    await pumpUntilFound<AppNavRail>(tester, timeout: const Duration(seconds: 20));
    final railBackdrop = find.descendant(
      of: find.byType(AppNavRail),
      matching: find.byType(BackdropFilter),
    );
    expect(railBackdrop, findsWidgets, reason: '高级材质开启时侧栏应有毛玻璃层');

    AppMaterialNotifier.setAdvanced(false);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.descendant(
        of: find.byType(AppNavRail),
        matching: find.byType(BackdropFilter),
      ),
      findsNothing,
      reason: '高级材质关闭后侧栏不应再创建 BackdropFilter',
    );

    AppMaterialNotifier.setAdvanced(true);
    await tester.pump(const Duration(milliseconds: 200));
    expect(
      find.descendant(
        of: find.byType(AppNavRail),
        matching: find.byType(BackdropFilter),
      ),
      findsWidgets,
      reason: '高级材质重新开启后毛玻璃未恢复',
    );

    expect(tester.takeException(), isNull, reason: '门控切换出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage1 backfill PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
