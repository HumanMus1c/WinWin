import 'dart:async' show Timer;

import 'package:flutter/gestures.dart'
    show DragStartBehavior, GestureBinding, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/widgets.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/shell/app_theme_host.dart';

/// 项目自有滚动条（零 material、零 flutter_miuix 依赖，自绘 painter）。
///
/// 布局：为滚动条**预留独立通道**（[_laneThickness] 12px），内容经 `Expanded` 让位，
/// 滚动条独占最外侧通道 ⇒ 处于「内容区域」与「窗口边缘」**之间**、永不覆盖内容；
/// 通道内滑块外缘距窗口边缘仅 [_edgePadding] 1px。
///
/// 交互状态机（`0 空闲 / 1 hover 或滚动中 / 2 拖拽`）：
/// - 由 `ScrollNotification`（仅 `depth == 0`）驱动「滚动中」，停止后 [_idleDelayMs]
///   防抖回落空闲态（避免惯性滚动期间闪烁）；
/// - 拖拽用 [DragStartBehavior.down] 起步（无 slop 迟滞 ⇒ 跟手）、按下即跟随；
/// - 三态之间由单一 [AnimationController] 做**补间**（[_transitionMs]），
///   滑块厚度/不透明度连续插值，不再是硬跳；
/// - 重绘仅作用于滚动条自身（[RepaintBoundary] + 只监听 controller/动画），
///   拖动期间**不触发 setState**，避免整页重建造成卡顿。
class AppScrollBar extends StatefulWidget {
  const AppScrollBar({
    super.key,
    required this.controller,
    required this.child,
    this.axis = Axis.vertical,
    this.forceLane = false,
  });

  /// 目标滚动视图的控制器（须有 clients 才会绘制）。
  final ScrollController controller;

  /// 被包裹的内容区。
  final Widget child;

  /// 滚动条方向，默认竖向。
  final Axis axis;

  /// 强制启用通道（跳过「页面级」比例门控）。
  ///
  /// 默认 `false`：只有主轴向尺寸 ≥ 窗口主轴向 × [pageLevelExtentRatio] 的
  /// 「页面级」滚动视图才预留通道 —— 弹层 / 面板 / 局部小列表的主轴向尺寸远小于
  /// 窗口，默认一律被抑制（见 [pageLevelExtentRatio] 说明）。
  ///
  /// 置 `true`：显式自挂于弹层 / 面板内的局部列表时仍绘制项目滚动条（覆盖层形态，
  /// 不占位、不撑开布局）。用于「添加到收藏夹」等底部面板中长列表的滚动指示。
  final bool forceLane;

  /// 滚动条独立通道厚度（同时是 hover 触发带宽度）。
  static const double laneThickness = 12;

  /// 滑块距通道边缘的间距。
  static const double edgePadding = 1;

  /// 空闲态滑块厚度。
  static const double idleThickness = 5;

  /// hover / 滚动中滑块厚度。
  static const double hoverThickness = 9;

  /// 拖拽态滑块厚度。
  static const double activeThickness = 11;

  /// 滑块最小长度。
  static const double minThumbLength = 40;

  /// 三态补间时长。
  static const int transitionMs = 170;

  /// 内容总长（滑块长度）变化的补间时长。
  static const int extentTransitionMs = 200;

  /// 内容总长的变化死区（px）：小于该值不重定向补间。
  ///
  /// 瀑布流布局会逐帧微调 extent 估算值；没有死区时补间会被每帧重定向，
  /// 反而让滑块持续轻微抽动。
  static const double extentSnapThreshold = 1.5;

  /// 滚动结束后回落空闲态的防抖时长。
  static const int idleDelayMs = 700;

  /// 停手后几何结算的延迟（比空闲态更短：滑块长度应及时回到正确比例）。
  ///
  /// 结算本身用 [extentTransitionMs] 补间；太晚结算会让用户觉得滑块
  /// “过一会儿自己动了一下”。
  static const int geometrySettleDelayMs = 220;

  /// 「页面级」滚动视图判定：主轴向尺寸 ≥ 窗口主轴向 × 该比例，才预留通道。
  ///
  /// 弹层 / 面板 / 局部小列表等滚动视图的主轴向尺寸远小于窗口，为其预留
  /// [_laneThickness] 通道会抢走布局（用户实测：视频卡片「更多操作」弹层布局被破坏）。
  static const double pageLevelExtentRatio = 0.5;

  /// reverse 列表（`axisDirection` 为 `up`/`left`）判定。
  ///
  /// reverse 滚动视图（如会话列表 `ListView(reverse: true)`）中 `pixels == 0` 对应
  /// 视觉**底部/右侧**，`pixels` 增大对应滑块向视觉**上方/左方**移动；若沿用非 reverse
  /// 的正向映射，滑块会「跟着内容方向走」（2026-10-17 消息中心会话列表实机反馈）。
  static bool _isReversed(AxisDirection direction) =>
      direction == AxisDirection.up || direction == AxisDirection.left;

  /// 滚动像素位置 → 滑块顶部偏移（像素，未夹紧到 `track − length`）。
  ///
  /// 与旧口径 `pixels / maxScrollExtent × (track − length)` 的关键差异：
  /// **不再乘 `(track − length)`** —— 滑块长度变化（加载更多）不会推动滑块，
  /// 位置只由「滚动位置 / 内容总长」决定，从而消除「滚动中下滑、加载上推」
  /// 两个反向运动叠加造成的上下抖动（2026-11-13 反馈轮）。
  ///
  /// 端点仍然一致：正向到底时 `pixels = content − viewport`，
  /// 本式结果 = `track − track × viewport / content ≈ track − length`。
  ///
  /// reverse 列表（`axisDirection` 为 up/left）以**滑块底边**为锚点：
  /// `pixels = 0` 对应视觉底部，`pixels = max` 对应顶部。
  @visibleForTesting
  static double thumbOffsetForProgress({
    required double pixels,
    required double contentExtent,
    required double trackExtent,
    required double thumbLength,
    required AxisDirection axisDirection,
  }) {
    if (contentExtent <= 0 || trackExtent <= 0) return 0;
    final progress = (pixels / contentExtent).clamp(0.0, 1.0);
    if (_isReversed(axisDirection)) {
      return (1.0 - progress) * trackExtent - thumbLength;
    }
    return progress * trackExtent;
  }

  /// 冻结期间是否已滚到「冻结内容的可滚动末端」（应触发追平结算）。
  ///
  /// 回归背景（2026-11-13 第二轮实机）：冻结只在停手 220ms 后解除；若用户
  /// 连续滚动且期间多次补货，滚动位置会越过冻结范围，偏移被夹在
  /// `track − 长度` 上 ⇒ 滚动条固定不动。越过末端即追平结算可避免卡死。
  @visibleForTesting
  static bool shouldCatchUp({
    required double pixels,
    required double frozenContentExtent,
    required double pendingContentExtent,
    required double viewportExtent,
    double threshold = extentSnapThreshold,
  }) {
    if ((pendingContentExtent - frozenContentExtent).abs() < threshold) {
      return false;
    }
    final frozenMax = frozenContentExtent - viewportExtent;
    return pixels >= frozenMax - 1;
  }

  /// [thumbOffsetForProgress] 的逆映射（拖拽跳转用）。
  @visibleForTesting
  static double pixelsForThumbOffset({
    required double thumbOffset,
    required double thumbLength,
    required double contentExtent,
    required double trackExtent,
    required AxisDirection axisDirection,
  }) {
    if (contentExtent <= 0 || trackExtent <= 0) return 0;
    final progress = _isReversed(axisDirection)
        ? 1.0 - (thumbOffset + thumbLength) / trackExtent
        : thumbOffset / trackExtent;
    return progress.clamp(0.0, 1.0) * contentExtent;
  }

  /// 全局接入点（**单一来源**）：由 [AppScrollBehavior.buildScrollbar] 为桌面平台
  /// 每个**竖向** `Scrollable` 挂本滚动条，取代 SDK 默认的 `RawScrollbar`。
  ///
  /// 基类实现对桌面平台返回 `RawScrollbar(controller: details.controller,
  /// child: child)`，其 `radius`/`trackRadius` 默认均为 null ⇒ `ScrollbarPainter`
  /// 走 `canvas.drawRect` 分支（**方角硬矩形条**）、颜色 `0x66BCBCBC`、粗细 6.0，
  /// 与项目口径（圆角 pill + 三态补间 + hover 触发带）不一致。
  ///
  /// 行为：
  /// - 横向 `Scrollable` 返回 `child`（与框架一致，不预留通道，避免列表页面
  ///   底部凭空多出 12px 空白）；
  /// - `details.controller` 为空（理论上不会，框架有非空断言）时返回 `child`，保守降级；
  /// - 竖向则套 [AppScrollBar]；其内部会关闭嵌套滚动视图的框架条 ⇒ 每个滚动视图只
  ///   保留**一条**项目滚动条。
  static Widget attach({
    required Widget child,
    required ScrollableDetails details,
  }) {
    final controller = details.controller;
    if (controller == null) return child;
    final vertical = details.direction == AxisDirection.down ||
        details.direction == AxisDirection.up;
    if (!vertical) return child;
    return AppScrollBar(
      controller: controller,
      axis: Axis.vertical,
      child: child,
    );
  }

  @override
  State<AppScrollBar> createState() => _AppScrollBarState();
}

class _AppScrollBarState extends State<AppScrollBar>
    with TickerProviderStateMixin {
  /// 强调度：0 = 空闲，1 = hover / 滚动中，2 = 拖拽（由动画平滑逼近）。
  late final AnimationController _emphasis = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: AppScrollBar.transitionMs),
    upperBound: 2,
  );

  /// 内容总长（`maxScrollExtent + viewportDimension`）的补间。
  ///
  /// 追加内容 / footer 状态切换 / 视口尺寸变化都会让内容总长突变；
  /// 直接按实时值绘制滑块，就是「加载时滑块瞬间变短 + 瞬间上移」。
  /// 这里只对**绘制**做 200ms 补间，正常滚动时仍严格跟手（长度不变，偏移
  /// 由 pixels 直接决定）。
  late final AnimationController _extentAnim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: AppScrollBar.extentTransitionMs),
  );

  Tween<double>? _extentTween;

  /// 上一次实际绘制的「内容总长」：补间起点与死区判断用。
  double? _displayedExtent;

  /// 滚动 / 拖拽期间**冻结**的内容总长。
  ///
  /// 滚动中追加内容时，如果长度与偏移同时结算，会出现「加载把滑块往上推、
  /// 滚动把滑块往下拉」两个反向运动叠加（实机表现为上下抖）。冻结后滚动期间
  /// 长度完全不变、滑块只跟手移动；停手（[_AppScrollBarState.idleDelayMs]）后
  /// 再用 200ms 结算到最新长度，只“收一下”，不来回。
  double? _frozenContentExtent;

  /// 冻结期间收到的最新内容总长（停手后结算用）。
  double? _pendingContentExtent;

  /// 「追平结算」进行中。
  ///
  /// 冻结期间用户继续滚动、越过冻结内容的可滚动末端时，滑块会贴底不动
  /// （2026-11-13 实机反馈：预取加载完成后再滚动，滚动条固定不动）。
  /// 此时立即解除冻结并把长度补间到最新值：滑块在底部平滑收缩一次后继续
  /// 跟随滚动，而不是一直卡在底部。补间期间禁止重新冻结，保证动画完整。
  bool _catchUpSettling = false;

  /// 结算世代号：只有最新一次结算完成才允许清除 [_catchUpSettling]。
  int _settleGeneration = 0;

  bool get _geometryFrozen => _frozenContentExtent != null;

  bool _hovered = false;
  bool _dragging = false;
  bool _scrollActive = false;
  Timer? _idleTimer;
  Timer? _settleTimer;

  /// 拖拽时指针在滑块内的偏移量（保证跟手）。
  double _grabOffset = 0;

  // ── 临时诊断：滚动条几何抖动追踪（2026-12-07，定位完成后整段移除）──────
  // 复现后按 tag `ScrollTrace` 过滤 D:\Documents\logs\runtime.log。
  static const bool _traceEnabled = true;
  static int _traceSeq = 0;
  int _lastMetricsTraceMs = 0;
  int _metricsTraceDropped = 0;
  double _metricsTraceMaxDelta = 0;
  int _lastPaintTraceMs = 0;
  int _paintTraceDropped = 0;
  double? _lastPaintThumbLength;
  double? _lastPaintTrackExtent;
  double? _lastPaintViewport;
  double? _lastLayoutTrackExtent;

  String get _traceId => identityHashCode(this).toRadixString(16);

  String get _traceRoute {
    final name = ModalRoute.of(context)?.settings.name;
    return (name == null || name.isEmpty) ? '-' : name;
  }

  String get _traceExtentSrc {
    if (_frozenContentExtent != null) return 'frozen';
    if (_extentAnim.isAnimating && _extentTween != null) return 'tween';
    return 'live';
  }

  static String _fmt(double? v) => v == null ? '-' : v.toStringAsFixed(1);

  void _trace(String evt, String detail) {
    if (!_traceEnabled) return;
    AppLogger.w(
      'ScrollTrace',
      'id=$_traceId route=$_traceRoute evt=$evt seq=${++_traceSeq} $detail',
    );
  }

  /// 记录内容总长变化事件：包含驱动源（viewport / maxScrollExtent）、
  /// 当前绘制基准、冻结/补间状态与被节流丢弃的次数。
  void _traceMetrics(double live, ScrollMetrics metrics) {
    if (!_traceEnabled) return;
    final nowMs = DateTime.now().millisecondsSinceEpoch;
    final displayed = _extentAnim.isAnimating && _extentTween != null
        ? _extentTween!.evaluate(_extentAnim)
        : _displayedExtent;
    final delta = displayed == null ? 0.0 : live - displayed;
    _metricsTraceDropped++;
    if (delta.abs() > _metricsTraceMaxDelta) {
      _metricsTraceMaxDelta = delta.abs();
    }
    if (nowMs - _lastMetricsTraceMs < 40) return;
    _trace(
      'metrics',
      'live=${live.toStringAsFixed(1)} dpy=${_fmt(displayed)} '
      'd=${delta.toStringAsFixed(1)} '
      'vp=${metrics.viewportDimension.toStringAsFixed(1)} '
      'max=${metrics.maxScrollExtent.toStringAsFixed(1)} '
      'px=${metrics.pixels.toStringAsFixed(1)} '
      'frozen=${_fmt(_frozenContentExtent)} '
      'pending=${_fmt(_pendingContentExtent)} '
      'anim=${_extentAnim.isAnimating ? 1 : 0} '
      'drop=${_metricsTraceDropped - 1} '
      'maxd=${_metricsTraceMaxDelta.toStringAsFixed(1)}',
    );
    _lastMetricsTraceMs = nowMs;
    _metricsTraceDropped = 0;
    _metricsTraceMaxDelta = 0;
  }

  @override
  void dispose() {
    _idleTimer?.cancel();
    _settleTimer?.cancel();
    _emphasis.dispose();
    _extentAnim.dispose();
    super.dispose();
  }

  double get _targetEmphasis {
    if (_dragging) return 2;
    if (_hovered || _scrollActive) return 1;
    return 0;
  }

  void _animateToTarget() {
    _emphasis.animateTo(
      _targetEmphasis,
      duration: const Duration(milliseconds: AppScrollBar.transitionMs),
      curve: Curves.easeOut,
    );
  }

  // ── 滚动中态：由 ScrollNotification 驱动（depth == 0 才属于本滚动视图）──

  bool _onScrollNotification(ScrollNotification notification) {
    if (notification.depth != 0) return false;
    if (notification is ScrollStartNotification) {
      _trace(
        'scrollStart',
        'px=${notification.metrics.pixels.toStringAsFixed(1)}',
      );
    } else if (notification is ScrollEndNotification) {
      _trace(
        'scrollEnd',
        'px=${notification.metrics.pixels.toStringAsFixed(1)}',
      );
    }
    if (notification is ScrollStartNotification ||
        notification is ScrollUpdateNotification) {
      _idleTimer?.cancel();
      _idleTimer = null;
      _settleTimer?.cancel();
      _settleTimer = null;
      if (!_scrollActive) {
        _scrollActive = true;
        _animateToTarget();
      }
      // 滚动一开始就冻结长度：期间的内容增长只记录，不参与绘制。
      _beginFreeze();
      // 已滚到冻结内容的末端：立刻追平结算，避免滑块贴底卡死。
      _maybeCatchUp();
    } else if (notification is ScrollEndNotification) {
      _idleTimer?.cancel();
      _idleTimer = Timer(
        const Duration(milliseconds: AppScrollBar.idleDelayMs),
        () {
          if (!mounted) return;
          _scrollActive = false;
          _animateToTarget();
        },
      );
      // 几何结算比空闲态更早：停手 220ms 后把长度补间到最新比例。
      _settleTimer?.cancel();
      _settleTimer = Timer(
        const Duration(milliseconds: AppScrollBar.geometrySettleDelayMs),
        () {
          if (!mounted || _dragging) return;
          _settleFreeze();
        },
      );
    }
    return false;
  }

  /// 开始冻结滑块几何：以当前绘制值为基准，停掉在途补间。
  void _beginFreeze() {
    if (_frozenContentExtent != null || _catchUpSettling) return;
    final position = _position;
    if (position == null) return;
    // 结算目标取最新实时值：若冻结发生在一次未完成补间的中途，
    // 停手后仍能补间到真实值，而不是停在中间值。
    final live = position.maxScrollExtent + position.viewportDimension;
    final painted = _paintContentExtent(position);
    // 防御（2026-12-07）：若当前位置已越过「绘制基准」的可滚动末端，
    // 说明补间值落后于实时内容（滚动中连续加载）。此时若仍按 painted 冻结，
    // 冻结后 _maybeCatchUp 会立即成立，形成每帧 freeze→catchUp→settle 循环。
    // 直接以实时内容总长为冻结基准，让位置落在冻结范围内。
    final paintedEnd = painted - position.viewportDimension;
    final current = position.pixels >= paintedEnd - 1 ? live : painted;
    _frozenContentExtent = current;
    _pendingContentExtent = live;
    _displayedExtent = current;
    _extentAnim.stop();
    _trace(
      'freeze',
      'painted=${current.toStringAsFixed(1)} '
      'live=${live.toStringAsFixed(1)} '
      'px=${position.pixels.toStringAsFixed(1)}',
    );
  }

  /// 停手后结算：把冻结期间的累计内容增长一次性补间到位。
  void _settleFreeze({bool catchUp = false}) {
    final frozen = _frozenContentExtent;
    final pending = _pendingContentExtent;
    _frozenContentExtent = null;
    _pendingContentExtent = null;
    if (frozen == null || pending == null) return;
    _catchUpSettling = false;
    _trace(
      'settle',
      'frozen=${frozen.toStringAsFixed(1)} '
      'pending=${pending.toStringAsFixed(1)} '
      'd=${(pending - frozen).toStringAsFixed(1)} '
      'catchUp=${catchUp ? 1 : 0}',
    );
    if ((pending - frozen).abs() < AppScrollBar.extentSnapThreshold) {
      _displayedExtent = pending;
      return;
    }
    _displayedExtent = frozen;
    _extentTween = Tween<double>(begin: frozen, end: pending);
    _catchUpSettling = catchUp;
    final generation = ++_settleGeneration;
    final settleTarget = pending;
    _extentAnim.forward(from: 0).whenComplete(() {
      if (generation == _settleGeneration) {
        _catchUpSettling = false;
        // 补间期间若又有新内容（追平守卫只累计、不重定向），
        // 以最新累计值为准，避免下一次 metrics 仍从旧起点重新起补间。
        _displayedExtent = _pendingContentExtent ?? settleTarget;
      }
    });
  }

  /// 冻结期间已滚到「冻结内容的可滚动末端」时立即追平结算。
  ///
  /// 不追平的话，后续滚动位置全部落在冻结范围之外，偏移被夹在
  /// `track − 长度` 上，表现就是滑块固定不动。
  void _maybeCatchUp() {
    final frozen = _frozenContentExtent;
    final pending = _pendingContentExtent;
    final position = _position;
    if (frozen == null || pending == null || position == null) return;
    if (!AppScrollBar.shouldCatchUp(
      pixels: position.pixels,
      frozenContentExtent: frozen,
      pendingContentExtent: pending,
      viewportExtent: position.viewportDimension,
    )) {
      return;
    }
    _trace(
      'catchUp',
      'px=${position.pixels.toStringAsFixed(1)} '
      'frozen=${frozen.toStringAsFixed(1)} '
      'pending=${pending.toStringAsFixed(1)}',
    );
    _settleFreeze(catchUp: true);
  }

  /// 内容尺寸变化（追加内容 / footer 切换 / 视口变化）时启动滑块补间。
  ///
  /// `ScrollMetricsNotification` 由 `ScrollPosition.applyContentDimensions`
  /// 在**布局结束后**以微任务派发（一帧最多一次），因此不会在 build 阶段
  /// 启动动画，也不会被同帧多次布局重复触发。
  ///
  /// 滚动 / 拖拽期间**只记录不落地**（冻结策略，见 [_frozenContentExtent]）。
  bool _onMetricsNotification(ScrollMetricsNotification notification) {
    if (notification.depth != 0) return false;
    final live = notification.metrics.maxScrollExtent +
        notification.metrics.viewportDimension;
    _traceMetrics(live, notification.metrics);
    if (_geometryFrozen) {
      _pendingContentExtent = live;
      return false;
    }
    // 追平结算补间进行中：只累计最新内容总长，不重定向补间。
    // 否则下一帧滚动更新会重新冻结并再次追平，形成
    // freeze→catchUp→settle 每帧循环（2026-12-07 实测 3.6s 内 417 轮）。
    if (_catchUpSettling) {
      _pendingContentExtent = live;
      return false;
    }
    final displayed = _extentAnim.isAnimating && _extentTween != null
        ? _extentTween!.evaluate(_extentAnim)
        : _displayedExtent;
    if (displayed == null) {
      _displayedExtent = live;
      return false;
    }
    if ((live - displayed).abs() < AppScrollBar.extentSnapThreshold) {
      return false;
    }
    _extentTween = Tween<double>(begin: displayed, end: live);
    _catchUpSettling = false;
    _extentAnim.forward(from: 0);
    return false;
  }

  /// 绘制用的内容总长：冻结中取冻结值；补间中取插值；否则取实时值并记录。
  double _paintContentExtent(ScrollPosition p) {
    final frozen = _frozenContentExtent;
    if (frozen != null) return frozen;
    final live = p.maxScrollExtent + p.viewportDimension;
    final tween = _extentTween;
    if (_extentAnim.isAnimating && tween != null) {
      return tween.evaluate(_extentAnim);
    }
    _displayedExtent = live;
    return live;
  }

  /// 绘制用滑块长度（基于补间后的内容总长）。
  double _paintThumbLength(double trackExtent, ScrollPosition p) {
    final content = _paintContentExtent(p);
    if (content <= 0) return trackExtent;
    final fraction = p.viewportDimension / content;
    return (trackExtent * fraction)
        .clamp(AppScrollBar.minThumbLength, trackExtent);
  }

  /// 绘制用滑块偏移（基于冻结 / 补间后的内容总长）。
  ///
  /// 位置只由「滚动位置 / 内容总长」决定，**不再乘 `(track − length)`**：
  /// 长度补间因此不会推动滑块（见 [AppScrollBar.thumbOffsetForProgress]）。
  double _paintThumbOffset(
    double trackExtent,
    ScrollPosition p,
    double thumbLength,
  ) {
    final maxThumbTravel = trackExtent - thumbLength;
    if (maxThumbTravel <= 0) return 0;
    final content = _paintContentExtent(p);
    if (content <= 0) return 0;
    final raw = AppScrollBar.thumbOffsetForProgress(
      pixels: p.pixels,
      contentExtent: content,
      trackExtent: trackExtent,
      thumbLength: thumbLength,
      axisDirection: p.axisDirection,
    );
    return raw.clamp(0.0, maxThumbTravel);
  }

  /// 悬停在滚动条通道上的滚轮转发。
  ///
  /// 通道是覆盖在内容之上的**兄弟节点**，滚轮事件不会命中 Scrollable，
  /// 此前在右侧 12px 条带上滚轮完全无效。这里把事件转给滚动位置，
  /// 与内容区共用同一套 `pointerScroll`（因而同样有平滑补间）。
  void _handleLanePointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final position = _position;
    if (position == null || position.maxScrollExtent <= 0) return;
    final delta = widget.axis == Axis.vertical
        ? event.scrollDelta.dy
        : event.scrollDelta.dx;
    if (delta == 0) return;
    AppLogger.w(
      'SpaceScrollLane',
      'lane dy=$delta axis=${widget.axis} '
          'px=${position.pixels.toStringAsFixed(2)}',
    );
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      final p = _position;
      if (p == null) return;
      p.pointerScroll(delta);
    });
  }

  /// 当前可用位置；**内容尺寸未就绪时返回 null**。
  ///
  /// `hasClients` 仅表示滚动视图已 attach —— 滚动视图一被构建即 attach，但
  /// `_maxScrollExtent` / `_viewportDimension` / `_pixels` 要到其**完成布局**
  /// （`applyContentDimensions`）后才写值。若在「已挂载、未布局」窗口内读取
  /// `maxScrollExtent`（`scroll_position.dart` 的 `_maxScrollExtent!`）即触发
  /// release 空断言崩溃（`Null check operator used on a null value`）。
  /// 故此处以 `hasContentDimensions` + `hasPixels` 双重守卫，未就绪一律视为不可用。
  ///
  /// 另：**不使用 `controller.position`** —— 其内部为 `_positions.single`。当同一
  /// controller 被多个滚动视图 attach（>1 position，如页面转场期间新旧视图短暂
  /// 并存）时，debug 触发断言 `_positions.length == 1`、release 抛
  /// `Bad state: Too many elements`（2026-10-22 运行日志 3 次，栈落于本方法）。
  /// 改为遍历 `positions` 取第一个「已就绪」者：多挂载时不再崩溃，单挂载行为不变。
  ScrollPosition? get _position {
    if (!widget.controller.hasClients) return null;
    for (final position in widget.controller.positions) {
      if (position.hasContentDimensions && position.hasPixels) return position;
    }
    return null;
  }

  /// 拖拽使用的滑块长度：与绘制同源（冻结中取冻结长度，保证命中与视觉一致）。
  double _dragThumbLength(double trackExtent, ScrollPosition p) =>
      _paintThumbLength(trackExtent, p);

  void _jumpToThumbOffset(
      double thumbOffset, double trackExtent, ScrollPosition p) {
    final thumbLength = _dragThumbLength(trackExtent, p);
    final maxThumbTravel = trackExtent - thumbLength;
    if (maxThumbTravel <= 0) return;
    final content = _paintContentExtent(p);
    if (content <= 0) return;
    final pixels = AppScrollBar.pixelsForThumbOffset(
      thumbOffset: thumbOffset.clamp(0.0, maxThumbTravel),
      thumbLength: thumbLength,
      contentExtent: content,
      trackExtent: trackExtent,
      axisDirection: p.axisDirection,
    );
    p.jumpTo(pixels.clamp(p.minScrollExtent, p.maxScrollExtent));
  }

  void _dragStart(double localOffset, double trackExtent, ScrollPosition p) {
    // 拖拽期间同样冻结长度：视觉与命中一致，且不会因加载而漂移。
    _settleTimer?.cancel();
    _settleTimer = null;
    _beginFreeze();
    final thumbLength = _dragThumbLength(trackExtent, p);
    final thumbOffset = _paintThumbOffset(trackExtent, p, thumbLength);
    if (localOffset >= thumbOffset && localOffset <= thumbOffset + thumbLength) {
      _grabOffset = localOffset - thumbOffset;
    } else {
      // 点击轨道空白：滑块中心跳到点击处，再继续跟随。
      _grabOffset = thumbLength / 2;
      _jumpToThumbOffset(localOffset - _grabOffset, trackExtent, p);
    }
    _dragging = true;
    _idleTimer?.cancel();
    _idleTimer = null;
    _animateToTarget();
  }

  void _dragEnd() {
    if (!_dragging) return;
    _dragging = false;
    _animateToTarget();
    // 松手即结算：把拖拽期间累计的内容增长一次性补间到位。
    _settleFreeze();
  }

  static double _lerp(double a, double b, double t) => a + (b - a) * t;

  @override
  Widget build(BuildContext context) {
    final vertical = widget.axis == Axis.vertical;
    return LayoutBuilder(
      builder: (context, constraints) {
        final bounded = vertical
            ? constraints.hasBoundedWidth
            : constraints.hasBoundedHeight;
        // 约束不定（例如本滚动视图嵌在横向滚动列表中）⇒ 不预留通道，原样返回：
        // 否则 `Expanded` 会在无界约束下断言失败（全局挂载后此类场景可达）。
        if (!bounded) return _suppressFrameworkBar(context, widget.child);

        // 仅「页面级」滚动视图预留通道。弹层 / 面板 / 局部小列表的主轴向尺寸远小于
        // 窗口，预留通道会抢布局（用户实测：视频卡片「更多操作」弹层布局被破坏）。
        final mainExtent =
            vertical ? constraints.maxHeight : constraints.maxWidth;
        final windowMain = vertical
            ? MediaQuery.sizeOf(context).height
            : MediaQuery.sizeOf(context).width;
        // forceLane：显式自挂于弹层 / 面板内的局部列表时跳过「页面级」比例门控，
        // 否则小面板一律被抑制、拿不到项目滚动条（框架条也会被一并关闭）。
        if (!widget.forceLane &&
            (!mainExtent.isFinite ||
                mainExtent < windowMain * AppScrollBar.pageLevelExtentRatio)) {
          return _suppressFrameworkBar(context, widget.child);
        }
        return _buildLane(context, vertical);
      },
    );
  }

  /// 不预留通道、仅关闭框架方角硬条（`RawScrollbar` 的 `radius`/`trackRadius`
  /// 默认 null ⇒ `drawRect`，即用户多轮反馈的「直角硬矩形条」）。
  ///
  /// 必须 `copyWith` 自**环境**行为：若换成新建的 `ScrollBehavior()` 实例，
  /// 其 `dragDevices` 只含触摸类设备（**不含鼠标**）、`getScrollPhysics` 也回落到
  /// 平台默认 —— 子树里的滚动视图会因此无法用鼠标拖拽（下拉刷新随之失效，
  /// 2026-11-02 首页/热门/关注/番剧实机反馈）。`copyWith` 只关框架条，其余全部委托。
  Widget _suppressFrameworkBar(BuildContext context, Widget child) =>
      ScrollConfiguration(
        behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
        child: child,
      );

  /// 通道布局：内容经 `Expanded` 让位，滚动条独占最外侧 [laneThickness] 通道。
  Widget _buildLane(BuildContext context, bool vertical) {
    final onSurface = AppThemeHost.of(context).colors.onSurface;

    final lane = Listener(
      // 通道是覆盖层（与内容区并列），滚轮不会命中 Scrollable，需手动转发。
      onPointerSignal: _handleLanePointerSignal,
      child: MouseRegion(
        opaque: false,
        cursor: SystemMouseCursors.basic,
        onEnter: (_) {
          _hovered = true;
          _animateToTarget();
        },
        onExit: (_) {
          _hovered = false;
          _animateToTarget();
        },
        child: LayoutBuilder(
          builder: (context, constraints) {
            final trackExtent =
                vertical ? constraints.maxHeight : constraints.maxWidth;
            if (_traceEnabled) {
              final oldTrack = _lastLayoutTrackExtent;
              _lastLayoutTrackExtent = trackExtent;
              if (oldTrack != null &&
                  (trackExtent - oldTrack).abs() >= 0.5) {
                _trace(
                  'track',
                  'old=${oldTrack.toStringAsFixed(1)} '
                  'new=${trackExtent.toStringAsFixed(1)}',
                );
              }
            }

            return GestureDetector(
              behavior: HitTestBehavior.opaque,
              dragStartBehavior: DragStartBehavior.down,
              onVerticalDragStart: vertical
                  ? (d) {
                      final p = _position;
                      if (p == null || p.maxScrollExtent <= 0) return;
                      _dragStart(d.localPosition.dy, trackExtent, p);
                    }
                  : null,
              onVerticalDragUpdate: vertical
                  ? (d) {
                      final p = _position;
                      if (!_dragging || p == null) return;
                      _jumpToThumbOffset(
                          d.localPosition.dy - _grabOffset, trackExtent, p);
                    }
                  : null,
              onVerticalDragEnd: vertical ? (_) => _dragEnd() : null,
              onVerticalDragCancel: vertical ? _dragEnd : null,
              onHorizontalDragStart: !vertical
                  ? (d) {
                      final p = _position;
                      if (p == null || p.maxScrollExtent <= 0) return;
                      _dragStart(d.localPosition.dx, trackExtent, p);
                    }
                  : null,
              onHorizontalDragUpdate: !vertical
                  ? (d) {
                      final p = _position;
                      if (!_dragging || p == null) return;
                      _jumpToThumbOffset(
                          d.localPosition.dx - _grabOffset, trackExtent, p);
                    }
                  : null,
              onHorizontalDragEnd: !vertical ? (_) => _dragEnd() : null,
              onHorizontalDragCancel: !vertical ? _dragEnd : null,
              child: RepaintBoundary(
                child: AnimatedBuilder(
                  animation: Listenable.merge([
                    widget.controller,
                    _emphasis,
                    _extentAnim,
                  ]),
                  builder: (context, _) {
                    final e = _emphasis.value;
                    final position = _position;
                    final canScroll =
                        position != null && position.maxScrollExtent > 0;
                    // 绘制用补间值；拖拽命中仍走实时度量（保持跟手）。
                    final thumbLength = canScroll
                        ? _paintThumbLength(trackExtent, position)
                        : trackExtent;
                    final thumbOffset = canScroll
                        ? _paintThumbOffset(trackExtent, position, thumbLength)
                        : 0.0;

                    // 临时诊断：记录实际进入绘制的滑块几何变化（长度变化 ≥0.2px
                    // 或 track / viewport 变化时打点，30ms 节流 + 丢弃计数）。
                    if (_traceEnabled && canScroll) {
                      final nowMs = DateTime.now().millisecondsSinceEpoch;
                      final lenChanged = _lastPaintThumbLength == null ||
                          (thumbLength - _lastPaintThumbLength!).abs() >= 0.2;
                      final trackChanged = _lastPaintTrackExtent == null ||
                          (trackExtent - _lastPaintTrackExtent!).abs() >= 0.2;
                      final vpChanged = _lastPaintViewport == null ||
                          (position.viewportDimension - _lastPaintViewport!)
                                  .abs() >=
                              0.2;
                      if (lenChanged || trackChanged || vpChanged) {
                        final prevLen = _lastPaintThumbLength;
                        _lastPaintThumbLength = thumbLength;
                        _lastPaintTrackExtent = trackExtent;
                        _lastPaintViewport = position.viewportDimension;
                        if (nowMs - _lastPaintTraceMs < 30) {
                          _paintTraceDropped++;
                        } else {
                          _lastPaintTraceMs = nowMs;
                          final content = _paintContentExtent(position);
                          _trace(
                            'paint',
                            'len=${thumbLength.toStringAsFixed(1)} '
                            'dlen=${prevLen == null ? '-' : (thumbLength - prevLen).toStringAsFixed(1)} '
                            'off=${thumbOffset.toStringAsFixed(1)} '
                            'content=${content.toStringAsFixed(1)} '
                            'src=$_traceExtentSrc '
                            'vp=${position.viewportDimension.toStringAsFixed(1)} '
                            'track=${trackExtent.toStringAsFixed(1)} '
                            'px=${position.pixels.toStringAsFixed(1)} '
                            'drop=$_paintTraceDropped',
                          );
                          _paintTraceDropped = 0;
                        }
                      }
                    }

                    // 三态连续插值：0→1 加粗/加深，1→2 再进一步。
                    final double thickness;
                    final double alpha;
                    if (e <= 1) {
                      thickness = _lerp(AppScrollBar.idleThickness,
                          AppScrollBar.hoverThickness, e);
                      alpha = _lerp(0.35, 0.68, e);
                    } else {
                      thickness = _lerp(AppScrollBar.hoverThickness,
                          AppScrollBar.activeThickness, e - 1);
                      alpha = _lerp(0.68, 0.92, e - 1);
                    }

                    return CustomPaint(
                      size: Size.infinite,
                      painter: _ScrollBarPainter(
                        vertical: vertical,
                        onSurface: onSurface,
                        canScroll: canScroll,
                        thumbOffset: thumbOffset,
                        thumbLength: thumbLength,
                        thickness: thickness,
                        alpha: alpha,
                        deepen: e > 1.2,
                      ),
                    );
                  },
                ),
              ),
            );
          },
        ),
      ),
    );

    // 滚动条**不预留占位**，改为覆盖层贴在内容最外侧 [laneThickness] 条带上：
    // ① 内容尺寸完全不变 ⇒ 弹层 / 面板的高度与宽度既不会被撑开也不会被挤压
    //    （历史问题：预留通道 + `CrossAxisAlignment.stretch` 会把受高度上限约束的
    //    容器撑满 ⇒ 用户实测「弹层容器高度被撑高」）；
    // ② 不存在独立通道 ⇒ 也不会再有「轨道默认占位显示为灰色直角矩形」。
    // 页面普遍已有等宽内边距，覆盖带落在留白上，观感等同「内容区与窗口边缘之间」。
    return ScrollConfiguration(
      // 同 [_suppressFrameworkBar]：只关框架条，dragDevices / physics 委托环境行为
      // （否则本滚动条子树内的滚动视图会失去鼠标拖拽能力）。
      behavior: ScrollConfiguration.of(context).copyWith(scrollbars: false),
      child: NotificationListener<ScrollNotification>(
        onNotification: _onScrollNotification,
        // 内容尺寸变化（加载更多 / footer 切换）→ 滑块长度补间的触发源。
        child: NotificationListener<ScrollMetricsNotification>(
          onNotification: _onMetricsNotification,
          child: Stack(
            children: [
              widget.child,
              if (vertical)
                Positioned(
                  top: 0,
                  bottom: 0,
                  right: 0,
                  width: AppScrollBar.laneThickness,
                  child: lane,
                )
              else
                Positioned(
                  left: 0,
                  right: 0,
                  bottom: 0,
                  height: AppScrollBar.laneThickness,
                  child: lane,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 自绘滚动条：轨道（可选）+ 滑块，右/下对齐并按状态加粗、加深、提高不透明度。
class _ScrollBarPainter extends CustomPainter {
  const _ScrollBarPainter({
    required this.vertical,
    required this.onSurface,
    required this.canScroll,
    required this.thumbOffset,
    required this.thumbLength,
    required this.thickness,
    required this.alpha,
    required this.deepen,
  });

  final bool vertical;
  final Color onSurface;
  final bool canScroll;
  final double thumbOffset;
  final double thumbLength;
  final double thickness;
  final double alpha;
  final bool deepen;

  @override
  void paint(Canvas canvas, Size size) {
    if (!canScroll) return;

    final base =
        deepen ? Color.lerp(onSurface, const Color(0xFF000000), 0.25)! : onSurface;
    final thumbColor = base.withValues(alpha: alpha);
    final pad = AppScrollBar.edgePadding;
    final radius = Radius.circular(thickness / 2);

    // 只画圆角滑块，**不画轨道**：轨道是通高的近似直角带，在默认态即呈现为
    // 「灰色直角矩形」占位（用户多轮反馈的核心观感问题）。
    if (vertical) {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
              size.width - thickness - pad, thumbOffset, thickness, thumbLength),
          radius,
        ),
        Paint()..color = thumbColor,
      );
    } else {
      canvas.drawRRect(
        RRect.fromRectAndRadius(
          Rect.fromLTWH(
              thumbOffset, size.height - thickness - pad, thumbLength, thickness),
          radius,
        ),
        Paint()..color = thumbColor,
      );
    }
  }

  @override
  bool shouldRepaint(covariant _ScrollBarPainter old) =>
      old.thumbOffset != thumbOffset ||
      old.thumbLength != thumbLength ||
      old.thickness != thickness ||
      old.alpha != alpha ||
      old.deepen != deepen ||
      old.canScroll != canScroll ||
      old.onSurface != onSurface;
}