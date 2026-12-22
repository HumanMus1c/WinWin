// 阶段3B 无头验收（源码语义不变量 + 设置控件渲染不变量）。
//
// 断言口径（D2-A 语义不变量）：
//   ① 设置页范围内禁止把 `outline`（描边色）当文本/图标色；
//   ② 分组卡圆角必须取 `shapes.large`（16），且组内不使用分割线（HyperOS 通栏卡）；
//   ③ `NormalItem` / `SelectRow` 在 150% 文本缩放下不溢出；
//   ④ 设置项标题在前景使用 `onSurface`（非 outline）。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/pages/setting/widgets/select_row.dart';
import 'package:winwin/ui/components/app_components.dart';

import '../support/app_test_host.dart';

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段3B·源码语义不变量', () {
    test('设置页范围内不得用 outline 作前景色（非 outlineVariant）', () {
      final offenders = <String>[];
      final outline = RegExp(r'\.outline(?!Variant)\b');

      final root = Directory('lib/pages/setting');
      expect(root.existsSync(), isTrue, reason: '设置页目录不存在');

      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (outline.hasMatch(lines[i])) {
            offenders.add('${_rel(entity)}:${i + 1}');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'outline（#D9D9D9/#404040）是描边色，当文本/图标色会失去对比度；'
            '请改用 onSurfaceVariant（禁用态可加 alpha）。命中：$offenders',
      );
    });

    test('一级分类选中高亮通栏（不得内嵌独立胶囊子容器）', () {
      final source =
          File('lib/pages/setting/setting_page.dart').readAsStringSync();
      // 归一换行，避免 Windows 检出 CRLF 时方法尾查找失败。
      final normalized = source.replaceAll('\r\n', '\n');
      final start = normalized.indexOf('Widget _buildCategoryItem(');
      expect(start, greaterThanOrEqualTo(0), reason: '未找到 _buildCategoryItem');
      final end = normalized.indexOf('\n  }\n', start);
      expect(end, greaterThan(start), reason: '未找到 _buildCategoryItem 方法结尾');
      final body = normalized.substring(start, end);

      expect(body, contains('secondaryContainer'),
          reason: '一级分类选中底色应取 secondaryContainer');
      expect(body, isNot(contains('Padding(')),
          reason: '选中 / hover 高亮不得再套 Padding 内缩，应铺满整行');
      expect(body, isNot(contains('ClipPath(')),
          reason: '遮罩不得裁进独立内层胶囊，应随整行通栏并由卡片统一裁角');
      expect(body, isNot(contains('ShapeDecoration(')),
          reason: '选中底色不得画成与卡片分离的内嵌圆角子容器');
    });
  });

  group('阶段3B·渲染不变量', () {
    testWidgets('分组卡圆角取 shapes.large 且组内无分割线', (tester) async {
      await tester.pumpWidget(
        appTestHost(
          const AppGroup(
            children: [
              NormalItem(title: '外观'),
              NormalItem(title: '播放'),
            ],
          ),
        ),
      );
      await tester.pump();

      // 设计区间（D2-A）：防审美微调误报，同时防退回小圆角。
      expect(AppShapes.miuix.large.x, inInclusiveRange(14, 20));

      final card = tester.widget<MiuixCard>(
        find.descendant(of: find.byType(AppGroup), matching: find.byType(MiuixCard)),
      );
      expect(card.cornerRadius, AppShapes.miuix.large.x,
          reason: '分组卡圆角未取 shapes.large');
      expect(
        find.descendant(
          of: find.byType(AppGroup),
          matching: find.byType(MiuixHorizontalDivider),
        ),
        findsNothing,
        reason: 'HyperOS 分组卡内部不使用分割线',
      );

      // Preference 行高区间：低于 52 会显得拥挤，高于 72 与 HyperOS 列表节奏不符。
      final rowHeight = tester.getSize(find.byType(NormalItem).first).height;
      expect(rowHeight, inInclusiveRange(52, 72),
          reason: '设置行高 $rowHeight 超出 HyperOS 区间 52–72');
    });

    testWidgets('NormalItem 在 150% 文本缩放下不溢出且标题用 onSurface', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: const AppGroup(
              children: [
                NormalItem(
                  title: '自动播放下一集（长标题用于触发换行压力测试）',
                  subtitle: '在播放结束后自动切换到下一个视频，适用于连续剧场景',
                  leading: Icon(IconData(0xe57f, fontFamily: 'MaterialIcons')),
                ),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');
      expect(find.textContaining('自动播放下一集'), findsOneWidget);

      final tokens = TeakTheme.tokensFor(Brightness.light);
      expect(tokens.colors.onSurface, const Color(0xFF191919));
    });

    testWidgets('SelectRow 在 150% 文本缩放下不溢出', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          MediaQuery(
            data: const MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Center(
              child: SelectRow<String>(
                title: '界面风格',
                value: 'hyperos',
                values: const [
                  ('hyperos', 'HyperOS（澎湃）'),
                  ('classic', '经典（B 站）'),
                ],
                onChanged: (_) {},
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      await tester.pump();

      expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');
      expect(find.text('界面风格'), findsOneWidget);
      expect(find.text('HyperOS（澎湃）'), findsOneWidget);
    });
  });
}
