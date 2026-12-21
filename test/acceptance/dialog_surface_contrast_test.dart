// 回归：字体选择等弹窗与压暗背景的分层对比度。
//
// 背景：阶段3F 起 `TeakColorScheme.surface` = 页面底色；对话框若继续取 `surface`，
// 深色主题下会与 42% 黑遮罩糊成一片（实机反馈「字体选择弹窗看不见卡片」）。
// 本用例锁定 `MiuixDialogShell` 的卡片面必须取 `surfaceContainer` 且与页底分层。
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart' show TeakColorScheme, MiuixSurface;
import 'package:winwin/common/widgets/miuix_dialog_shell.dart';

import '../support/app_test_host.dart';

Widget _host({required bool dark}) => appTestHost(
      MiuixDialogShell(
        constraints: const BoxConstraints(maxWidth: 400),
        child: SizedBox(width: 320, height: 200),
      ),
      dark: dark,
    );

void main() {
  testWidgets('深色主题：弹窗卡片面取 surfaceContainer 且亮于页底', (tester) async {
    await tester.pumpWidget(_host(dark: true));
    await tester.pump();

    final surface = tester.widget<MiuixSurface>(find.byType(MiuixSurface));
    final palette = TeakColorScheme.dark;

    expect(surface.color, palette.surfaceContainer,
        reason: '弹窗底色应为卡片面 #242424，而不是页面底色（纯黑）');
    expect(surface.color, isNot(palette.surface),
        reason: '弹窗不得与页底同色（会与遮罩融为一体）');
    expect(
      surface.color!.computeLuminance() - palette.surface.computeLuminance(),
      greaterThan(0.01),
      reason: '弹窗与页底亮度差过小，60% 遮罩下将无法分辨卡片边界',
    );
    expect(surface.cornerRadius, 28,
        reason: '2026-12-21 起弹层统一 HyperOS 4 大圆角 28（原 16 观感偏旧）');
  });

  testWidgets('浅色主题：弹窗白卡与页底分层', (tester) async {
    await tester.pumpWidget(_host(dark: false));
    await tester.pump();

    final surface = tester.widget<MiuixSurface>(find.byType(MiuixSurface));
    final palette = TeakColorScheme.light;

    expect(surface.color, palette.surfaceContainer);
    expect(surface.color, const Color(0xFFFFFFFF));
    expect(surface.color, isNot(palette.surface));
    expect(surface.cornerRadius, 28);
  });
}
