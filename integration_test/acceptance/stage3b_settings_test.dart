// 阶段3B 实机验收（真实 Windows 窗口）：设置页。
//
// 覆盖 3B 的可执行判据：
//   ① 设置页双栏（分类导航 + 内容区）在真实树上挂载；
//   ② 分组卡圆角与 `shapes.large` 同源；
//   ③ 分类切换真实生效且无未捕获异常；
//   ④ 150% 文本缩放下整页布局不溢出（真实布局管线）；
//   ⑤ 内容区滚动不抛异常。
//
// 运行：flutter test integration_test/acceptance/stage3b_settings_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixCard;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/main.dart' show appNavigatorKey;
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/setting_page.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3B：设置页双栏 / 分组卡 / 分类切换 / 150% 缩放', (tester) async {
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

    // 真实导航压栈（与「我的 → 设置」同一路由形态）。
    final navigator = appNavigatorKey.currentState;
    expect(navigator, isNotNull, reason: '根 Navigator 未就绪');
    navigator!.push(AppRoute(builder: (_) => const SettingPage()));

    expect(
      await pumpUntilFound<SettingPage>(
        tester,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '设置页未挂载',
    );

    // ① 双栏：左侧分类项 + 右侧内容分组卡。
    final groups = find.byType(AppGroup);
    expect(groups, findsWidgets, reason: '设置页未渲染 AppGroup 分组卡');
    final groupCount = groups.evaluate().length;

    // ② 分组卡圆角与 Token 同源。
    final tokens = AppThemeHost.tokensFor(Brightness.light);
    final card = tester.widget<MiuixCard>(
      find.descendant(of: groups.first, matching: find.byType(MiuixCard)).first,
    );
    expect(card.cornerRadius, tokens.shapes.large.x,
        reason: '分组卡圆角未取 shapes.large');

    // ③ 分类切换：点「播放器」→ 右侧内容重建。
    final playEntry = find.text('播放器');
    expect(playEntry, findsWidgets, reason: '左侧分类缺少「播放器」');
    await tester.tap(playEntry.first);
    await tester.pump(const Duration(milliseconds: 600));
    expect(tester.takeException(), isNull, reason: '分类切换出现未捕获异常');
    debugPrint('[ACCEPT] stage3b category switch ok');

    // ④ 150% 文本缩放：真实布局管线不得出现溢出。
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 600));
    await tester.pump(const Duration(milliseconds: 600));
    final scaled = MediaQuery.textScalerOf(
      tester.element(find.byType(SettingPage)),
    );
    expect(scaled.scale(10), 15, reason: '150% 文本缩放未真实生效');
    expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');

    // ⑤ 内容区滚动（分组卡较长，滚动可覆盖后续行的布局）。
    final lists = find.byType(Scrollable);
    if (lists.evaluate().isNotEmpty) {
      await tester.drag(lists.last, const Offset(0, -400));
      await tester.pump(const Duration(milliseconds: 400));
    }
    expect(tester.takeException(), isNull, reason: '滚动出现未捕获异常');

    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 400));

    // 返回主界面。
    navigator.maybePop();
    expect(
      await pumpUntil(
        tester,
        () => find.byType(SettingPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '设置页未能返回',
    );

    expect(tester.takeException(), isNull, reason: '设置页流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3b backfill PASS in ${stopwatch.elapsedMilliseconds}ms '
        'groups=$groupCount');
  });
}
