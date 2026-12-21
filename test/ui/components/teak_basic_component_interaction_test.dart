import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart';

import '../../support/app_test_host.dart';

/// 当前 TeakBasicComponent 交互遮罩的 alpha（无遮罩时返回 null）。
double? _overlayAlpha(WidgetTester tester) {
  double? alpha;
  for (final box in tester.widgetList<ColoredBox>(find.byType(ColoredBox))) {
    final value = box.color.a;
    if (value > 0.001 && value < 0.5) alpha = value;
  }
  return alpha;
}

void main() {
  group('TeakBasicComponent：桌面 hover / 按压反馈', () {
    testWidgets('hover 6% 提亮、按压叠加到 10%、离开后完全退场', (tester) async {
      var taps = 0;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 480,
              child: TeakBasicComponent(
                title: '主题模式',
                summary: '跟随系统',
                onClick: () => taps++,
              ),
            ),
          ),
        ),
      );

      expect(find.text('主题模式'), findsOneWidget);
      expect(_overlayAlpha(tester), isNull);

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      // hover：6% 遮罩（MiuixPressable hoverAlpha）。
      final center = tester.getCenter(find.byType(TeakBasicComponent));
      await gesture.moveTo(center);
      await tester.pumpAndSettle();
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.hoverAlpha, 0.005),
      );

      // 按下：超过 tap 判决期限后 hover + press 叠加（0.16）。
      await gesture.down(center);
      await tester.pump(const Duration(milliseconds: 120));
      await tester.pump(const Duration(milliseconds: 200));
      expect(
        _overlayAlpha(tester),
        closeTo(
          TeakBasicComponentDefaults.hoverAlpha +
              TeakBasicComponentDefaults.pressAlpha,
          0.02,
        ),
      );

      await gesture.up();
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.hoverAlpha, 0.005),
      );

      // 离开：遮罩完全退场。
      await gesture.moveTo(Offset.zero);
      await tester.pumpAndSettle();
      expect(_overlayAlpha(tester), isNull);
    });

    testWidgets('纯展示行（无 onClick）不出现 hover 遮罩', (tester) async {
      await tester.pumpWidget(
        appTestHost(
          const Center(
            child: SizedBox(
              width: 480,
              child: TeakBasicComponent(title: '纯展示', summary: '不可点击'),
            ),
          ),
        ),
      );

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      await gesture.moveTo(tester.getCenter(find.byType(TeakBasicComponent)));
      await tester.pumpAndSettle();
      expect(_overlayAlpha(tester), isNull);
    });
  });
}
