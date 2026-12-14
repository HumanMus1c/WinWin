// 阶段4C 实机验收：OS4 审计后的运行期回归。
//
// 图标/字号/圆角为全库级改动，实机侧验证：
//   ① 主壳层与玻璃 6/6 正常；
//   ② 首页/动态切换无异常；
//   ③ 设置页（圆角与字号最密集）压栈渲染无异常。
//
// 运行：flutter test integration_test/acceptance/stage4c_os4_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:teak_ui/teak_ui.dart' show MiuixGlassRendering;
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/main.dart' show appNavigatorKey;
import 'package:winwin/pages/dynamics/view.dart';
import 'package:winwin/pages/setting/setting_page.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段4C：壳层/玻璃/首页动态/设置页', (tester) async {
    final stopwatch = Stopwatch()..start();
    await bootRealApp(advancedMaterial: true);

    expect(
      await pumpUntilFound<MainLayout>(
        tester,
        timeout: const Duration(seconds: 90),
      ),
      isTrue,
      reason: '主壳层 90s 内未渲染',
    );

    await pumpUntil(
      tester,
      () => MiuixGlassRendering.loadedPrograms.length == 6,
      timeout: const Duration(seconds: 20),
    );
    expect(MiuixGlassRendering.loadedPrograms.length, 6,
        reason: '玻璃着色器未保持 6/6');

    final nav = find.text('动态');
    expect(nav, findsWidgets, reason: '导航缺少「动态」');
    await tester.tap(nav.first);
    expect(
      await pumpUntilFound<DynamicsPage>(
        tester,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '动态页未挂载',
    );
    expect(tester.takeException(), isNull, reason: '动态页出现未捕获异常');

    final home = find.text('首页');
    await tester.tap(home.first);
    expect(
      await pumpUntilFound<HomePage>(
        tester,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '首页未挂载',
    );

    // 设置页：字号/圆角最密集，单独压栈回归。
    appNavigatorKey.currentState!
        .push(AppRoute(builder: (_) => const SettingPage()));
    expect(
      await pumpUntilFound<SettingPage>(
        tester,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '设置页未挂载',
    );
    expect(tester.takeException(), isNull, reason: '设置页出现未捕获异常');
    appNavigatorKey.currentState!.maybePop();
    await pumpUntil(
      tester,
      () => find.byType(SettingPage).evaluate().isEmpty,
      timeout: const Duration(seconds: 15),
    );

    expect(tester.takeException(), isNull, reason: 'OS4 审计流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage4c PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
