// 阶段3A 无头验收（源码语义不变量 + widget 渲染不变量）。
//
// 与 `integration_test/acceptance/stage3a_home_test.dart`（实机）分层：
// - 本文件跑 `flutter test`，无窗口、毫秒级，负责「规范/语义」约束；
// - 实机用例负责「真实窗口 + 真实 GPU」的端到端链路。
//
// 断言口径（D2-A 语义不变量）：
//   ① 阶段范围内禁止把 `outline`（描边色）当文本/图标色使用；
//   ② 视频卡封面圆角必须与卡片轮廓同源（`shapes.large`），且落在设计区间；
//   ③ 徽章语义色必须绑定 Token（已关注=粉容器、会员=品牌粉、弱描边文字=次要文字）。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/common/widgets/video_card/video_card_adapter.dart';
import 'package:winwin/common/widgets/video_card/video_card_v.dart';
import 'package:winwin/core/shell/app_theme_host.dart';

import '../support/app_test_host.dart';

/// 阶段3A 覆盖范围（首页 + 视频卡）。
const List<String> _stageScope = <String>[
  'lib/ui/home',
  'lib/common/widgets/video_card',
];

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段3A·源码语义不变量', () {
    test('阶段范围内不得用 outline 作前景色（非 outlineVariant）', () {
      final offenders = <String>[];
      final outline = RegExp(r'\.outline(?!Variant)\b');

      for (final dir in _stageScope) {
        final root = Directory(dir);
        expect(root.existsSync(), isTrue, reason: '范围目录不存在：$dir');
        for (final entity in root.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          if (outline.hasMatch(entity.readAsStringSync())) {
            offenders.add(_rel(entity));
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'outline 是描边色（#D9D9D9/#404040），当文本/图标色会失去对比度；'
            '请改用 onSurfaceVariant。命中：$offenders',
      );
    });

    test('视频卡封面圆角与卡片轮廓同源（shapes.large）', () {
      final source = File('lib/common/widgets/video_card/video_card_v.dart')
          .readAsStringSync();
      expect(
        source.contains('final radius = shapes.large;'),
        isTrue,
        reason: '封面圆角必须取 shapes.large，避免与 MiuixCard 轮廓（16）错位',
      );
    });
  });

  group('阶段3A·渲染不变量', () {
    testWidgets('VideoCardV 封面裁剪圆角 == tokens.shapes.large', (tester) async {
      await tester.binding.setSurfaceSize(const Size(420, 420));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          const SizedBox(
            width: 320,
            height: 320,
            child: VideoCardV(
              videoItem: VideoCardData(title: '验收标题', ownerName: 'UP'),
              shrinkWrap: true,
            ),
          ),
        ),
      );
      await tester.pump();

      final tokens = AppThemeHost.tokensFor(Brightness.light);
      // 设计区间（D2-A）：避免把审美微调误判为回归，同时防止退回小圆角。
      expect(tokens.shapes.large.x, inInclusiveRange(14, 20));

      final clipper = find.descendant(
        of: find.byType(VideoCardV),
        matching: find.byType(ClipRRect),
      );
      expect(clipper, findsWidgets, reason: '封面缺少圆角裁剪');

      final expected = BorderRadius.all(tokens.shapes.large);
      final matched = clipper.evaluate().any(
            (e) => (e.widget as ClipRRect).borderRadius == expected,
          );
      expect(matched, isTrue, reason: '封面圆角未使用 tokens.shapes.large');
    });

    testWidgets('PBadge 语义色绑定 Token', (tester) async {
      await tester.pumpWidget(
        appTestHost(
          const Column(
            children: [
              PBadge(text: '已关注', type: PBadgeType.followed),
              PBadge(text: '大会员', type: PBadgeType.vip),
            ],
          ),
        ),
      );
      await tester.pump();

      final tokens = AppThemeHost.tokensFor(Brightness.light);
      final cs = tokens.colors;
      final badges = find.byType(PBadge);
      expect(badges, findsNWidgets(2));

      final colors = tester
          .widgetList<Container>(
            find.descendant(of: badges, matching: find.byType(Container)),
          )
          .map((c) => c.decoration)
          .whereType<BoxDecoration>()
          .map((d) => d.color)
          .toList();

      expect(colors, contains(cs.primaryContainer), reason: '已关注徽章应为粉容器');
      expect(colors, contains(cs.primary), reason: '会员徽章应为品牌粉');
    });
  });
}
