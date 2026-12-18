// 阶段4B 实机验收（真实 Windows 窗口）：低频页扫尾。
//
// 逐页真实压栈/切换，并在 150% 文本缩放下验证不溢出：
//   搜索 / 收藏 / 下载 / 登录 / 历史。
//
// 运行：flutter test integration_test/acceptance/stage4b_lowfreq_test.dart -d windows
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/main.dart' show appNavigatorKey;
import 'package:winwin/pages/download/download_page.dart';
import 'package:winwin/pages/fav/fav_page.dart';
import 'package:winwin/pages/history/history_page.dart';
import 'package:winwin/pages/login/login_page.dart';
import 'package:winwin/pages/search/search_page.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段4B：低频页 150% 缩放扫尾', (tester) async {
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

    /// 真实压栈 → 150% 缩放校验 → 返回。
    Future<void> sweepPage(Widget page, String name) async {
      navigator!.push(AppRoute(builder: (_) => page));
      final mounted = await pumpUntil(
        tester,
        () => find
            .byWidgetPredicate((w) => w.runtimeType == page.runtimeType)
            .evaluate()
            .isNotEmpty,
        timeout: const Duration(seconds: 20),
      );
      expect(mounted, isTrue, reason: '$name 未挂载');
      expect(tester.takeException(), isNull, reason: '$name 挂载出现未捕获异常');

      AppearanceNotifier.setTextScale(1.5);
      await tester.pump(const Duration(milliseconds: 700));
      await tester.pump(const Duration(milliseconds: 700));
      final scaler = MediaQuery.textScalerOf(
        tester.element(
          find.byWidgetPredicate((w) => w.runtimeType == page.runtimeType).first,
        ),
      );
      expect(scaler.scale(10), 15, reason: '$name 的 150% 缩放未生效');
      expect(tester.takeException(), isNull, reason: '$name 在 150% 缩放下溢出');

      AppearanceNotifier.setTextScale(1.0);
      await tester.pump(const Duration(milliseconds: 300));

      navigator.maybePop();
      expect(
        await pumpUntil(
          tester,
          () => find
              .byWidgetPredicate((w) => w.runtimeType == page.runtimeType)
              .evaluate()
              .isEmpty,
          timeout: const Duration(seconds: 15),
        ),
        isTrue,
        reason: '$name 未能返回',
      );
      expect(tester.takeException(), isNull, reason: '$name 返回出现未捕获异常');
      debugPrint('[ACCEPT] stage4b swept $name');
    }

    await sweepPage(const FavPage(), '收藏');
    await sweepPage(const DownloadPage(), '下载');
    // 登录（2026-12-18 收敛为单一弹窗形态）：从主壳层打开 → 150% 缩放校验 → 关闭。
    showLoginPage(tester.element(find.byType(MainLayout)));
    expect(
      await pumpUntil(
        tester,
        () => find
            .byKey(const Key('login-dialog-card'))
            .evaluate()
            .isNotEmpty,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '登录弹窗未挂载',
    );
    expect(tester.takeException(), isNull, reason: '登录弹窗挂载出现未捕获异常');
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull, reason: '登录在 150% 缩放下溢出');
    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 300));
    navigator!.maybePop();
    expect(
      await pumpUntil(
        tester,
        () => find.byKey(const Key('login-dialog-card')).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '登录弹窗未能关闭',
    );
    expect(tester.takeException(), isNull, reason: '登录弹窗关闭出现未捕获异常');
    debugPrint('[ACCEPT] stage4b swept 登录');

    // 搜索页（Ctrl+K 统一入口）。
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
      reason: '搜索页未打开',
    );
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull, reason: '搜索页在 150% 缩放下溢出');
    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 300));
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
      reason: '搜索页未能关闭',
    );
    debugPrint('[ACCEPT] stage4b swept 搜索');

    // 历史（根级 tab）。
    final historyEntry = find.text('历史');
    expect(historyEntry, findsWidgets, reason: '导航缺少「历史」');
    await tester.tap(historyEntry.first);
    expect(
      await pumpUntilFound<HistoryPage>(
        tester,
        timeout: const Duration(seconds: 20),
      ),
      isTrue,
      reason: '历史页未挂载',
    );
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 700));
    await tester.pump(const Duration(milliseconds: 700));
    expect(tester.takeException(), isNull, reason: '历史页在 150% 缩放下溢出');
    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 300));

    // 回到首页。
    final homeEntry = find.text('首页');
    expect(homeEntry, findsWidgets, reason: '导航缺少「首页」');
    await tester.tap(homeEntry.first);
    expect(
      await pumpUntilFound<HomePage>(
        tester,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '切回首页失败',
    );
    debugPrint('[ACCEPT] stage4b swept 历史');

    expect(tester.takeException(), isNull, reason: '低频页扫尾出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage4b PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
