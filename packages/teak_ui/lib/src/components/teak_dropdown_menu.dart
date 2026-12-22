import 'dart:math' as math;
import 'dart:ui'
    show BlurStyle, ImageFilter, MaskFilter, PathOperation;

import 'package:flutter/physics.dart' show SpringDescription, SpringSimulation;
import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';
import 'teak_dropdown.dart';
import 'teak_text_field.dart';

/// 由阻尼比与响应时间构造弹簧（对应 Miuix `folmeSpring`：
/// stiffness = (2π / response)²）。
SpringDescription _teakSpring({required double damping, required double response}) {
  return SpringDescription.withDampingRatio(
    mass: 1.0,
    stiffness: math.pow(2.0 * math.pi / response, 2).toDouble(),
    ratio: damping,
  );
}

/// Teak 下拉选择菜单（对齐 bdFun / Miuix HyperOS 4 玻璃下拉）。
///
/// 动效参数按 Miuix `GlassDropdownPopup` 复刻：
/// - 尺寸（[0.69W × 0.69W×0.2] 胶囊 → 最终面板）与中心分别走**两条不同弹簧**
///   （进 0.8/0.35 与 0.8/0.22，出 0.8/0.22 与 0.8/0.35），形成飞出抬升 /
///   收回下落的弧线；
/// - 面板内容按 0.69 → 1 同步缩放，起始圆角 4dp → 24dp；
/// - 淡入 50ms / 淡出 200ms 线性；尺寸进度 ≤ 10% 时不显示；
/// - 仅退场施加 30dp 运动模糊（进场为 snap，无模糊）；
/// - 玻璃面：背景模糊 + 半透明卡片 + 细描边 + 阴影；
/// - 可选搜索框、分组分隔线、选中品牌粉 + 自绘勾选；
/// - 点击外部 / Esc 收起；选择后自动收起并回调条目 `onClick`。
class TeakDropdownMenu extends StatefulWidget {
  const TeakDropdownMenu({
    super.key,
    required this.entries,
    this.child,
    this.triggerBuilder,
    this.title,
    this.searchHint,
    this.maxHeight = 420,
    this.maxWidth = 320,
    this.minWidth = 220,
    this.onOpenChanged,
    this.valueAnchorKey,
    this.onDismissFinished,
    this.emptySearchText = '没有匹配的选项',
    this.lazyList = false,
  }) : assert(
          child != null || triggerBuilder != null,
          'child 与 triggerBuilder 至少提供一项',
        );

  final List<TeakDropdownEntry> entries;

  /// 触发器（点击由本组件接管，不吞掉 child 自身 hover 视觉）。
  ///
  /// 与 [triggerBuilder] 二选一；后者用于需要自带按压反馈 / 键盘语义的
  /// 入口（如输入框内胶囊按钮）。
  final Widget? child;

  /// 自定义触发器构建器：接管触发器绘制，并在需要开关面板时调用回调。
  final Widget Function(BuildContext context, VoidCallback toggle)?
      triggerBuilder;

  /// 面板标题；null 时不渲染标题行。
  final String? title;

  /// 搜索占位；null 时不渲染搜索框。
  final String? searchHint;

  final double maxHeight;
  final double maxWidth;
  final double minWidth;

  /// 展开态变化回调（true＝已展开）。
  final ValueChanged<bool>? onOpenChanged;

  /// 下拉偏好行「当前值 + 箭头」区域的锚点键（HyperOS 4 切换值控件）。
  ///
  /// 非 null 时弹层改用 Miuix `GlassDropdownPreference` 的锚定口径：
  /// 垂直以整行（触发器）顶 / 底为锚、水平以该区域左 / 右边缘为锚，
  /// 与触发器零间距；为 null 时沿用原有的触发器下方 / 上方 + 6dp 间距。
  final GlobalKey? valueAnchorKey;

  /// 退场动画结束、弹层移除后的回调（用于恢复行内当前值显隐与按压态）。
  final VoidCallback? onDismissFinished;

  /// 搜索无匹配项时的空态文案。
  final String emptySearchText;

  /// 是否强制使用懒加载列表（`ListView.builder`）。
  ///
  /// 超长列表（如系统字体 / 国家码）首屏只构建可视行，避免一次性构建全部
  /// 条目造成 ~100ms 的展开/过滤卡顿；条目数超过阈值时也会自动启用，
  /// 短列表保持按内容收缩高度。
  final bool lazyList;

  @override
  State<TeakDropdownMenu> createState() => _TeakDropdownMenuState();
}

class _TeakDropdownMenuState extends State<TeakDropdownMenu> {
  OverlayEntry? _entry;
  ValueNotifier<bool>? _visible;
  final FocusNode _focusNode = FocusNode(debugLabel: 'TeakDropdownMenu');
  final TextEditingController _searchController = TextEditingController();

  @override
  void didUpdateWidget(TeakDropdownMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_entry != null && !identical(oldWidget.entries, widget.entries)) {
      // 条目在展开期间变化（如字体扫描完成）：下一帧刷新已插入的弹层。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _entry != null) _entry!.markNeedsBuild();
      });
    }
  }

  @override
  void dispose() {
    _entry?.remove();
    _entry = null;
    _visible?.dispose();
    _visible = null;
    _focusNode.dispose();
    _searchController.dispose();
    super.dispose();
  }

  void _toggle() {
    if (_entry == null) {
      _show();
    } else {
      _close();
    }
  }

  void _show() {
    final box = context.findRenderObject() as RenderBox?;
    final overlay = Overlay.maybeOf(context, rootOverlay: true);
    if (box == null || overlay == null || !box.hasSize) return;

    final triggerRect = box.localToGlobal(Offset.zero) & box.size;
    Rect? valueAnchorRect;
    final anchorBox =
        widget.valueAnchorKey?.currentContext?.findRenderObject();
    if (anchorBox is RenderBox && anchorBox.attached && anchorBox.hasSize) {
      valueAnchorRect =
          anchorBox.localToGlobal(Offset.zero) & anchorBox.size;
    }
    _searchController.clear();
    final visible = ValueNotifier<bool>(true);
    _visible = visible;
    _entry = OverlayEntry(
      builder: (_) => _TeakDropdownOverlay(
        triggerRect: triggerRect,
        valueAnchorRect: valueAnchorRect,
        entries: widget.entries,
        title: widget.title,
        searchHint: widget.searchHint,
        searchController: _searchController,
        maxWidth: widget.maxWidth,
        minWidth: widget.minWidth,
        maxHeight: widget.maxHeight,
        visible: visible,
        focusNode: _focusNode,
        emptySearchText: widget.emptySearchText,
        lazyList: widget.lazyList,
        onDismiss: _close,
        onSelect: _handleSelect,
      ),
    );
    overlay.insert(_entry!);
    _focusNode.requestFocus();
    widget.onOpenChanged?.call(true);
  }

  void _close() {
    final entry = _entry;
    if (entry == null) return;
    _entry = null;
    widget.onOpenChanged?.call(false);
    _visible?.value = false;
    // 退场弹簧约 400ms；期间弹层继续绘制，结束后移除并通知调用方。
    Future<void>.delayed(const Duration(milliseconds: 420), () {
      if (entry.mounted) entry.remove();
      if (mounted && _entry == null) widget.onDismissFinished?.call();
    });
  }

  void _handleSelect(TeakDropdownItem item) {
    item.onClick?.call();
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (_entry != null) _close();
    });
  }

  @override
  Widget build(BuildContext context) {
    final builder = widget.triggerBuilder;
    if (builder != null) return builder(context, _toggle);
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: widget.child!,
    );
  }
}

/// 弹层宿主：测量 → 弧线生长（尺寸/中心双弹簧）→ 玻璃面板。
class _TeakDropdownOverlay extends StatefulWidget {
  const _TeakDropdownOverlay({
    required this.triggerRect,
    this.valueAnchorRect,
    required this.entries,
    required this.title,
    required this.searchHint,
    required this.searchController,
    required this.maxWidth,
    required this.minWidth,
    required this.maxHeight,
    required this.visible,
    required this.focusNode,
    required this.emptySearchText,
    required this.lazyList,
    required this.onDismiss,
    required this.onSelect,
  });

  final Rect triggerRect;

  /// 「当前值 + 箭头」区域（下拉偏好行专用）；非 null 时启用 HyperOS 4 锚定口径。
  final Rect? valueAnchorRect;
  final List<TeakDropdownEntry> entries;
  final String? title;
  final String? searchHint;
  final TextEditingController searchController;
  final double maxWidth;
  final double minWidth;
  final double maxHeight;
  final ValueNotifier<bool> visible;
  final FocusNode focusNode;
  final String emptySearchText;
  final bool lazyList;
  final VoidCallback onDismiss;
  final ValueChanged<TeakDropdownItem> onSelect;

  @override
  State<_TeakDropdownOverlay> createState() => _TeakDropdownOverlayState();
}

class _TeakDropdownOverlayState extends State<_TeakDropdownOverlay>
    with TickerProviderStateMixin {
  static const double _gap = 6;
  static const double _screenInset = 12;
  static const double _shadowPadding = 48;
  static const double _startWidthFactor = 0.69;
  static const double _startRatio = 0.2;
  static const double _startRadius = 4;
  static const double _endRadius = 24;

  String _query = '';
  Size? _panelSize;

  late final AnimationController _sizeCtrl =
      AnimationController.unbounded(vsync: this);
  late final AnimationController _posCtrl =
      AnimationController.unbounded(vsync: this);
  late final AnimationController _fadeCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 50),
  );
  late final AnimationController _sharpCtrl = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 200),
    value: 1,
  );

  @override
  void initState() {
    super.initState();
    widget.searchController.addListener(_onQueryChanged);
    widget.visible.addListener(_onVisibleChanged);
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onQueryChanged);
    widget.visible.removeListener(_onVisibleChanged);
    _sizeCtrl.dispose();
    _posCtrl.dispose();
    _fadeCtrl.dispose();
    _sharpCtrl.dispose();
    super.dispose();
  }

  void _onQueryChanged() {
    final String next = widget.searchController.text.trim().toLowerCase();
    if (next == _query) return;
    setState(() => _query = next);
  }

  bool _matches(TeakDropdownItem item) {
    if (_query.isEmpty) return true;
    if (item.text.toLowerCase().contains(_query)) return true;
    final summary = item.summary;
    return summary != null && summary.toLowerCase().contains(_query);
  }

  void _onMeasured(Size size) {
    if (!mounted || _panelSize != null) return;
    setState(() => _panelSize = size);
    _startEnter();
  }

  void _startEnter() {
    _sizeCtrl.value = 0;
    _posCtrl.value = 0;
    _fadeCtrl.value = 0;
    _sharpCtrl.value = 1;
    _sizeCtrl.animateWith(
      SpringSimulation(
        _teakSpring(damping: 0.8, response: 0.35),
        0,
        1,
        0,
      ),
    );
    _posCtrl.animateWith(
      SpringSimulation(
        _teakSpring(damping: 0.8, response: 0.22),
        0,
        1,
        0,
      ),
    );
    _fadeCtrl.animateTo(1, duration: const Duration(milliseconds: 50));
  }

  void _onVisibleChanged() {
    if (widget.visible.value || _panelSize == null) return;
    _sizeCtrl.animateWith(
      SpringSimulation(
        _teakSpring(damping: 0.8, response: 0.22),
        _sizeCtrl.value,
        0,
        0,
      ),
    );
    _posCtrl.animateWith(
      SpringSimulation(
        _teakSpring(damping: 0.8, response: 0.35),
        _posCtrl.value,
        0,
        0,
      ),
    );
    _fadeCtrl.animateTo(0, duration: const Duration(milliseconds: 200));
    _sharpCtrl.animateTo(0, duration: const Duration(milliseconds: 200));
  }

  bool get _useValueAnchor => widget.valueAnchorRect != null;

  double get _effectiveGap => _useValueAnchor ? 0 : _gap;

  Rect _bounds(MediaQueryData media) => Rect.fromLTRB(
        _screenInset,
        _screenInset,
        media.size.width - _screenInset,
        media.size.height - _screenInset,
      );

  /// 下拉偏好行口径（Miuix `miuixGlassPopupFrame` dropdown）：
  /// 面板高度不超过行顶下方空间、或下方空间不小于上方空间时顶边对齐行顶，
  /// 否则底边对齐行底。
  bool _alignTop(MediaQueryData media, Size panelSize) {
    final bounds = _bounds(media);
    final anchor = widget.triggerRect;
    final below = bounds.bottom - anchor.top;
    final above = anchor.bottom - bounds.top;
    return panelSize.height <= below || below >= above;
  }

  @override
  Widget build(BuildContext context) {
    final MediaQueryData media = MediaQuery.of(context);
    final double width = math.min(
      widget.maxWidth,
      math.max(widget.minWidth, media.size.width - _screenInset * 2),
    );

    final Widget listener = Positioned.fill(
      child: Listener(
        behavior: HitTestBehavior.opaque,
        onPointerDown: (_) => widget.onDismiss(),
        child: const SizedBox.expand(),
      ),
    );

    if (_panelSize == null) {
      return Focus(
        focusNode: widget.focusNode,
        onKeyEvent: _onKeyEvent,
        child: Stack(
          children: <Widget>[
            listener,
            Positioned.fill(
              child: CustomSingleChildLayout(
                delegate: _TeakDropdownLayout(
                  triggerRect: widget.triggerRect,
                  valueAnchorRect: widget.valueAnchorRect,
                  gap: _effectiveGap,
                  inset: _screenInset,
                  width: width,
                  maxHeight: widget.maxHeight,
                ),
                child: IgnorePointer(
                  child: Opacity(
                    opacity: 0,
                    child: _MeasureSize(
                      onSize: _onMeasured,
                      child: SizedBox(width: width, child: _buildPanel(context)),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      );
    }

    final Size panelSize = _panelSize!;
    final Rect finalRect = _finalRect(media, panelSize);
    final bool alignLeft = _useValueAnchor
        ? widget.valueAnchorRect!.center.dx <= _bounds(media).center.dx
        : widget.triggerRect.center.dx <= media.size.width / 2;
    final bool placeAbove = _useValueAnchor
        ? !_alignTop(media, panelSize)
        : _spaceAbove(media) > _spaceBelow(media);
    final Alignment contentAlignment = placeAbove
        ? (alignLeft ? Alignment.bottomLeft : Alignment.bottomRight)
        : (alignLeft ? Alignment.topLeft : Alignment.topRight);

    final Widget fixedContent = SizedBox(
      width: panelSize.width,
      height: panelSize.height,
      child: _buildPanel(context),
    );

    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKeyEvent,
      child: AnimatedBuilder(
        animation: Listenable.merge(
          <Listenable>[_sizeCtrl, _posCtrl, _fadeCtrl, _sharpCtrl],
        ),
        builder: (context, child) {
          // 不做 clamp：Miuix 的尺寸/中心弹簧允许过冲（damping 0.8），
          // 过冲后回落正是下拉的弹性回弹来源；钳制会把回弹削掉。
          final double sizeF = _sizeCtrl.value;
          final double posF = _posCtrl.value;
          final double fade = _fadeCtrl.value;
          final double sharpness = _sharpCtrl.value;

          final double startW = panelSize.width * _startWidthFactor;
          final double startH = startW * _startRatio;
          final double w = startW + (panelSize.width - startW) * sizeF;
          final double endRatio =
              panelSize.width > 0 ? panelSize.height / panelSize.width : 1.0;
          final double ratio = _startRatio + (endRatio - _startRatio) * sizeF;
          final double h = ratio * w;

          final Offset startCenter = Offset(
            alignLeft
                ? finalRect.left + startW / 2
                : finalRect.right - startW / 2,
            placeAbove
                ? finalRect.bottom - startH / 2
                : finalRect.top + startH / 2,
          );
          final Offset center =
              Offset.lerp(startCenter, finalRect.center, posF)!;
          final Rect rect =
              Rect.fromCenter(center: center, width: w, height: h);
          final double radius =
              _startRadius + (_endRadius - _startRadius) * sizeF;
          final double contentScale =
              _startWidthFactor + (1 - _startWidthFactor) * sizeF;

          // 进场尺寸进度 ≤10% 时不可见（对应 Miuix ARC_VISIBLE_FRACTION）。
          final double opacity = (widget.visible.value && sizeF <= 0.1)
              ? 0
              : fade;
          final double blur = (1 - sharpness) * 30;

          // 内容按最终尺寸布局（不受动画矩形约束），再缩放到当前生长比例。
          Widget body = OverflowBox(
            alignment: contentAlignment,
            minWidth: panelSize.width,
            maxWidth: panelSize.width,
            minHeight: panelSize.height,
            maxHeight: panelSize.height,
            child: Transform.scale(
              scale: contentScale,
              alignment: contentAlignment,
              child: child,
            ),
          );
          if (blur > 0.5) {
            body = ImageFiltered(
              imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
              child: body,
            );
          }

          return Stack(
            children: <Widget>[
              listener,
              // 阴影画在玻璃面板外侧，并裁掉与面板重叠的区域——
              // 玻璃半透明，若阴影在面板底下会透出灰色条带（回弹时最明显）。
              Positioned.fromRect(
                rect: rect.inflate(_shadowPadding),
                child: IgnorePointer(
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: CustomPaint(
                      painter: _PanelShadowPainter(
                        panelSize: Size(rect.width, rect.height),
                        radius: radius,
                        color: TeakTheme.of(context)
                            .colors
                            .scrim
                            .withValues(alpha: 0.22),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned.fromRect(
                rect: rect,
                child: IgnorePointer(
                  ignoring: !widget.visible.value,
                  child: Opacity(
                    opacity: opacity.clamp(0.0, 1.0),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(radius),
                      child: body,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: fixedContent,
      ),
    );
  }

  KeyEventResult _onKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent &&
        event.logicalKey == LogicalKeyboardKey.escape) {
      widget.onDismiss();
      return KeyEventResult.handled;
    }
    return KeyEventResult.ignored;
  }

  double _spaceBelow(MediaQueryData media) =>
      media.size.height - widget.triggerRect.bottom - _gap - _screenInset;

  double _spaceAbove(MediaQueryData media) =>
      widget.triggerRect.top - _gap - _screenInset;

  Rect _finalRect(MediaQueryData media, Size panelSize) {
    if (_useValueAnchor) {
      final bounds = _bounds(media);
      final anchor = widget.triggerRect;
      final valueAnchor = widget.valueAnchorRect!;
      final bool alignTop = _alignTop(media, panelSize);
      final double y = alignTop ? anchor.top : anchor.bottom - panelSize.height;
      final bool alignLeft =
          valueAnchor.center.dx <= bounds.center.dx;
      final double wantedLeft = alignLeft
          ? valueAnchor.left
          : valueAnchor.right - panelSize.width;
      final double x = wantedLeft
          .clamp(
            bounds.left,
            math.max(bounds.left, bounds.right - panelSize.width),
          )
          .toDouble();
      final double clampedY = y
          .clamp(
            bounds.top,
            math.max(bounds.top, bounds.bottom - panelSize.height),
          )
          .toDouble();
      return Rect.fromLTWH(x, clampedY, panelSize.width, panelSize.height);
    }
    final double spaceBelow = _spaceBelow(media);
    final double spaceAbove = _spaceAbove(media);
    final double y = spaceAbove > spaceBelow
        ? widget.triggerRect.top - _gap - panelSize.height
        : widget.triggerRect.bottom + _gap;
    final bool alignLeft =
        widget.triggerRect.center.dx <= media.size.width / 2;
    final double rawX =
        alignLeft ? widget.triggerRect.left : widget.triggerRect.right - panelSize.width;
    final double x = rawX
        .clamp(
          _screenInset,
          math.max(
            _screenInset,
            media.size.width - panelSize.width - _screenInset,
          ),
        )
        .toDouble();
    final double clampedY = y
        .clamp(
          _screenInset,
          math.max(
            _screenInset,
            media.size.height - panelSize.height - _screenInset,
          ),
        )
        .toDouble();
    return Rect.fromLTWH(x, clampedY, panelSize.width, panelSize.height);
  }

  Widget _buildPanel(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    // 面板本体不带阴影：阴影由外层 _PanelShadowPainter 画在玻璃外侧，
    // 避免半透明玻璃把面板底下的阴影透成灰色条带。
    return ClipRRect(
      borderRadius: BorderRadius.circular(_endRadius),
      child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: cs.surfaceContainer.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(_endRadius),
              border: Border.all(
                color: cs.outlineVariant.withValues(alpha: 0.8),
                width: 1,
              ),
            ),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                if (widget.title != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 6),
                    child: Text(
                      widget.title!,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.w600,
                        color: cs.onSurface,
                        decoration: TextDecoration.none,
                      ),
                    ),
                  ),
                if (widget.searchHint != null)
                  Padding(
                    padding: const EdgeInsets.fromLTRB(12, 6, 12, 8),
                    child: TeakTextField(
                      controller: widget.searchController,
                      label: widget.searchHint!,
                      autofocus: true,
                      singleLine: true,
                      insideMargin: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 10,
                      ),
                      cornerRadius: 12,
                      textStyle: const TextStyle(fontSize: 14),
                      colors: TeakTextFieldColors(
                        backgroundColor:
                            cs.surfaceContainerHighest.withValues(alpha: 0.55),
                        labelColor: cs.onSurfaceVariant,
                        borderColor: cs.primary,
                      ),
                    ),
                  ),
                Flexible(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 6),
                    child: _buildList(cs),
                  ),
                ),
              ],
            ),
          ),
        ),
    );
  }

  /// 自动切换懒加载列表的条目数阈值（超过即用 `ListView.builder`）。
  static const int _lazyThreshold = 40;

  bool get _useLazyList {
    if (widget.lazyList) return true;
    var count = 0;
    for (final entry in widget.entries) {
      count += entry.items.length;
      if (count > _lazyThreshold) return true;
    }
    return false;
  }

  Widget _buildList(TeakColorScheme cs) {
    final rows = _flattenRows();
    if (rows.isEmpty) {
      return SingleChildScrollView(
        padding: const EdgeInsets.only(top: 6),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Text(
            widget.emptySearchText,
            style: TextStyle(
              fontSize: 14,
              color: cs.onSurfaceVariant,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
    }
    if (_useLazyList) {
      return ListView.builder(
        primary: false,
        padding: const EdgeInsets.only(top: 6),
        itemCount: rows.length,
        itemBuilder: (context, index) {
          final row = rows[index];
          if (row.isDivider) return _buildDivider(cs);
          final item = row.item!;
          return _TeakDropdownRow(
            item: item,
            enabled: row.enabled,
            contentColor: cs.onSurface,
            selectedColor: cs.primary,
            onTap: () => widget.onSelect(item),
          );
        },
      );
    }
    return SingleChildScrollView(
      padding: const EdgeInsets.only(top: 6),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final row in rows)
            if (row.isDivider)
              _buildDivider(cs)
            else
              _TeakDropdownRow(
                item: row.item!,
                enabled: row.enabled,
                contentColor: cs.onSurface,
                selectedColor: cs.primary,
                onTap: () => widget.onSelect(row.item!),
              ),
        ],
      ),
    );
  }

  Widget _buildDivider(TeakColorScheme cs) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      child: Container(
        height: 1,
        color: cs.outlineVariant.withValues(alpha: 0.7),
      ),
    );
  }

  List<_DropdownPanelRow> _flattenRows() {
    final visible = <TeakDropdownEntry>[];
    for (final TeakDropdownEntry entry in widget.entries) {
      final items = entry.items.where(_matches).toList();
      if (items.isEmpty) continue;
      visible.add(TeakDropdownEntry(items: items, enabled: entry.enabled));
    }
    if (visible.isEmpty) return const [];
    final rows = <_DropdownPanelRow>[];
    for (int i = 0; i < visible.length; i++) {
      final entry = visible[i];
      for (final item in entry.items) {
        rows.add(_DropdownPanelRow.item(item, entry.enabled && item.enabled));
      }
      if (i != visible.length - 1) {
        rows.add(const _DropdownPanelRow.divider());
      }
    }
    return rows;
  }
}

/// 弹层列表的扁平行模型（普通条目 / 组间分隔线），供懒加载列表按下标取用。
class _DropdownPanelRow {
  const _DropdownPanelRow.item(this.item, this.enabled) : isDivider = false;
  const _DropdownPanelRow.divider()
      : item = null,
        enabled = false,
        isDivider = true;

  final TeakDropdownItem? item;
  final bool enabled;
  final bool isDivider;
}

/// 菜单行：对齐 Miuix 菜单规格（44dp 行高 / 16dp 横向内距 / 15sp）。
class _TeakDropdownRow extends StatefulWidget {
  const _TeakDropdownRow({
    required this.item,
    required this.enabled,
    required this.contentColor,
    required this.selectedColor,
    required this.onTap,
  });

  final TeakDropdownItem item;
  final bool enabled;
  final Color contentColor;
  final Color selectedColor;
  final VoidCallback onTap;

  @override
  State<_TeakDropdownRow> createState() => _TeakDropdownRowState();
}

class _TeakDropdownRowState extends State<_TeakDropdownRow> {
  bool _hovered = false;
  bool _pressed = false;

  @override
  Widget build(BuildContext context) {
    final Color textColor = !widget.enabled
        ? widget.contentColor.withValues(alpha: 0.38)
        : (widget.item.selected ? widget.selectedColor : widget.contentColor);
    final TextStyle textStyle = widget.item.textStyle == null
        ? TextStyle(
            fontSize: 15,
            color: textColor,
            fontWeight:
                widget.item.selected ? FontWeight.w500 : FontWeight.w400,
            decoration: TextDecoration.none,
          )
        : widget.item.textStyle!.copyWith(
            fontSize: 15,
            color: textColor,
            fontWeight: widget.item.textStyle!.fontWeight ??
                (widget.item.selected ? FontWeight.w500 : FontWeight.w400),
            decoration: TextDecoration.none,
          );
    final Color summaryColor = widget.enabled
        ? widget.contentColor.withValues(alpha: 0.65)
        : widget.contentColor.withValues(alpha: 0.38);
    final double highlight = _pressed ? 0.12 : (_hovered ? 0.06 : 0.0);
    final Widget row = Container(
      constraints: const BoxConstraints(minHeight: 44),
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 11),
      decoration: BoxDecoration(
        color: widget.contentColor.withValues(alpha: highlight),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          if (widget.item.icon != null) ...[
            IconTheme(
              data: IconThemeData(color: textColor, size: 20),
              child: widget.item.icon!,
            ),
            const SizedBox(width: 10),
          ],
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  widget.item.text,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: textStyle,
                ),
                if (widget.item.summary != null) ...[
                  const SizedBox(height: 2),
                  Text(
                    widget.item.summary!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 13,
                      color: summaryColor,
                      decoration: TextDecoration.none,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (widget.item.selected) ...[
            const SizedBox(width: 10),
            _TeakCheckMark(color: widget.selectedColor),
          ],
        ],
      ),
    );

    if (!widget.enabled) return row;

    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() {
        _hovered = false;
        _pressed = false;
      }),
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTapDown: (_) => setState(() => _pressed = true),
        onTapUp: (_) => setState(() => _pressed = false),
        onTapCancel: () => setState(() => _pressed = false),
        onTap: widget.onTap,
        child: row,
      ),
    );
  }
}

/// Teak 选中勾：短折线（不依赖图标字体）。
class _TeakCheckMark extends StatelessWidget {
  const _TeakCheckMark({required this.color});

  final Color color;

  @override
  Widget build(BuildContext context) {
    return SizedBox(
      width: 16,
      height: 16,
      child: CustomPaint(painter: _TeakCheckPainter(color)),
    );
  }
}

/// 面板外阴影：只画在玻璃面板轮廓**之外**，避免半透明面板透出灰色阴影。
class _PanelShadowPainter extends CustomPainter {
  const _PanelShadowPainter({
    required this.panelSize,
    required this.radius,
    required this.color,
  });

  final Size panelSize;
  final double radius;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    const double pad = 48;
    final Rect panelRect =
        Rect.fromLTWH(pad, pad, panelSize.width, panelSize.height);
    final RRect inner =
        RRect.fromRectAndRadius(panelRect, Radius.circular(radius));
    final Path outer = Path()..addRect(Offset.zero & size);
    final Path innerPath = Path()..addRRect(inner);
    canvas.save();
    // 裁掉与面板重叠的区域，仅保留面板外侧的阴影。
    canvas.clipPath(
      Path.combine(PathOperation.difference, outer, innerPath),
    );
    final Paint paint = Paint()
      ..color = color
      ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 15.5);
    canvas.drawRRect(inner.shift(const Offset(0, 10)), paint);
    canvas.restore();
  }

  @override
  bool shouldRepaint(_PanelShadowPainter oldDelegate) =>
      oldDelegate.panelSize != panelSize ||
      oldDelegate.radius != radius ||
      oldDelegate.color != color;
}

class _TeakCheckPainter extends CustomPainter {
  const _TeakCheckPainter(this.color);

  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final Paint paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1.8
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final Path path = Path()
      ..moveTo(size.width * 0.18, size.height * 0.52)
      ..lineTo(size.width * 0.42, size.height * 0.76)
      ..lineTo(size.width * 0.84, size.height * 0.26);
    canvas.drawPath(path, paint);
  }

  @override
  bool shouldRepaint(_TeakCheckPainter oldDelegate) =>
      oldDelegate.color != color;
}

/// 首帧尺寸测量（离屏布局后回传，随后启动弧线生长）。
class _MeasureSize extends SingleChildRenderObjectWidget {
  const _MeasureSize({required this.onSize, required super.child});

  final ValueChanged<Size> onSize;

  @override
  RenderObject createRenderObject(BuildContext context) =>
      _RenderMeasureSize(onSize);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderMeasureSize renderObject,
  ) {
    renderObject.onSize = onSize;
  }
}

class _RenderMeasureSize extends RenderProxyBox {
  _RenderMeasureSize(this.onSize);

  ValueChanged<Size> onSize;
  Size? _lastReported;

  @override
  void performLayout() {
    super.performLayout();
    final Size measured = size;
    if (measured != _lastReported && measured.isFinite) {
      _lastReported = measured;
      WidgetsBinding.instance.addPostFrameCallback((_) => onSize(measured));
    }
  }
}

/// 首帧测量用的定位委托（固定宽度、约束高度）。
class _TeakDropdownLayout extends SingleChildLayoutDelegate {
  _TeakDropdownLayout({
    required this.triggerRect,
    this.valueAnchorRect,
    required this.gap,
    required this.inset,
    required this.width,
    required this.maxHeight,
  });

  final Rect triggerRect;
  final Rect? valueAnchorRect;
  final double gap;
  final double inset;
  final double width;
  final double maxHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    return BoxConstraints(
      minWidth: width,
      maxWidth: width,
      maxHeight: math.max(
        0.0,
        math.min(maxHeight, constraints.maxHeight - inset * 2),
      ),
    );
  }

  @override
  Offset getPositionForChild(Size size, Size childSize) {
    final valueAnchor = valueAnchorRect;
    if (valueAnchor != null) {
      final bounds = Rect.fromLTRB(
        inset,
        inset,
        size.width - inset,
        size.height - inset,
      );
      final below = bounds.bottom - triggerRect.top;
      final above = triggerRect.bottom - bounds.top;
      final alignTop = childSize.height <= below || below >= above;
      final y = alignTop ? triggerRect.top : triggerRect.bottom - childSize.height;
      final alignLeft = valueAnchor.center.dx <= bounds.center.dx;
      final wantedLeft =
          alignLeft ? valueAnchor.left : valueAnchor.right - childSize.width;
      return Offset(
        wantedLeft
            .clamp(bounds.left, math.max(bounds.left, bounds.right - childSize.width))
            .toDouble(),
        y
            .clamp(bounds.top, math.max(bounds.top, bounds.bottom - childSize.height))
            .toDouble(),
      );
    }
    final double spaceBelow = size.height - triggerRect.bottom - gap - inset;
    final double spaceAbove = triggerRect.top - gap - inset;
    final double y = spaceAbove > spaceBelow
        ? triggerRect.top - gap - childSize.height
        : triggerRect.bottom + gap;
    return Offset(
      triggerRect.left
          .clamp(inset, math.max(inset, size.width - childSize.width - inset))
          .toDouble(),
      y
          .clamp(inset, math.max(inset, size.height - childSize.height - inset))
          .toDouble(),
    );
  }

  @override
  bool shouldRelayout(_TeakDropdownLayout oldDelegate) =>
      triggerRect != oldDelegate.triggerRect ||
      valueAnchorRect != oldDelegate.valueAnchorRect ||
      gap != oldDelegate.gap ||
      inset != oldDelegate.inset ||
      width != oldDelegate.width ||
      maxHeight != oldDelegate.maxHeight;
}
