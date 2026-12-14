// 阶段3F 实机验收（真实 Windows 窗口）：全库语义统一的运行期验证。
//
// 覆盖可执行判据：
//   ① 运行期 Token 自洽：`surface == background`，卡片面为 `surfaceContainer`；
//   ② 应用侧 `surface` 与库级 `MiuixColors.surface` 同步；
//   ③ 高频页（首页/动态/消息）真实切换无未捕获异常（语义改动未破坏页面）；
//   ④ 玻璃着色器保持 6/6。
//
// 运行：flutter test integration_test/acceptance/stage3f_semantics_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixGlassRendering;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/pages/dynamics/view.dart';
import 'package:winwin/pages/whisper/view.dart';
import 'package:winwin/theme/miuix_theme_bridge.dart';
import 'package:winwin/ui/home/home_page.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段3F：运行期 Token 自洽 + 高频页切换', (tester) async {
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

    // ① 运行期 Token 自洽。
    final tokens = AppThemeHost.of(tester.element(find.byType(MainLayout)));
    expect(tokens.colors.surface, tokens.colors.background,
        reason: 'surface 应与页面底色同义');
    expect(tokens.colors.surfaceContainer, const Color(0xFFFFFFFF),
        reason: '卡片面应为白卡');

    // ② 跨体系同步。
    expect(miuixBridgeLightColors().surface, tokens.colors.surface,
        reason: '库级 surface 未与应用侧对齐');

    // ④ 玻璃着色器保持 6/6。
    await pumpUntil(
      tester,
      () => MiuixGlassRendering.loadedPrograms.length == 6,
      timeout: const Duration(seconds: 20),
    );
    expect(MiuixGlassRendering.loadedPrograms.length, 6,
        reason: '玻璃着色器未保持 6/6');

    // ③ 高频页切换（每次切换后检查异常）。
    Future<void> go(String label, Finder page, String tag) async {
      final entry = find.text(label);
      expect(entry, findsWidgets, reason: '导航缺少「$label」');
      await tester.tap(entry.first);
      expect(
        await pumpUntil(
          tester,
          () => page.evaluate().isNotEmpty,
          timeout: const Duration(seconds: 20),
        ),
        isTrue,
        reason: '「$label」未挂载',
      );
      expect(tester.takeException(), isNull, reason: '「$label」出现未捕获异常');
      debugPrint('[ACCEPT] stage3f visited $tag');
    }

    await go('动态', find.byType(DynamicsPage), 'dynamics');
    await go('消息', find.byType(WhisperPage), 'whisper');
    await go('首页', find.byType(HomePage), 'home');

    expect(tester.takeException(), isNull, reason: '语义统一流程出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage3f PASS in ${stopwatch.elapsedMilliseconds}ms');
  });
}
