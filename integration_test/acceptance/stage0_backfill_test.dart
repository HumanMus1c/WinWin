// 阶段0 补测·实机验收：依赖共存与基础核对（无头 → 真实 Windows 窗口）。
//
// 锁定阶段0 的三条交付事实：
//   ① `teak_ui` 在真实运行时可访问且色板与 bdFun 一致；
//   ② `flutter_miuix 1.4.0` 玻璃能力在真实 GPU 上可用（6/6 着色器）；
//   ③ 应用能在「miuix + teak_ui 共存」下正常启动到主壳层，无未捕获异常。
//
// 运行：flutter test integration_test/acceptance/stage0_backfill_test.dart -d windows
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixGlassRendering;
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/ui/main_layout.dart';

import '../support/real_app.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('阶段0：teak_ui 色板可用 + miuix 玻璃 6/6 + 主壳层启动', (tester) async {
    final stopwatch = Stopwatch()..start();
    await bootRealApp(advancedMaterial: true);

    final shellReady = await pumpUntilFound<MainLayout>(
      tester,
      timeout: const Duration(seconds: 90),
    );
    expect(shellReady, isTrue, reason: '主壳层 90s 内未渲染');

    // ① teak_ui 运行时可达（bdFun BdFunPalette 移植）。
    expect(TeakPalette.acPink, const Color(0xFFFB7299));
    expect(TeakPalette.pageBackground(dark: false), const Color(0xFFF3F3F3));
    expect(TeakPalette.pageBackground(dark: true), const Color(0xFF000000));
    final hyperLight = TeakPalette.hyperLightColors(TeakPalette.acPink);
    expect(hyperLight.primary, TeakPalette.acPink);
    expect(hyperLight.surfaceContainer, const Color(0xFFFFFFFF));

    // ② flutter_miuix 1.4.0 玻璃着色器在真实 GPU 上 6/6。
    final glassReady = await pumpUntil(
      tester,
      () => MiuixGlassRendering.loadedPrograms.length == 6,
      timeout: const Duration(seconds: 30),
    );
    expect(MiuixGlassRendering.loadError, isNull,
        reason: '玻璃着色器加载失败：${MiuixGlassRendering.loadError}');
    expect(glassReady, isTrue,
        reason: '玻璃着色器仅 ${MiuixGlassRendering.loadedPrograms.length}/6');

    // ③ 共存条件下主题宿主可解析（AppThemeHost 正常提供了两套 Token）。
    final tokens = AppThemeHost.tokensFor(Brightness.light);
    expect(tokens.colors.primary, const Color(0xFFFB7299));

    expect(tester.takeException(), isNull, reason: '启动链路出现未捕获异常');
    stopwatch.stop();
    debugPrint('[ACCEPT] stage0 backfill PASS in ${stopwatch.elapsedMilliseconds}ms '
        'glass=${MiuixGlassRendering.loadedPrograms.length}/6');
  });
}
