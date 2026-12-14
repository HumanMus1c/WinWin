// 阶段3E 实机验收（真实 Windows 窗口）：视频详情页。
//
// 覆盖可执行判据（方案 A：保持「无页面级顶栏」现状）：
//   ① 详情页真实压栈并进入骨架/加载态；
//   ② 壳层全局玻璃返回钮可见（AppTopBarSurface 材质）；
//   ③ 元信息骨架屏真实渲染；
//   ④ 150% 文本缩放下加载态不溢出；
//   ⑤ 返回主界面无未捕获异常。
//
// 运行：flutter test integration_test/acceptance/stage3e_video_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/global_back_button.dart';
import 'package:winwin/main.dart' show appNavigatorKey;
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3E：详情页骨架 / 玻璃返回钮 / 150% 缩放', (tester) async {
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

    final navigator = appNavigatorKey.currentState;
    expect(navigator, isNotNull, reason: '根 Navigator 未就绪');

    // 用无效 bvid 触发错误/加载态，避免真实播放器初始化干扰布局验收。
    navigator!
        .push(AppRoute(builder: (_) => const VideoDetailPage(bvid: 'BV1xx411c7mX')));

    expect(
      await pumpUntilFound<VideoDetailPage>(
        tester,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '详情页未挂载',
    );

    // ③ 加载态骨架（真实组建，非占位断言）。
    expect(
      await pumpUntilFound<Skeleton>(
        tester,
        timeout: const Duration(seconds: 10),
      ),
      isTrue,
      reason: '详情页未渲染元信息骨架',
    );
    debugPrint('[ACCEPT] stage3e detail skeleton mounted');

    // ② 壳层玻璃返回钮（详情页保持无页面级顶栏，返回入口由壳层单例提供）。
    expect(find.byType(FrostedCircleIconButton), findsOneWidget,
        reason: '详情页缺少全局玻璃返回钮');

    // ④ 150% 文本缩放。
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(
      MediaQuery.textScalerOf(tester.element(find.byType(VideoDetailPage)))
          .scale(10),
      15,
      reason: '150% 文本缩放未真实生效',
    );
    expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');

    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 400));

    // ⑤ 返回主界面。
    navigator.maybePop();
    expect(
      await pumpUntil(
        tester,
        () => find.byType(VideoDetailPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '详情页未能返回',
    );

    expect(tester.takeException(), isNull, reason: '详情页流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3e PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
