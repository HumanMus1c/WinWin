import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart' show TeakTheme, MiuixGlassIconButton, MiuixIconButton, MiuixPressable, MiuixPressFeedbackType;

import 'package:winwin/common/widgets/miuix_frosted_surface.dart';
import 'package:winwin/core/input/app_search_scope.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_glass.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/app_motion.dart';
import 'package:winwin/theme/app_shell_metrics.dart';
import 'components/frosted_bottom_bar.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/app_chrome.dart';

/// 宽屏断点（双形态开关开启时：≥ 此宽度启用侧边 [AppNavRail]，否则底部
/// 浮动栏；当前单形态策略下恒走侧栏，见 [AppShellMetrics.compactFormEnabled]）。
const double kRailBreakpoint = AppShellMetrics.railBreakpoint;

/// 主导航壳层 — PiliPlus 三槽位架构（sideBar / bottomNav / body）。
///
/// 双形态开关开启时：宽屏（≥ [kRailBreakpoint]）显示左侧 [AppNavRail]，
/// 窄屏显示底部 [FrostedBottomBar]（滚动联动隐藏）。**2026-12-19 起窄屏
/// 形态已停用**（[AppShellMetrics.compactFormEnabled] = false）：恒走宽屏
/// 侧栏，底部栏分支代码与交互保留，仅不再参与窗口宽度判定。
class MainLayout extends StatefulWidget {
  const MainLayout({
    super.key,
    required this.currentIndex,
    required this.onSelect,
    required this.body,
  });

  /// 当前选中的导航项索引（对应 [navDestinations]）。
  final int currentIndex;

  /// 切换导航项回调。
  final ValueChanged<int> onSelect;

  /// 主体内容（通常为 [IndexedStack]）。
  final Widget body;

  @override
  State<MainLayout> createState() => _MainLayoutState();
}

class _MainLayoutState extends State<MainLayout> {
  /// 底部栏是否可见（滚动联动）。
  final ValueNotifier<bool> _bottomBarVisible = ValueNotifier<bool>(true);

  /// 上一次滚动偏移，用于判断方向。
  double _lastOffset = 0;

  /// 同方向累计位移。
  ///
  /// 滚轮改为平滑补间后，单帧位移只有几像素（高刷屏更小），不能再按
  /// 「单帧 delta > 4」判断方向；改为同方向累计超过 [_directionThreshold]
  /// 才动作，方向翻转时清零，避免来回微调时底栏反复滑动。
  double _accumulated = 0;

  static const double _directionThreshold = 12;

  @override
  void dispose() {
    _bottomBarVisible.dispose();
    super.dispose();
  }

  bool _onScroll(ScrollNotification n) {
    if (!n.metrics.hasPixels) return false;
    final offset = n.metrics.pixels;
    final delta = offset - _lastOffset;
    _lastOffset = offset;

    if (offset <= 0) {
      _accumulated = 0;
      _bottomBarVisible.value = true;
      return false;
    }
    if (delta.abs() < 0.01) return false;
    if ((_accumulated > 0) != (delta > 0)) {
      _accumulated = 0;
    }
    _accumulated += delta;

    if (_accumulated >= _directionThreshold) {
      _accumulated = 0;
      _bottomBarVisible.value = false; // 向下滚 → 隐藏
    } else if (_accumulated <= -_directionThreshold) {
      _accumulated = 0;
      _bottomBarVisible.value = true; // 向上滚 → 显示
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        // 单形态策略：开关关闭时恒走宽屏侧栏（窄屏底部栏分支保留供回退）。
        final wide = !AppShellMetrics.compactFormEnabled ||
            constraints.maxWidth >= kRailBreakpoint;
        return Row(
          children: [
            if (wide)
              AppNavRail(
                currentIndex: widget.currentIndex,
                onSelect: widget.onSelect,
              ),
            Expanded(
              child: Stack(
                children: [
                  NotificationListener<ScrollNotification>(
                    onNotification: _onScroll,
                    child: widget.body,
                  ),
                  // 阶段5d-L3：M3 底栏分支已移除，毛玻璃浮动底栏恒用。
                  // 单形态策略下本分支不再构建（代码保留，供开关恢复双形态）。
                  if (AppShellMetrics.compactFormEnabled && !wide)
                    Positioned(
                      left: 0,
                      right: 0,
                      bottom: 0,
                      child: ValueListenableBuilder<bool>(
                        valueListenable: _bottomBarVisible,
                        builder: (context, visible, child) =>
                            AnimatedSlide(
                          offset: visible ? Offset.zero : const Offset(0, 1.4),
                          duration: AppMotionTokens.bottomBarSlide,
                          curve: Curves.easeOutCubic,
                          child: child,
                        ),
                        child: FrostedBottomBar(
                          currentIndex: widget.currentIndex,
                          onSelect: widget.onSelect,
                        ),
                      ),
                    ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }
}

/// 桌面侧边导航栏 — 宽屏启用（HyperOS 玻璃壳层 · 阶段 2A）。
///
/// 顶部为玻璃搜索键，中部为导航项（选中态品牌粉 pill），背景使用
/// [MiuixFrostedSurface] 全宽档。侧栏位于 Row 布局内、背后是页底而非
/// 滚动内容，因此以「亮面玻璃」（半透明 + 高光描边）为主，不做额外叠层。
class AppNavRail extends StatelessWidget {
  const AppNavRail({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  void _openSearch(BuildContext context) {
    openSearchPage(context);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    const chrome = AppChrome.miuix;

    return SafeArea(
      child: Container(
        width: AppShellMetrics.railWidth,
        foregroundDecoration: BoxDecoration(
          border: Border(
            right: BorderSide(
              color: cs.outlineVariant.withValues(alpha: 0.3),
              width: 0.5,
            ),
          ),
        ),
        child: MiuixFrostedSurface(
          borderRadius: 0,
          outline: false,
          shadow: false,
          color: tokens.isDark ? cs.surfaceContainer : cs.surface,
          surfaceAlpha: tokens.isDark
              ? AppGlassTokens.floatingSurfaceAlphaDark
              : AppGlassTokens.floatingSurfaceAlphaLight,
          blurSigma: AppGlassTokens.topBarBlurSigma,
          child: Column(
            children: [
              // 顶部内距与底部内距均取 [AppShellMetrics] 常量：
              // 最小窗口高度由同一组 Token 推导（见 railMinContentHeight）。
              const SizedBox(height: AppShellMetrics.railTopPadding),
              AppMaterialNotifier.advanced.value
                  ? MiuixGlassIconButton(
                      onPressed: () => _openSearch(context),
                      inheritTopBarMaterial: false,
                      size: AppShellMetrics.searchButtonSize,
                      tooltip: '搜索',
                      child: AppIcon(
                        AppIcons.search(),
                        size: 20,
                        color: cs.onSurface,
                      ),
                    )
                  : MiuixIconButton(
                      onPressed: () => _openSearch(context),
                      child: AppIcon(
                        AppIcons.search(),
                        size: 20,
                        color: cs.onSurface,
                      ),
                    ),
              Expanded(
                child: Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: navDestinations.asMap().entries.map((entry) {
                      final i = entry.key;
                      final d = entry.value;
                      final selected = i == currentIndex;
                      final color =
                          selected ? cs.primary : cs.onSurfaceVariant;
                      return Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: AppShellMetrics.railItemGap,
                        ),
                        child: MiuixPressable(
                          feedbackType: MiuixPressFeedbackType.sink,
                          sinkAmount: 0.98,
                          // 按压/悬停遮罩随导航项圆角，与选中 pill 指示器同口径。
                          borderRadius:
                              BorderRadius.circular(chrome.pillRadius),
                          onPressed: () => onSelect(i),
                          child: SizedBox(
                            width: AppShellMetrics.railItemWidth,
                            height: AppShellMetrics.railItemHeight,
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 14, vertical: 4),
                                  decoration: BoxDecoration(
                                    color: selected
                                        ? cs.primary.withValues(alpha: 0.12)
                                        : AppColors.transparent,
                                    borderRadius: BorderRadius.circular(
                                        chrome.pillRadius),
                                  ),
                                  child: NavDestinationIcon(
                                    destination: d,
                                    selected: selected,
                                    size: 24,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                // 导航标签是壳层 chrome：150% 文本缩放会撑破 56dp
                                // 导航项（实测底部溢出 1px），按 1.2× 封顶并省略。
                                MediaQuery.withClampedTextScaling(
                                  maxScaleFactor: 1.2,
                                  child: Text(
                                    d.label,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: TextStyle(
                                      color: color,
                                      fontSize: AppFontSizes.labelMedium,
                                      // 固定行高：中文字体默认行高较大（≈2.0×），
                                      // 会使 56px 导航项底部溢出 2px。
                                      height: 1.25,
                                      fontWeight: selected
                                          ? FontWeight.w600
                                          : FontWeight.normal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    }).toList(),
                  ),
                ),
              ),
              const SizedBox(height: AppShellMetrics.railBottomPadding),
            ],
          ),
        ),
      ),
    );
  }
}
