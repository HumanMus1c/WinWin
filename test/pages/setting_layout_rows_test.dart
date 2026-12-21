import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/pages/setting/models/settings_model.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/pages/setting/widgets/option_row.dart';
import 'package:winwin/pages/setting/widgets/slider_row.dart';

import '../support/app_test_host.dart';

/// 680dp 内容列下的行宽（与 `CommonSetting` 的内容列一致）。
Widget _wrap(Widget child) => AppTestApp(
      home: AppTestScaffold(
        body: Center(
          child: SizedBox(width: 680, child: child),
        ),
      ),
    );

void main() {
  group('设置行：label 左 / 控件右（两端对齐）', () {
    testWidgets('OptionRow：行末胶囊分段选择器，点选回传且指示器跟随', (tester) async {
      const values = <(String, String)>[
        ('light', '浅色'),
        ('dark', '深色'),
        ('system', '跟随系统'),
      ];
      String value = 'system';

      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => OptionRow<String>(
              title: '主题模式',
              values: values,
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );

      expect(find.text('主题模式'), findsOneWidget);
      expect(find.byType(TeakSegmentedBar), findsOneWidget);

      final bar =
          tester.widget<TeakSegmentedBar>(find.byType(TeakSegmentedBar));
      expect(bar.tabs, const ['浅色', '深色', '跟随系统']);
      expect(bar.selectedIndex, 2);

      // 两端对齐：label 贴左，分段栏贴右。
      final rowRect = tester.getRect(find.byType(OptionRow<String>));
      final labelLeft = tester.getRect(find.text('主题模式')).left;
      final barRect = tester.getRect(find.byType(TeakSegmentedBar));
      expect(labelLeft - rowRect.left, lessThan(40));
      expect(rowRect.right - barRect.right, lessThan(40));

      await tester.tap(find.text('浅色'));
      await tester.pumpAndSettle();

      expect(value, 'light');
      expect(
        tester
            .widget<TeakSegmentedBar>(find.byType(TeakSegmentedBar))
            .selectedIndex,
        0,
      );
    });

    testWidgets('SliderRow：拖动只更新行内数值，松手才回调', (tester) async {
      var calls = 0;
      double? committed;

      await tester.pumpWidget(
        _wrap(
          SliderRow(
            title: '界面缩放',
            value: 1.0,
            min: 0.5,
            max: 2.0,
            divisions: 30,
            suffix: 'x',
            decimals: 2,
            onChanged: (v) {
              calls++;
              committed = v;
            },
          ),
        ),
      );

      expect(find.text('1.00x'), findsOneWidget);
      expect(find.byType(TeakSlider), findsOneWidget);

      await tester.drag(find.byType(TeakSlider), const Offset(80, 0));
      await tester.pumpAndSettle();

      // 拖动过程中不回调，松手（onValueChangeFinished）才落库一次。
      expect(calls, 1);
      expect(committed, greaterThan(1.0));
      expect(find.text('1.00x'), findsNothing);

      // 两端对齐：数值贴右、label 贴左。
      final rowRect = tester.getRect(find.byType(SliderRow));
      final valueRect = tester.getRect(find.byType(Text).last);
      expect(valueRect.right - rowRect.left, greaterThan(rowRect.width * 0.8));
    });

    testWidgets('SliderRow：decimals 为 null 时整数不带小数位', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SliderRow(
            title: '缓冲大小',
            value: 4,
            min: 1,
            max: 64,
            divisions: 63,
            suffix: ' MB',
            onChanged: (_) {},
          ),
        ),
      );
      expect(find.text('4 MB'), findsOneWidget);
    });
  });

  group('OptionModel：内联单选与弹窗回落', () {
    test('短选项（≤3 且标签 ≤5 字）走行末单选组', () {
      final model = OptionModel<String>(
        title: '主题模式',
        values: const [('a', '浅色'), ('b', '深色'), ('c', '跟随系统')],
        value: 'c',
        onChanged: (_) {},
      );
      expect(model.widget, isA<OptionRow<String>>());
    });

    test('选项过多回落「当前值 + 选项弹窗」行', () {
      final model = OptionModel<int>(
        title: '默认画质',
        values: [for (var i = 0; i < 15; i++) (i, '画质 $i')],
        value: 0,
        onChanged: (_) {},
      );
      expect(model.widget, isA<NormalItem>());
    });

    test('长标签（>5 字）即使只有 3 项也回落弹窗行', () {
      final model = OptionModel<int>(
        title: '音频响度均衡',
        values: const [(0, '禁用'), (1, '智能响度均衡'), (2, '动态压缩')],
        value: 0,
        onChanged: (_) {},
      );
      expect(model.widget, isA<NormalItem>());
    });
  });
}
