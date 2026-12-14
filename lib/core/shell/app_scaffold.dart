import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart' show MiuixMotion, MiuixScaffold;
// 过渡期依赖（B7 摘除 material_ui 时替换为 miuix 表面容器）：
// 骨架必须提供 Material 祖先，见下方 [_AppScaffoldState] 注释。

import 'package:winwin/theme/app_motion.dart';

import 'app_theme_host.dart';
import 'app_transparent_host.dart';

/// 页面骨架替身（取代 Material `Scaffold`）。
///
/// 基于 flutter_miuix [MiuixScaffold]（纯 widgets 层实现，自带
/// topBar/bottomBar/FAB/floatingToolbar/snackbarHost/popupHost 槽位与
/// 窗口内边距换算）；本类只补项目口径的默认值：
/// - 背景默认取 [AppTokens] 的 `colors.background`（可由 [backgroundColor] 覆盖）；
/// - **顶部安全行**（[reserveTopStrip]）：每个页面顶部预留一行（高度 = 此前的紧凑标题栏
///   高度 [topStripHeight]）作为安全区域，避免内容贴顶；
/// - 顶部安全行右侧承载 [actions]（原顶栏操作按钮的落点）。
///
/// 2026-10-08 起项目去除页面标题栏，由上述安全行取代；
/// **根页面**（一级页面）传入 [title]，安全行即显示页面标题，并可随滚动收缩。
///
/// **返回按钮自 2026-10-21 起由壳层单实例承担**（见 `global_back_button.dart`）：
/// 不再属于本骨架——它挂在 Navigator 之上、位置固定、仅按路由栈深显隐，故既不
/// 跟随页面转场动画、也不会在返回根页面后残留。需要覆盖观感/行为的页面用
/// `BackButtonOwner` 声明规格；**不需要返回按钮的页面**声明 `BackButtonSpec.hidden`。
class AppScaffold extends StatefulWidget {
  const AppScaffold({
    super.key,
    this.topBar,
    this.bottomBar,
    this.floatingActionButton,
    this.snackbarHost,
    this.popupHost,
    this.backgroundColor,
    this.title,
    this.reserveTopStrip = true,
    this.collapsible = true,
    this.actions,
    this.overlayBuilder,
    required this.body,
  });

  /// 顶部安全行高度（= 此前的紧凑标题栏高度口径）。
  static const double topStripHeight = 50;

  /// 顶栏（通常为 MiuixTopAppBar 或页面自绘顶栏）。
  ///
  /// 2026-10-08 起项目**默认不再使用页面标题栏**（窗口标题条 + 左侧导航已表达位置），
  /// 仅保留槽位供个别必需场景（如分类 Tab 栏）使用。
  final Widget? topBar;

  /// 底栏。
  final Widget? bottomBar;

  /// 浮动按钮。
  final Widget? floatingActionButton;

  /// Toast/Snackbar 宿主槽位。
  final Widget? snackbarHost;

  /// 弹层宿主槽位（MiuixOverlayDialog 等）。
  final Widget? popupHost;

  /// 背景色；null 时取当前 Token 的应用背景色。
  final Color? backgroundColor;

  /// 页面标题（**根页面**传入）：显示在顶部安全行左侧。
  final String? title;

  /// 是否预留顶部安全行（内嵌在别的页面里的子页面可关掉）。
  final bool reserveTopStrip;

  /// 顶部安全行是否随滚动收缩（向下滚动收起、向上滚动展开，Miuix 顶栏行为）。
  final bool collapsible;

  /// 顶部安全行右侧的操作区（刷新/清空/分享等）。
  final List<Widget>? actions;

  /// 页面内容**之上**的一层浮层（可空；默认 null = 行为零变化）。
  ///
  /// 构造参数 [stripCollapsed] 回传「顶部安全行当前是否已收起」，供页面把自身
  /// 浮层与安全行高度对齐——首页搜索态需要把顶栏扩充块贴在安全行之下，并对
  /// **含安全行在内**的整页背景加压暗遮罩（安全行在本层之下，页内 body 的
  /// Stack 覆盖不到它，故需骨架提供这一层）。
  final Widget Function(BuildContext context, bool stripCollapsed)?
  overlayBuilder;

  /// 页面主体。
  final Widget body;

  @override
  State<AppScaffold> createState() => _AppScaffoldState();
}

class _AppScaffoldState extends State<AppScaffold> {
  /// 收起阈值：越过该滚动位置才收起（顶部附近不收起，避免刚滚动就抽动）。
  static const double _collapseAfter = 96;

  /// 展开阈值：回到顶部附近立即展开。
  static const double _expandBelow = 24;

  /// 回滚滞回：收起后至少向上回滚该距离才展开。
  ///
  /// 不能按「单帧 delta 方向」判断：平滑滚动后单帧位移只有几像素，且用户
  /// 来回微调滚轮时方向频繁翻转，会让安全行反复收起/展开（顶栏高度变化又会
  /// 改变滚动视口 ⇒ 内容与滑块一起抖）。
  static const double _expandHysteresis = 120;

  bool _collapsed = false;

  /// 收起发生时的滚动位置：展开滞回的锚点。
  double? _collapsedAt;

  bool _onScroll(ScrollNotification notification) {
    if (!widget.collapsible || widget.title == null || !widget.reserveTopStrip) {
      return false;
    }
    if (notification is! ScrollUpdateNotification) {
      if (notification is ScrollEndNotification &&
          notification.metrics.pixels <= 0 &&
          _collapsed) {
        setState(() {
          _collapsed = false;
          _collapsedAt = null;
        });
      }
      return false;
    }
    final delta = notification.scrollDelta ?? 0;
    if (delta == 0) return false;
    final pixels = notification.metrics.pixels;

    if (!_collapsed) {
      if (delta > 0 && pixels > _collapseAfter) {
        _collapsedAt = pixels;
        setState(() => _collapsed = true);
      }
      return false;
    }

    final anchor = _collapsedAt ?? pixels;
    if (pixels <= _expandBelow || pixels < anchor - _expandHysteresis) {
      setState(() {
        _collapsed = false;
        _collapsedAt = null;
      });
    }
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    return MiuixScaffold(
      topBar: widget.topBar,
      bottomBar: widget.bottomBar,
      floatingActionButton: widget.floatingActionButton,
      snackbarHost: widget.snackbarHost,
      popupHost: widget.popupHost,
      containerColor: widget.backgroundColor ?? tokens.colors.background,
      content: (EdgeInsets padding) {
        final actions = widget.actions;
        final hasActions = actions != null && actions.isNotEmpty;
        // B5-3 起骨架改用纯 widgets 实现的 MiuixScaffold，树上不再有 Material
        // 祖先；Material 系控件（TextField/InkWell/ListTile 等）要求有 Material
        // 祖先，否则整页红屏（2026-10-09 视频/专栏/空间/会话页回归，祖先链实测
        // MiuixScaffold→AppScaffold 之上无 Material）。此处统一补一层透明
        // Material（复用 session_list_section.dart 成熟模式），各页无需重复处理。
        // 2026-10-09 收口-3：透明 Material 上提包裹整块 content（含顶部安全行）——
        // 安全行 actions 槽位常放 IconButton/TextButton，之前在 Material 之外，
        // 当日崩溃日志实锤 41 起 No-Material + 16 起 release-hover 空崩
        //（history 清空按钮等，见 docs/B6-2d 后续 Material 祖先复盘）。透明层
        // 视觉零变化，仅补祖先。
        // B7-c7 第二批：material_ui 退役，透明 Material → [AppTransparentHost]
        //（等价"Material 祖先 + 默认文本样式"，见 app_transparent_host.dart 复刻依据）。
        final body = widget.body;
        Widget materialOf(Widget child) => AppTransparentHost(child: child);
        if (!widget.reserveTopStrip) {
          return Padding(padding: padding, child: materialOf(body));
        }
        final title = widget.title;
        // 安全行只承载**根页面标题**（左）与页面操作（右）。
        // 二级页的返回按钮自 2026-10-21 起上提为壳层单实例（单例、固定位、仅按
        // 栈深显隐，不随页面转场动画进出，见 global_back_button.dart）——本骨架
        // 不再在安全行内渲染返回键（曾致「回根页面残留返回按钮」与「按钮跟随转场」）。
        final strip = Row(
          children: [
            const SizedBox(width: 8),
            if (title != null) ...[
              const SizedBox(width: 16),
              Text(
                title,
                style: tokens.text.titleMedium?.copyWith(
                  fontWeight: FontWeight.w600,
                  color: tokens.colors.onSurface,
                ),
              ),
            ],
            const Spacer(),
            if (hasActions) ...actions,
            const SizedBox(width: 8),
          ],
        );
        final overlayBuilder = widget.overlayBuilder;
        return Padding(
          padding: padding,
          child: materialOf(
            Stack(
              children: [
                Column(
                  children: [
                    // 安全行：向下滚动收起、向上滚动展开（Miuix 顶栏收缩行为）。
                    ClipRect(
                      child: AnimatedContainer(
                        duration: AppMotionTokens.topStripCollapse,
                        curve: MiuixMotion.standardDecelerate,
                        height: _collapsed ? 0 : AppScaffold.topStripHeight,
                        child: strip,
                      ),
                    ),
                    Expanded(
                      child: NotificationListener<ScrollNotification>(
                        onNotification: _onScroll,
                        child: body,
                      ),
                    ),
                  ],
                ),
                // 页面浮层：位于安全行 + 内容**之上**（默认无 → 零变化）。
                // 浮层自身不吸事件：无子项命中时指针继续下穿到内容。
                if (overlayBuilder != null)
                  Positioned.fill(
                    child: Builder(
                      builder: (ctx) => overlayBuilder(ctx, _collapsed),
                    ),
                  ),
              ],
            ),
          ),
        );
      },
    );
  }
}
