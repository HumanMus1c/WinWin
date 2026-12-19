import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/core/shell/app_dialogs.dart';

/// 弹窗转场回归（2026-12-19 实机反馈「HyperOS 4 转场似乎没生效」）：
///
/// 根因是进场缩放幅度过小（0.94→1）且退场模糊峰值落在完全不透明之后，
/// 观感与旧版几乎一致。现锁定两条可观测不变量：
/// 1. 进场中弹窗缩放必须明显小于 1（从 0.80 起弹）；
/// 2. 退场中段必须存在运动模糊层（钟形曲线峰值，而非最后一帧）。
void main() {
  testWidgets('AppDialogRoute：进场 0.8→1，退场中段出现运动模糊', (tester) async {
    final navKey = GlobalKey<NavigatorState>();
    await tester.pumpWidget(
      Directionality(
        textDirection: TextDirection.ltr,
        child: Navigator(
          key: navKey,
          onGenerateRoute: (_) => PageRouteBuilder<void>(
            pageBuilder: (_, _, _) =>
                const ColoredBox(color: Color(0xFF000000)),
          ),
        ),
      ),
    );

    navKey.currentState!.push(
      AppDialogRoute<void>(
        builder: (_) => const Center(
          child: SizedBox(width: 200, height: 120),
        ),
      ),
    );
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 90));

    // 进场中段：X 轴缩放应处于 (0.8, 1) 区间，证明不是旧版 0.94 起的轻微缩放。
    // 注意不能用 getMaxScaleOnAxis（Z 轴恒为 1，会掩盖 2D 缩放）。
    final transforming = tester.widget<Transform>(
      find.byKey(kAppDialogTransitionScaleKey),
    );
    final enteringScale = transforming.transform.entry(0, 0);
    expect(enteringScale, greaterThan(0.8));
    expect(enteringScale, lessThan(1.0));

    // 落定后：缩放回到 1，且不再有模糊层。
    await tester.pump(const Duration(milliseconds: 600));
    final settled = tester.widget<Transform>(
      find.byKey(kAppDialogTransitionScaleKey),
    );
    expect(settled.transform.entry(0, 0), closeTo(1.0, 0.001));
    expect(find.byKey(kAppDialogTransitionBlurKey), findsNothing);

    // 退场中段（200ms 反向转场的 100ms 处）：模糊层必须出现。
    navKey.currentState!.pop();
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.byKey(kAppDialogTransitionBlurKey), findsOneWidget);

    await tester.pumpAndSettle();
  });
}
