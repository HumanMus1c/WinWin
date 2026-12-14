// 实机验收公共支撑（真实 Windows 窗口 + 真实 GPU）。
//
// 启动方式说明：不调用 `app.main()`——其内部 2s 周期诊断 Timer 会持续
// `scheduleFrame()`，与 integration_test 宿主的帧调度互斥（postTest 断言
// `_pendingFrame == null` 失败），且 Catcher2 会吞掉测试断言导致进程挂起。
// 这里复用真实 bootstrap 与真实根组件 `WinWinApp`，跳过窗口/托盘/计时器。
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/main.dart' show WinWinApp;
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/theme_notifier.dart';
import 'package:winwin/theme/app_font_notifier.dart';
import 'package:winwin/theme/app_material_notifier.dart';

/// 真实启动链（bootstrap + 根组件），跳过窗口/托盘/诊断计时器。
///
/// [advancedMaterial] 非空时强制该档位，保证验收不受用户持久化偏好影响。
Future<void> bootRealApp({bool? advancedMaterial}) async {
  await ensureBootstrap();
  ThemeNotifier.instance.refresh();
  AppFontNotifier.instance.refresh();
  AppearanceNotifier.refresh();
  AppMaterialNotifier.refresh();
  Pref.refreshDemoMode();
  if (advancedMaterial != null) {
    AppMaterialNotifier.setAdvanced(advancedMaterial);
  }
  runApp(const WinWinApp());
}

/// 轮询直到 [condition] 成立；超时不抛异常，由调用方断言实际值。
Future<bool> pumpUntil(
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

/// 等待某个类型挂载（返回是否等到）。
Future<bool> pumpUntilFound<T>(
  WidgetTester tester, {
  Duration timeout = const Duration(seconds: 60),
}) =>
    pumpUntil(tester, () => find.byType(T).evaluate().isNotEmpty, timeout: timeout);
