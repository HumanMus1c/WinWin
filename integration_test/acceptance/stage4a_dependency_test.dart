// 阶段4A 实机验收：依赖出口收敛后的运行期回归。
//
// 覆盖：主壳层启动、玻璃着色器 6/6（证明 miuix 组件经 teak_ui 转出后仍正常
// 工作）、首页/动态/消息三页切换无未捕获异常。
//
// 运行：flutter test integration_test/acceptance/stage4a_dependency_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:teak_ui/teak_ui.dart' show MiuixGlassRendering;
import 'package:winwin/pages/dynamics/view.dart';
import 'package:winwin/pages/whisper/view.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段4A：出口收敛后壳层/玻璃/三页切换', (tester) async {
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
        reason: '玻璃着色器未保持 6/6（转出链异常？）');

    Future<void> go(String label, Finder page, String tag) async {
      final entry = find.text(label);
      expect(entry, findsWidgets, reason: '导航缺少「$label」');
      await tester.tap(entry.first);
      expect(
        await pumpUntil(tester, () => page.evaluate().isNotEmpty,
            timeout: const Duration(seconds: 20)),
        isTrue,
        reason: '「$label」未挂载',
      );
      expect(tester.takeException(), isNull, reason: '「$label」出现未捕获异常');
      debugPrint('[ACCEPT] stage4a visited $tag');
    }

    await go('动态', find.byType(DynamicsPage), 'dynamics');
    await go('消息', find.byType(WhisperPage), 'whisper');
    await go('首页', find.byType(HomePage), 'home');

    expect(tester.takeException(), isNull, reason: '出口收敛流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage4a PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
