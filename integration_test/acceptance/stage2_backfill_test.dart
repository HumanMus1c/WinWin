// 阶段2 补测·实机验收：双形态壳层 + Ctrl+K + 高级材质门控。
//
// 覆盖 2A/2B/2C/2D 在真实窗口下的可验证事实：
//   ① 宽屏（≥900）→ AppNavRail + 48dp 玻璃搜索键；
//   ② 侧栏搜索键 → SearchPage（统一入口）；
//   ③ 窄窗（<900）→ 54dp 玻璃胶囊底栏（MiuixGlassNavigationBar）；
//   ④ Ctrl+K 全局快捷键 → SearchPage；Esc 两次关闭（先取消聚焦再返回）；
//   ⑤ 高级材质关闭 → 底栏回退 MiuixFloatingNavigationBar（无玻璃）。
//
// 说明：窄窗形态用 `tester.view` 覆盖逻辑尺寸驱动（真实 GPU/窗口不变），
// 不依赖 window_manager，避免与集成测试宿主争抢窗口控制权。
//
// 运行：flutter test integration_test/acceptance/stage2_backfill_test.dart -d windows
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart'
    show MiuixFloatingNavigationBar, MiuixGlassIconButton, MiuixGlassNavigationBar;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/pages/search/search_page.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/app_shell_metrics.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段2：宽侧栏/窄胶囊 + Ctrl+K + 高级材质回退', (tester) async {
    final stopwatch = Stopwatch()..start();
    await bootRealApp(advancedMaterial: true);

    final shellReady = await pumpUntilFound<MainLayout>(
      tester,
      timeout: const Duration(seconds: 90),
    );
    expect(shellReady, isTrue, reason: '主壳层 90s 内未渲染');

    // ① 宽屏形态：真实窗口默认 1280 宽 → 侧栏 + 48dp 玻璃搜索键。
    final railReady = await pumpUntilFound<AppNavRail>(
      tester,
      timeout: const Duration(seconds: 20),
    );
    expect(railReady, isTrue, reason: '宽屏未渲染 AppNavRail');
    final railSearch = find.descendant(
      of: find.byType(AppNavRail),
      matching: find.byType(MiuixGlassIconButton),
    );
    expect(railSearch, findsOneWidget, reason: '侧栏缺少玻璃搜索键');
    expect(
      tester.widget<MiuixGlassIconButton>(railSearch).size,
      AppShellMetrics.searchButtonSize,
      reason: '侧栏搜索键尺寸未取 AppShellMetrics',
    );

    // ② 侧栏搜索键 → SearchPage。
    await tester.tap(railSearch);
    final openedByRail = await pumpUntilFound<SearchPage>(
      tester,
      timeout: const Duration(seconds: 15),
    );
    expect(openedByRail, isTrue, reason: '侧栏搜索键未打开搜索页');
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(
      await pumpUntil(
        tester,
        () => find.byType(SearchPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: 'Esc 两次未关闭搜索页',
    );

    // ③ 窄窗形态：逻辑宽 800 → 54dp 玻璃胶囊底栏。
    tester.view.physicalSize = const Size(800, 700);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final capsuleReady = await pumpUntil(
      tester,
      () =>
          find.byType(FrostedBottomBar).evaluate().isNotEmpty &&
          find.byType(AppNavRail).evaluate().isEmpty,
      timeout: const Duration(seconds: 15),
    );
    expect(capsuleReady, isTrue, reason: '窄窗未切换到胶囊底栏');
    final glassBar = find.byType(MiuixGlassNavigationBar);
    expect(glassBar, findsOneWidget, reason: '窄窗底栏不是玻璃胶囊');
    expect(
      tester.widget<MiuixGlassNavigationBar>(glassBar).height,
      AppShellMetrics.capsuleHeight,
      reason: '胶囊高度未取 AppShellMetrics',
    );

    // ④ Ctrl+K 全局快捷键 → SearchPage。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    expect(
      await pumpUntilFound<SearchPage>(
        tester,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: 'Ctrl+K 未打开搜索页',
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    expect(
      await pumpUntil(
        tester,
        () => find.byType(SearchPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: 'Ctrl+K 打开的搜索页未能关闭',
    );

    // ⑤ 高级材质关闭 → 底栏回退浮动栏（无玻璃）；恢复后玻璃回归。
    AppMaterialNotifier.setAdvanced(false);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(MiuixFloatingNavigationBar), findsOneWidget,
        reason: '高级材质关闭后底栏未回退浮动栏');
    expect(find.byType(MiuixGlassNavigationBar), findsNothing,
        reason: '高级材质关闭后仍存在玻璃胶囊');

    AppMaterialNotifier.setAdvanced(true);
    await tester.pump(const Duration(milliseconds: 250));
    expect(find.byType(MiuixGlassNavigationBar), findsOneWidget,
        reason: '高级材质恢复后玻璃胶囊未回归');

    tester.view.resetPhysicalSize();
    tester.view.resetDevicePixelRatio();
    await tester.pump(const Duration(milliseconds: 200));

    expect(tester.takeException(), isNull, reason: '壳层流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage2 backfill PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
