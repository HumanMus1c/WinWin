import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/core/diagnostics/stall_watchdog.dart';

void main() {
  group('isSleepResumeGap', () {
    test('正常 2s 轮询与轻微调度抖动不视为睡眠', () {
      expect(isSleepResumeGap(2000, 2000), isFalse);
      expect(isSleepResumeGap(2600, 2000), isFalse);
      expect(isSleepResumeGap(4000, 2000), isFalse);
    });

    test('S3 睡眠唤醒墙钟跳变识别为睡眠而非 UI 停摆', () {
      // 2026-12-22 15:41→15:48 实机取证：墙钟 +420497ms，工作态时钟仅 +2s。
      expect(isSleepResumeGap(421000, 2000), isTrue);
      // 隔夜休眠（11:30 实测 +35950000ms）。
      expect(isSleepResumeGap(35950000, 2000), isTrue);
    });

    test('墙钟回拨（校时）不视为睡眠', () {
      expect(isSleepResumeGap(-30000, 2000), isFalse);
    });
  });

  test('看门狗计时使用工作态单调时钟且自愈走硬终止', () {
    final src = File('lib/core/diagnostics/stall_watchdog.dart')
        .readAsStringSync()
        .replaceAll('\r\n', '\n');
    // 心跳 / 帧计时不得再用 DateTime.now() 墙钟（睡眠会跳变）。
    expect(src.contains('QueryUnbiasedInterruptTime'), isTrue);
    expect(src.contains('_nowMs()'), isTrue);
    // 自愈重启不得再用 exit(0)（引擎 D3D 析构崩溃 + 单实例锁滞留）。
    expect(src.contains('hardTerminateProcess()'), isTrue);
  });
}
