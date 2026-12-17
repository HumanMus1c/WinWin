// 阶段5A·组件内化首批（关于页试点）。
//
// 断言口径：
//   ① 关于页不再直连 flutter_miuix，改用 Teak 组件；
//   ② Teak 组件当前临时委托 flutter_miuix（后续批次替换实现）；
//   ③ TeakHorizontalDivider / TeakIconButton 的可渲染与点击行为不变。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart'
    show TeakHorizontalDivider, TeakIconButton;

import '../support/app_test_host.dart';

void main() {
  group('阶段5A·关于页组件内化', () {
    test('关于页使用 Teak 组件，不再直连 flutter_miuix', () {
      final source =
          File('lib/pages/setting/about_page.dart').readAsStringSync();
      expect(source.contains('MiuixIconButton('), isFalse);
      expect(source.contains('MiuixHorizontalDivider('), isFalse);
      expect(source.contains('TeakIconButton('), isTrue);
      expect(source.contains('TeakHorizontalDivider('), isTrue);
    });

    test('Teak 组件暂委托 flutter_miuix（过渡实现标记）', () {
      final divider = File(
        'packages/teak_ui/lib/src/components/teak_divider.dart',
      ).readAsStringSync();
      final iconButton = File(
        'packages/teak_ui/lib/src/components/teak_icon_button.dart',
      ).readAsStringSync();
      expect(divider.contains('MiuixHorizontalDivider('), isTrue);
      expect(iconButton.contains('MiuixIconButton('), isTrue);
    });
  });

  group('阶段5A·Teak 组件行为', () {
    testWidgets('TeakHorizontalDivider 保留指定厚度', (tester) async {
      await tester.pumpWidget(
        appTestHost(
          const Center(
            child: SizedBox(
              width: 120,
              child: TeakHorizontalDivider(thickness: 2),
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(TeakHorizontalDivider)).height, 2);
    });

    testWidgets('TeakIconButton 点击回调可达', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: TeakIconButton(
              onPressed: () => tapped = true,
              child: const SizedBox(width: 20, height: 20),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TeakIconButton));
      await tester.pump();
      expect(tapped, isTrue);
    });
  });
}
