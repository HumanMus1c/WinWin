import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/theme/app_shell_metrics.dart';

/// 侧栏最小窗口高度回归（2026-12-19 实机反馈）：
///
/// 窗口最小高度此前固定 400，低于「标题条 32 + 侧栏内容 388」的 420，
/// 最小窗口下第 4/5 个导航项被窗口底边裁切。现最小高度由导航项数量推导
/// （见 `WindowStateController.minimumWindowSize`），本组用例锁定推导公式：
/// 每增加一个 TAB，所需内容高度按单个导航项占位块线性增长。
void main() {
  test('5 个导航项的侧栏内容高度 = 388（12 + 48 + 5×64 + 8）', () {
    expect(AppShellMetrics.railItemBlockHeight, 64);
    expect(AppShellMetrics.railMinContentHeight(5), 388);
  });

  test('导航项每增加一个，所需高度按单个占位块线性增长', () {
    final five = AppShellMetrics.railMinContentHeight(5);
    final six = AppShellMetrics.railMinContentHeight(6);
    final ten = AppShellMetrics.railMinContentHeight(10);
    expect(six - five, AppShellMetrics.railItemBlockHeight);
    expect(ten - five, AppShellMetrics.railItemBlockHeight * 5);
  });
}
