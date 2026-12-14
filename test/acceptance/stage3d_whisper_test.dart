// 阶段3D 无头验收（源码语义不变量 + 已读广播契约）。
//
// 断言口径（D2-A 语义不变量）：
//   ① 消息页范围内禁止把 `outline` 当文本/图标色；
//   ② 会话列表行使用白卡（`MiuixCard` 显式 `cs.surface`）；
//   ③ 消息页顶栏走 `AppTopBarSurface`（玻璃材质单一来源）；
//   ④ 已读阈值/部分已读广播逻辑保持不变（10 → 6 → 0 递减，重复进度不重复通知）。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/pages/whisper/session/session_read_state.dart';

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段3D·源码语义不变量', () {
    test('消息页范围内不得用 outline 作前景色（非 outlineVariant）', () {
      final offenders = <String>[];
      final outline = RegExp(r'\.outline(?!Variant)\b');

      final root = Directory('lib/pages/whisper');
      expect(root.existsSync(), isTrue, reason: '消息页目录不存在');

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
            '请改用 onSurfaceVariant。命中：$offenders',
      );
    });

    test('会话列表行使用白卡（MiuixCard 显式 cs.surface）', () {
      final source = File('lib/pages/whisper/session/session_list_section.dart')
          .readAsStringSync();
      expect(
        source.contains('MiuixCardColors('),
        isTrue,
        reason: '会话行卡片应显式指定 HyperOS 白卡配色，而非依赖库默认值',
      );
      expect(
        RegExp(r'color:\s*cs\.surface').hasMatch(source),
        isTrue,
        reason: '会话行卡片底色应取 cs.surface（白卡）',
      );
    });

    test('消息页顶栏走 AppTopBarSurface', () {
      final source = File('lib/pages/whisper/view.dart').readAsStringSync();
      expect(
        source.contains('AppTopBarSurface('),
        isTrue,
        reason: '消息页顶栏必须复用 AppTopBarSurface（与首页同源的玻璃材质）',
      );
    });
  });

  group('阶段3D·已读逻辑不变量', () {
    test('部分已读 10→6→0 递减广播，重复进度不重复通知', () {
      final state = SessionReadState.instance;
      var notifications = 0;
      void listener() => notifications++;
      state.addListener(listener);
      addTearDown(() => state.removeListener(listener));

      // 置一个基线（与用例目标会话不同，确保后续三次均产生通知）。
      state.markProgress(
        talkerId: -1,
        sessionType: 0,
        ackSeqno: 0,
        maxSeqno: 0,
        unreadRemaining: 0,
      );
      notifications = 0;

      state.markProgress(
        talkerId: 7001,
        sessionType: 1,
        ackSeqno: 10,
        maxSeqno: 20,
        unreadRemaining: 10,
      );
      state.markProgress(
        talkerId: 7001,
        sessionType: 1,
        ackSeqno: 14,
        maxSeqno: 20,
        unreadRemaining: 6,
      );
      state.markProgress(
        talkerId: 7001,
        sessionType: 1,
        ackSeqno: 20,
        maxSeqno: 20,
        unreadRemaining: 0,
      );

      expect(notifications, 3, reason: '每次进度变化都应广播一次');
      expect(state.unreadRemaining, 0);

      // 相同进度重复上报：列表不应被无意义刷新。
      state.markProgress(
        talkerId: 7001,
        sessionType: 1,
        ackSeqno: 20,
        maxSeqno: 20,
        unreadRemaining: 0,
      );
      expect(notifications, 3, reason: '重复进度不应重复通知');
    });
  });
}
