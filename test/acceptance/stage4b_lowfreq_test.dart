// 阶段4B 无头验收：低频页扫尾。
//
// 断言口径：
//   ① 低频页范围内禁止 `outline` 作前景色（全库 3F 已归零，这里防回退）；
//   ② 低频页 UI 不得硬编码色值——仅允许 `member_space_page`（粉丝牌等级数据色）
//      与 `live_room_page`（直播状态/粉丝牌数据色）两处**数据语义**例外；
//   ③ 低频页共用空态组件 `AppEmptyState` 在 150% 文本缩放下不溢出。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/ui/components/app_empty_state.dart';

import '../support/app_test_host.dart';

/// 承担业务数据色的文件（非 UI Token 可表达：粉丝牌等级、直播状态）。
const Set<String> _dataColorWhitelist = <String>{
  'lib/pages/member/member_space_page.dart',
  'lib/pages/live/live_room_page.dart',
};

const List<String> _lowFrequencyDirs = <String>[
  'lib/pages/search',
  'lib/pages/member',
  'lib/pages/article',
  'lib/pages/bangumi',
  'lib/pages/live',
  'lib/pages/fav',
  'lib/pages/history',
  'lib/pages/download',
  'lib/pages/onboarding',
  'lib/pages/toview',
  'lib/pages/hot',
  'lib/pages/rcmd',
  'lib/pages/pgc',
];

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段4B·低频页源码不变量', () {
    test('低频页不得用 outline 作前景色', () {
      final offenders = <String>[];
      final outline = RegExp(r'(?:cs|\.colors)\.outline(?!Variant)');

      for (final dir in _lowFrequencyDirs) {
        final root = Directory(dir);
        if (!root.existsSync()) continue;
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
        reason: '低频页仍有 outline 前景色（应使用 onSurfaceVariant）：$offenders',
      );
    });

    test('低频页 UI 不得硬编码色值（数据色白名单除外）', () {
      final offenders = <String>[];
      final hardcoded = RegExp(r'Color\(0x');

      for (final dir in _lowFrequencyDirs) {
        final root = Directory(dir);
        if (!root.existsSync()) continue;
        for (final entity in root.listSync(recursive: true)) {
          if (entity is! File || !entity.path.endsWith('.dart')) continue;
          final path = _rel(entity);
          if (_dataColorWhitelist.contains(path)) continue;
          final lines = entity.readAsLinesSync();
          for (var i = 0; i < lines.length; i++) {
            if (hardcoded.hasMatch(lines[i])) {
              offenders.add('$path:${i + 1}');
            }
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: '低频页出现硬编码色值（应取 Token）：$offenders',
      );
    });
  });

  group('阶段4B·低频页渲染不变量', () {
    testWidgets('AppEmptyState 在 150% 文本缩放下不溢出', (tester) async {
      await tester.binding.setSurfaceSize(const Size(360, 640));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          const MediaQuery(
            data: MediaQueryData(textScaler: TextScaler.linear(1.5)),
            child: Center(
              child: SizedBox(
                width: 320,
                child: AppEmptyState(
                  title: '这里还没有内容，去逛逛别的地方吧',
                  subtitle: '搜索、收藏、历史与下载页面共用同一空态组件，'
                      '长文案用于触发 150% 缩放下的换行压力测试',
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      expect(tester.takeException(), isNull, reason: '150% 文本缩放出现溢出');
      expect(find.textContaining('这里还没有内容'), findsOneWidget);
    });
  });
}
