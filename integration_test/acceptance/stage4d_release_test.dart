// 阶段4D 实机验收：发布前全链路冒烟。
//
// 覆盖：五个根页签真实切换 → Ctrl+K 搜索往返 → 设置页压栈返回 →
// 首页 150% 文本缩放 → 全程无未捕获异常、玻璃 6/6。
//
// 运行：flutter test integration_test/acceptance/stage4d_release_test.dart -d windows
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:teak_ui/teak_ui.dart' show MiuixGlassRendering;
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/main.dart' show appNavigatorKey;
import 'package:winwin/pages/dynamics/view.dart';
import 'package:winwin/pages/history/history_page.dart';
import 'package:winwin/pages/search/search_page.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/setting_page.dart';
import 'package:winwin/pages/whisper/view.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';
import 'package:winwin/ui/profile/profile_page.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段4D：五页签 / 搜索 / 设置 / 150% 缩放', (tester) async {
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

    Future<void> tab(String label, Finder page, String tag) async {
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
      debugPrint('[ACCEPT] stage4d tab $tag');
    }

    await tab('动态', find.byType(DynamicsPage), 'dynamics');
    await tab('历史', find.byType(HistoryPage), 'history');
    await tab('消息', find.byType(WhisperPage), 'whisper');
    await tab('我的', find.byType(ProfilePage), 'profile');
    await tab('首页', find.byType(HomePage), 'home');

    // Ctrl+K 搜索往返（先取消聚焦，再返回）。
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
    // Esc 分层关闭：先取消聚焦、再逐层返回；最多 4 次兜底。
    for (var i = 0; i < 4; i++) {
      if (find.byType(SearchPage).evaluate().isEmpty) break;
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump(const Duration(milliseconds: 350));
    }
    expect(
      await pumpUntil(
        tester,
        () => find.byType(SearchPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '搜索页未能关闭',
    );
    debugPrint('[ACCEPT] stage4d search round-trip');

    // 设置页压栈/返回。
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
    appNavigatorKey.currentState!.maybePop();
    expect(
      await pumpUntil(
        tester,
        () => find.byType(SettingPage).evaluate().isEmpty,
        timeout: const Duration(seconds: 15),
      ),
      isTrue,
      reason: '设置页未能返回',
    );

    // 首页 150% 缩放冒烟。
    AppearanceNotifier.setTextScale(1.5);
    await tester.pump(const Duration(milliseconds: 800));
    await tester.pump(const Duration(milliseconds: 800));
    expect(tester.takeException(), isNull, reason: '150% 缩放出现溢出');
    AppearanceNotifier.setTextScale(1.0);
    await tester.pump(const Duration(milliseconds: 400));

    expect(tester.takeException(), isNull, reason: '发布冒烟出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage4d PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
