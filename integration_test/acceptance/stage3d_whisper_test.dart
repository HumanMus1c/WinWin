// 阶段3D 实机验收（真实 Windows 窗口）：消息页。
//
// 覆盖可执行判据：
//   ① 导航入口「消息」真实切换到消息页；
//   ② 消息页在真实布局管线下挂载且无未捕获异常；
//   ③ 150% 文本缩放下消息页不溢出；
//   ④ 切回首页后壳层状态正常。
//
// 运行：flutter test integration_test/acceptance/stage3d_whisper_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/whisper/view.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3D：消息页挂载 / 150% 缩放 / 切回首页', (tester) async {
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

    // ① 导航入口「消息」。
    final whisperEntry = find.text('消息');
    expect(whisperEntry, findsWidgets, reason: '导航缺少「消息」入口');
    await tester.tap(whisperEntry.first);
    await tester.pump(const Duration(milliseconds: 600));

    expect(
      await pumpUntilFound<WhisperPage>(
        tester,
        timeout: const Duration(seconds: 30),
      ),
      isTrue,
      reason: '消息页 30s 内未挂载',
    );
    expect(tester.takeException(), isNull, reason: '消息页挂载出现未捕获异常');
    debugPrint('[ACCEPT] stage3d whisper mounted');

    // ③ 150% 文本缩放。
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(WhisperPage))).scale(10),
      15,
      reason: '150% 文本缩放未真实生效',
    );
    expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');

    final scrollables = find.byType(Scrollable);
    if (scrollables.evaluate().isNotEmpty) {
      await tester.drag(scrollables.first, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 500));
    }
    expect(tester.takeException(), isNull, reason: '消息页滚动出现未捕获异常');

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

    expect(tester.takeException(), isNull, reason: '消息页流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3d PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
