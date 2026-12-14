// 阶段3C 实机验收（真实 Windows 窗口）：动态页。
//
// 覆盖可执行判据：
//   ① 底部/侧栏「动态」入口真实切换到动态页；
//   ② 动态页在真实网络与布局管线下挂载且无未捕获异常；
//   ③ 150% 文本缩放下动态列表不溢出；
//   ④ 切回首页后壳层状态正常。
//
// 运行：flutter test integration_test/acceptance/stage3c_dynamics_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/pages/dynamics/view.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3C：动态页挂载 / 150% 缩放 / 切回首页', (tester) async {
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

    // ① 导航入口「动态」。
    final dynEntry = find.text('动态');
    expect(dynEntry, findsWidgets, reason: '导航缺少「动态」入口');
    await tester.tap(dynEntry.first);
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      await pumpUntilFound<DynamicsPage>(
        tester,
        timeout: const Duration(seconds: 30),
      ),
      isTrue,
      reason: '动态页 30s 内未挂载',
    );
    expect(tester.takeException(), isNull, reason: '动态页挂载出现未捕获异常');
    debugPrint('[ACCEPT] stage3c dynamics mounted');

    // ③ 150% 文本缩放：真实布局管线不得溢出。
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(DynamicsPage))).scale(10),
      15,
      reason: '150% 文本缩放未真实生效',
    );
    expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');

    // 列表滚动一轮（覆盖首屏之外的卡片）。
    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.first, const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(tester.takeException(), isNull, reason: '动态列表滚动出现未捕获异常');

    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 400));

    // ④ 切回首页。
    final homeEntry = find.text('首页');
    expect(homeEntry, findsWidgets, reason: '导航缺少「首页」入口');
    await tester.tap(homeEntry.first);
    expect(
      await pumpUntilFound<HomePage>(
        tester,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '切回首页失败',
    );

    expect(tester.takeException(), isNull, reason: '动态页流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3c PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
