import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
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
    testWidgets('hover 4% 提亮、按压叠加到 10%、离开后完全退场', (tester) async {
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

      // hover：4% 遮罩（比选中面更淡，避免与选中态混在一起）。
      final center = tester.getCenter(find.byType(TeakBasicComponent));
      await gesture.moveTo(center);
      await tester.pumpAndSettle();
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.hoverAlpha, 0.005),
      );

      // 按下：超过 tap 判决期限后 hover + press 叠加（0.14）。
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

    testWidgets('键盘焦点高亮 8%，Enter 激活，失焦后退场', (tester) async {
      final previousStrategy = FocusManager.instance.highlightStrategy;
      FocusManager.instance.highlightStrategy =
          FocusHighlightStrategy.alwaysTraditional;
      addTearDown(
        () => FocusManager.instance.highlightStrategy = previousStrategy,
      );

      var taps = 0;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 480,
              child: TeakBasicComponent(
                title: '主题模式',
                onClick: () => taps++,
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      expect(_overlayAlpha(tester), isNull);

      // Tab 将焦点移到行上：8% 焦点高亮（MiuixPressable focusAlpha）。
      await tester.sendKeyEvent(LogicalKeyboardKey.tab);
      await tester.pumpAndSettle();
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.focusAlpha, 0.005),
      );

      // 焦点态下 Enter 激活；焦点未移走，高亮保持。
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(taps, 1);
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.focusAlpha, 0.005),
      );

      // 失焦：高亮完全退场。
      FocusManager.instance.primaryFocus?.unfocus();
      await tester.pumpAndSettle();
      expect(_overlayAlpha(tester), isNull);
    });

    testWidgets('交互态撤销后 hover 遮罩归零', (tester) async {
      var interactive = true;
      late StateSetter setHostState;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 480,
              child: StatefulBuilder(
                builder: (context, setState) {
                  setHostState = setState;
                  return TeakBasicComponent(
                    title: '主题模式',
                    onClick: interactive ? () {} : null,
                  );
                },
              ),
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();

      final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
      await gesture.addPointer(location: Offset.zero);
      addTearDown(gesture.removePointer);
      await tester.pump();

      final center = tester.getCenter(find.byType(TeakBasicComponent));
      await gesture.moveTo(center);
      await tester.pumpAndSettle();
      expect(
        _overlayAlpha(tester),
        closeTo(TeakBasicComponentDefaults.hoverAlpha, 0.005),
      );

      // 行变为不可点击：hover 标志复位，遮罩弹簧归零而非残留。
      setHostState(() => interactive = false);
      await tester.pumpAndSettle();
      expect(_overlayAlpha(tester), isNull);
    });

    test('hover 遮罩必须淡于选中面（浅色 / 深色）', () {
      // 选中面 = secondaryContainer 铺在卡片面 surfaceContainer 上；
      // hover = onSurface(hoverAlpha) 叠在卡片面上，亮差须明显小于选中面。
      for (final scheme in [TeakColorScheme.light, TeakColorScheme.dark]) {
        final card = scheme.surfaceContainer;
        final selected = scheme.secondaryContainer;
        final hover = Color.alphaBlend(
          scheme.onSurface.withValues(
            alpha: TeakBasicComponentDefaults.hoverAlpha,
          ),
          card,
        );
        double deltaFromCard(Color c) =>
            (c.computeLuminance() - card.computeLuminance()).abs();
        expect(
          deltaFromCard(hover),
          lessThan(deltaFromCard(selected) * 0.75),
          reason: 'hover 与选中面亮差过近，视觉上无法区分'
              '（hover=${deltaFromCard(hover)}, '
              'selected=${deltaFromCard(selected)}）',
        );
      }
    });
  });
}
