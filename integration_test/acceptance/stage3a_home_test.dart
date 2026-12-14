// 阶段3A 实机验收（非视觉）：真实 Windows 窗口 + 真实 GPU/着色器。
//
// 不做任何截图/像素比对，断言全部落在 widget 树与运行时状态：
//   ① 主壳层（MainLayout + 导航形态之一）渲染完成；
//   ② 玻璃着色器真实加载 6/6（Windows 端 D3D 可用性）；
//   ③ 首页（HomePage）挂载；
//   ④ Ctrl+K 打开 SearchPage；Esc 分层语义（先取消聚焦、再返回上一级）；
//   ⑤ 全流程无未捕获异常。
//
// 启动方式说明：不调用 `app.main()`——其内部的 2s 周期 diagnostic Timer
// 会持续 `scheduleFrame()`，与集成测试宿主的帧调度互斥（postTest 断言
// `_pendingFrame == null` 失败），且 Catcher2 会吞掉测试断言。这里复用
// 真实 bootstrap 与真实根组件 `WinWinApp`，跳过窗口/托盘/诊断计时器。
//
// 运行：flutter test integration_test/acceptance/stage3a_home_test.dart -d windows
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixGlassRendering;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/main.dart' show WinWinApp;
import 'package:winwin/pages/search/search_page.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/theme_notifier.dart';
import 'package:winwin/theme/app_font_notifier.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

/// 轮询直到 [condition] 成立；超时不抛异常，由调用方断言实际值。
Future<bool> _pumpUntil(
  WidgetTester tester,
  bool Function() condition, {
  Duration timeout = const Duration(seconds: 60),
}) async {
  final deadline = DateTime.now().add(timeout);
  while (DateTime.now().isBefore(deadline)) {
    if (condition()) return true;
    await tester.pump(const Duration(milliseconds: 50));
  }
  return condition();
}

/// 真实启动链（bootstrap + 根组件），跳过窗口/托盘/诊断计时器。
Future<void> _bootRealApp() async {
  await ensureBootstrap();
  ThemeNotifier.instance.refresh();
  AppFontNotifier.instance.refresh();
  AppearanceNotifier.refresh();
  AppMaterialNotifier.refresh();
  Pref.refreshDemoMode();
  runApp(const WinWinApp());
}

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3A：壳层/玻璃/首页 + Ctrl+K 搜索往返', (tester) async {
    final stopwatch = Stopwatch()..start();

    await _bootRealApp();

    final shellReady = await _pumpUntil(
      tester,
      () => find.byType(MainLayout).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 90),
    );
    expect(shellReady, isTrue, reason: '主壳层 90s 内未渲染（启动链路阻塞或崩溃）');

    final hasNav = find.byType(FrostedBottomBar).evaluate().isNotEmpty ||
        find.byType(AppNavRail).evaluate().isNotEmpty;
    expect(hasNav, isTrue, reason: '宽/窄两种导航形态均未挂载');
    debugPrint('[ACCEPT] shell ready in ${stopwatch.elapsedMilliseconds}ms '
        'nav=${find.byType(AppNavRail).evaluate().isNotEmpty ? 'rail' : 'capsule'}');

    // 玻璃着色器：Windows 端必须 6/6 且无加载错误（真实 GPU 路径）。
    final glassReady = await _pumpUntil(
      tester,
      () => MiuixGlassRendering.loadedPrograms.length == 6,
      timeout: const Duration(seconds: 30),
    );
    expect(
      MiuixGlassRendering.loadError,
      isNull,
      reason: '玻璃着色器加载失败：${MiuixGlassRendering.loadError}',
    );
    expect(
      glassReady,
      isTrue,
      reason: '玻璃着色器仅加载 ${MiuixGlassRendering.loadedPrograms.length}/6',
    );
    debugPrint('[ACCEPT] glass loaded='
        '${MiuixGlassRendering.loadedPrograms.length}/6 '
        'advancedMaterial=${AppMaterialNotifier.advanced.value}');

    // 首页挂载（网络内容不参与断言，避免用例受服务端波动影响）。
    final homeReady = await _pumpUntil(
      tester,
      () => find.byType(HomePage).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 30),
    );
    expect(homeReady, isTrue, reason: '首页 30s 内未挂载');

    // Ctrl+K：全局快捷键 → 搜索页压栈。
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.keyK);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);

    final searchOpened = await _pumpUntil(
      tester,
      () => find.byType(SearchPage).evaluate().isNotEmpty,
      timeout: const Duration(seconds: 15),
    );
    expect(searchOpened, isTrue, reason: 'Ctrl+K 未打开搜索页');
    debugPrint('[ACCEPT] ctrl+k opened SearchPage');

    // Esc 分层语义：第 1 次取消输入聚焦（页面保留），第 2 次返回上一级。
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump(const Duration(milliseconds: 300));
    expect(
      find.byType(SearchPage),
      findsOneWidget,
      reason: '首次 Esc 应只取消聚焦，不应直接关闭搜索页',
    );

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    final searchClosed = await _pumpUntil(
      tester,
      () => find.byType(SearchPage).evaluate().isEmpty,
      timeout: const Duration(seconds: 15),
    );
    expect(searchClosed, isTrue, reason: '第二次 Esc 未关闭搜索页');
    debugPrint('[ACCEPT] esc closed SearchPage');

    expect(tester.takeException(), isNull, reason: '流程中出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3a PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
