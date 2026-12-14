// 阶段3C 无头验收（源码语义不变量 + 动态互动条渲染不变量）。
//
// 断言口径（D2-A 语义不变量）：
//   ① 动态页/动态组件范围内禁止把 `outline` 当文本/图标色；
//   ② 动态范围（列表与详情）不使用分割线（`MiuixHorizontalDivider`）；
//   ③ 动态图片圆角统一取 `shapes.small`（12），不再散落 `Style.radiusSm`；
//   ④ 互动条（转发/评论/点赞）未激活态颜色 == `onSurfaceVariant`。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/common/widgets/dyn/dyn_action_bar.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/http/dyn.dart';
import 'package:winwin/theme/app_icons.dart';

import '../support/app_test_host.dart';

/// 阶段3C 覆盖范围。
const List<String> _stageScope = <String>[
  'lib/pages/dynamics',
  'lib/common/widgets/dyn',
];

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段3C·源码语义不变量', () {
    test('动态范围内不得用 outline 作前景色（非 outlineVariant）', () {
      final offenders = <String>[];
      final outline = RegExp(r'\.outline(?!Variant)\b');

      for (final dir in _stageScope) {
        final root = Directory(dir);
        expect(root.existsSync(), isTrue, reason: '范围目录不存在：$dir');
        for (final entity in root.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            if (outline.hasMatch(lines[i])) {
              offenders.add('${_rel(entity)}:${i + 1}');
            }
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'outline（#D9D9D9/#404040）是描边色，当文本/图标色会失去对比度；'
            '请改用 onSurfaceVariant。命中：$offenders',
      );
    });

    test('动态范围（列表与详情）不使用分割线', () {
      final offenders = <String>[];
      for (final dir in _stageScope) {
        for (final entity in Directory(dir).listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          if (entity.readAsStringSync().contains('MiuixHorizontalDivider(')) {
            offenders.add(_rel(entity));
          }
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: 'HyperOS 动态页以间距分组，不使用通栏分割线：$offenders',
      );
    });

    test('动态图片圆角统一为 shapes.small（12）', () {
      final source = File('lib/pages/dynamics/view.dart').readAsStringSync();
      expect(
        source.contains('Style.radiusSm'),
        isFalse,
        reason: '动态图片圆角应统一取 shapes.small（12），不再使用 6dp 的 Style.radiusSm',
      );
      final tokens = AppThemeHost.tokensFor(Brightness.light);
      expect(tokens.shapes.small.x, 12);
    });
  });

  group('阶段3C·渲染不变量', () {
    testWidgets('DynActionBar 未激活态颜色取 onSurfaceVariant', (tester) async {
      final item = DynItemModel(
        id: 'dyn-1',
        type: 'DYNAMIC_TYPE_DRAW',
        stat: DynStat(repost: 1, comment: 2, like: 3),
      );

      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 320,
              child: DynActionBar(item: item),
            ),
          ),
        ),
      );
      await tester.pump();

      final cs = AppThemeHost.tokensFor(Brightness.light).colors;
      final icons = tester.widgetList<AppIcon>(
        find.descendant(
          of: find.byType(DynActionBar),
          matching: find.byType(AppIcon),
        ),
      );
      expect(icons, hasLength(3), reason: '互动条应有转发/评论/点赞三个图标');
      for (final icon in icons) {
        expect(icon.color, cs.onSurfaceVariant, reason: '互动条图标未使用次要文字色');
      }

      final texts = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(DynActionBar),
          matching: find.byType(Text),
        ),
      );
      expect(texts, hasLength(3));
      for (final text in texts) {
        expect(text.style?.color, cs.onSurfaceVariant,
            reason: '互动条计数未使用次要文字色');
      }
    });
  });
}
