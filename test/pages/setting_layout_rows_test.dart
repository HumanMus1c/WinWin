import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/pages/setting/models/settings_model.dart';
import 'package:winwin/pages/setting/widgets/option_row.dart';
import 'package:winwin/pages/setting/widgets/select_row.dart';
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

    testWidgets('SliderRow：不绘制步进点，仅透传语义关键点', (tester) async {
      await tester.pumpWidget(
        _wrap(
          SliderRow(
            title: '界面缩放',
            value: 1.0,
            min: 0.5,
            max: 2.0,
            divisions: 30,
            keyPoints: const [1.0],
            suffix: 'x',
            decimals: 2,
            onChanged: (_) {},
          ),
        ),
      );

      final anchored = tester.widget<TeakSlider>(find.byType(TeakSlider));
      expect(anchored.keyPoints, const [1.0]);
      expect(
        TeakSliderDefaults.keyPointFractions(
          keyPoints: anchored.keyPoints,
          min: anchored.min,
          max: anchored.max,
        ),
        [closeTo(1 / 3, 1e-9)],
      );

      // 高密度步进但未传关键点（如缓冲大小）：不产生任何绘制点。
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
      final plain = tester.widget<TeakSlider>(find.byType(TeakSlider));
      expect(plain.keyPoints, isNull);
      expect(
        TeakSliderDefaults.keyPointFractions(
          keyPoints: plain.keyPoints,
          min: plain.min,
          max: plain.max,
        ),
        isEmpty,
      );
    });

    test('SliderModel：keyPoints 透传到 SliderRow', () {
      final row = SliderModel(
        title: '界面缩放',
        value: 1.0,
        min: 0.5,
        max: 2.0,
        divisions: 30,
        keyPoints: const [1.0],
        onChanged: (_) {},
      ).widget as SliderRow;
      expect(row.keyPoints, const [1.0]);
    });
  });

  group('OptionModel：内联单选与下拉回落', () {
    test('短选项（≤3 且标签 ≤5 字）走行末单选组', () {
      final model = OptionModel<String>(
        title: '主题模式',
        values: const [('a', '浅色'), ('b', '深色'), ('c', '跟随系统')],
        value: 'c',
        onChanged: (_) {},
      );
      expect(model.widget, isA<OptionRow<String>>());
    });

    test('选项过多回落「右侧当前值 + 锚定下拉」行', () {
      final model = OptionModel<int>(
        title: '默认画质',
        values: [for (var i = 0; i < 15; i++) (i, '画质 $i')],
        value: 0,
        onChanged: (_) {},
      );
      expect(model.widget, isA<SelectRow<int>>());
    });

    test('长标签（>5 字）即使只有 3 项也回落下拉行', () {
      final model = OptionModel<int>(
        title: '音频响度均衡',
        values: const [(0, '禁用'), (1, '智能响度均衡'), (2, '动态压缩')],
        value: 0,
        onChanged: (_) {},
      );
      expect(model.widget, isA<SelectRow<int>>());
    });
  });

  group('SelectRow：右侧当前值 + 锚定下拉', () {
    const values = <(String, String)>[
      ('a', '选项甲'),
      ('b', '选项乙'),
      ('c', '选项丙'),
    ];

    testWidgets('右侧显示当前值，点开锚定下拉并选择生效', (tester) async {
      String value = 'a';
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) => SelectRow<String>(
              title: '测试下拉',
              values: values,
              value: value,
              onChanged: (v) => setState(() => value = v),
            ),
          ),
        ),
      );

      expect(find.text('测试下拉'), findsOneWidget);
      expect(find.text('选项甲'), findsOneWidget);
      // 当前值贴右（HyperOS 4 切换值控件：label 左、值 + 箭头右）。
      final rowRect = tester.getRect(find.byType(SelectRow<String>));
      final valueRect = tester.getRect(find.text('选项甲'));
      expect(valueRect.right, greaterThan(rowRect.right - 48));

      await tester.tap(find.text('测试下拉'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('选项乙'), findsOneWidget);
      // 锚定在行顶附近（非屏幕居中的模态弹窗）：弹层首项与行垂直重叠。
      final tokens = TeakTheme.of(tester.element(find.byType(SelectRow<String>)));
      final firstOption = find.byWidgetPredicate(
        (w) =>
            w is Text &&
            w.data == '选项甲' &&
            w.style?.color == tokens.colors.primary,
      );
      expect(firstOption, findsOneWidget);
      expect(tester.getRect(firstOption).top, lessThan(rowRect.bottom));

      await tester.tap(find.text('选项乙'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(value, 'b');
      expect(find.text('选项乙'), findsOneWidget);
      expect(find.text('选项甲'), findsNothing);
    });

    testWidgets('Esc 收起下拉且不改变当前值', (tester) async {
      var changed = false;
      await tester.pumpWidget(
        _wrap(
          SelectRow<String>(
            title: '测试下拉',
            values: values,
            value: 'a',
            onChanged: (_) => changed = true,
          ),
        ),
      );

      await tester.tap(find.text('测试下拉'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('选项乙'), findsOneWidget);

      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 500));
      await tester.pumpAndSettle();

      expect(changed, isFalse);
      expect(find.text('选项乙'), findsNothing);
    });

    testWidgets('禁用态不响应点击', (tester) async {
      var changed = false;
      await tester.pumpWidget(
        _wrap(
          SelectRow<String>(
            title: '测试下拉',
            values: values,
            value: 'a',
            enabled: false,
            onChanged: (_) => changed = true,
          ),
        ),
      );

      await tester.tap(find.text('测试下拉'));
      await tester.pump(const Duration(milliseconds: 300));
      expect(changed, isFalse);
      expect(find.text('选项乙'), findsNothing);
    });

    testWidgets('DropdownSelectRow：搜索按摘要过滤并渲染预览样式', (tester) async {
      await tester.pumpWidget(
        _wrap(
          DropdownSelectRow(
            title: '应用字体',
            valueText: '微软雅黑',
            searchHint: '搜索字体…',
            entries: [
              TeakDropdownEntry(
                items: [
                  TeakDropdownItem(
                    text: '微软雅黑',
                    summary: 'Microsoft YaHei',
                    selected: true,
                    textStyle: const TextStyle(fontFamily: 'Microsoft YaHei'),
                    onClick: () {},
                  ),
                  TeakDropdownItem(
                    text: '宋体',
                    summary: 'SimSun',
                    onClick: _noop,
                  ),
                ],
              ),
            ],
          ),
        ),
      );

      await tester.tap(find.text('应用字体'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('宋体'), findsOneWidget);
      expect(find.text('Microsoft YaHei'), findsOneWidget);
      final preview = find.byWidgetPredicate(
        (w) => w is Text && w.style?.fontFamily == 'Microsoft YaHei',
      );
      expect(preview, findsOneWidget);

      await tester.enterText(find.byType(TeakTextField), 'SimSun');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('宋体'), findsOneWidget);
      expect(find.text('微软雅黑'), findsOneWidget); // 行末当前值仍在（隐藏态保留占位）
    });
  });

  group('TeakDropdownMenu：超长列表懒加载与展开期条目刷新', () {
    testWidgets('超长列表懒加载：首屏只构建可视行', (tester) async {
      final entries = [
        TeakDropdownEntry(
          items: [
            for (var i = 0; i < 200; i++) TeakDropdownItem(text: '选项 $i'),
          ],
        ),
      ];
      await tester.pumpWidget(
        _wrap(
          TeakDropdownMenu(
            entries: entries,
            maxHeight: 416,
            child: const Text('打开'),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('选项 0'), findsOneWidget);
      expect(find.text('选项 199'), findsNothing);
    });

    testWidgets('展开期间条目更新（如字体扫描完成）会刷新弹层', (tester) async {
      var entries = [
        TeakDropdownEntry(
          items: const [TeakDropdownItem(text: '正在扫描系统字体…', enabled: false)],
        ),
      ];
      late StateSetter setOuter;
      await tester.pumpWidget(
        _wrap(
          StatefulBuilder(
            builder: (context, setState) {
              setOuter = setState;
              return TeakDropdownMenu(
                entries: entries,
                child: const Text('打开'),
              );
            },
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('正在扫描系统字体…'), findsOneWidget);

      setOuter(() {
        entries = [
          TeakDropdownEntry(
            items: const [TeakDropdownItem(text: '微软雅黑')],
          ),
        ];
      });
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 60));

      expect(find.text('正在扫描系统字体…'), findsNothing);
      expect(find.text('微软雅黑'), findsOneWidget);
    });
  });
}

void _noop() {}
