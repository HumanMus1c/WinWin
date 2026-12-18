import 'dart:math' as math;
import 'dart:ui' show ImageFilter;

import 'package:flutter/rendering.dart' show RenderProxyBox;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';
import 'teak_dropdown.dart';
import 'teak_text_field.dart';

/// Teak 下拉选择菜单（bdFun HyperOS 4 口径，teak_ui 原生实现）。
///
/// - **玻璃锚定菜单**：面板带背景模糊 + 半透明卡片面 + 细描边 + 阴影；
///   从触发控件矩形生长到最终面板（尺寸/圆角插值，内容固定不重排）；
/// - 可选搜索框（[searchHint]），按条目文本实时过滤；
/// - 分组（[TeakDropdownEntry]）之间细分隔线，选中行品牌粉 + 自绘勾选；
/// - 行规格对齐 Miuix 菜单：15sp、44dp 行高、16dp 横向内距；
/// - 点击外部 / Esc 收起；选择后自动收起并回调条目 `onClick`。
class TeakDropdownMenu extends StatefulWidget {
  const TeakDropdownMenu({
    super.key,
    required this.entries,
    required this.child,
    this.title,
    this.searchHint,
    this.maxHeight = 420,
    this.maxWidth = 320,
    this.minWidth = 220,
    this.onOpenChanged,
  });

  final List<TeakDropdownEntry> entries;

  /// 触发器（点击由本组件接管，不吞掉 child 自身 hover 视觉）。
  final Widget child;

  /// 面板标题；null 时不渲染标题行。
  final String? title;

  /// 搜索占位；null 时不渲染搜索框。
  final String? searchHint;

  final double maxHeight;
  final double maxWidth;
  final double minWidth;

  /// 展开态变化回调（true＝已展开）。
  final ValueChanged<bool>? onOpenChanged;

  @override
  State<TeakDropdownMenu> createState() => _TeakDropdownMenuState();
}

class _TeakDropdownMenuState extends State<TeakDropdownMenu>
    with SingleTickerProviderStateMixin {
  OverlayEntry? _entry;
  late final AnimationController _anim = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 220),
    reverseDuration: const Duration(milliseconds: 140),
  );
  final FocusNode _focusNode = FocusNode(debugLabel: 'TeakDropdownMenu');
  final TextEditingController _searchController = TextEditingController();

  @override
  void dispose() {
    _entry?.remove();
    _entry = null;
    _focusNode.dispose();
    _searchController.dispose();
    _anim.dispose();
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
    _searchController.clear();
    _entry = OverlayEntry(
      builder: (_) => _TeakDropdownOverlay(
        triggerRect: triggerRect,
        entries: widget.entries,
        title: widget.title,
        searchHint: widget.searchHint,
        searchController: _searchController,
        maxWidth: widget.maxWidth,
        minWidth: widget.minWidth,
        maxHeight: widget.maxHeight,
        animation: _anim,
        focusNode: _focusNode,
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
    _anim.reverse().whenComplete(entry.remove);
  }

  void _handleSelect(TeakDropdownItem item) {
    item.onClick?.call();
    Future<void>.delayed(const Duration(milliseconds: 120), () {
      if (_entry != null) _close();
    });
  }

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: _toggle,
      child: widget.child,
    );
  }
}

/// 弹层宿主：测量 → 从触发矩形生长 → 玻璃面板。
class _TeakDropdownOverlay extends StatefulWidget {
  const _TeakDropdownOverlay({
    required this.triggerRect,
    required this.entries,
    required this.title,
    required this.searchHint,
    required this.searchController,
    required this.maxWidth,
    required this.minWidth,
    required this.maxHeight,
    required this.animation,
    required this.focusNode,
    required this.onDismiss,
    required this.onSelect,
  });

  final Rect triggerRect;
  final List<TeakDropdownEntry> entries;
  final String? title;
  final String? searchHint;
  final TextEditingController searchController;
  final double maxWidth;
  final double minWidth;
  final double maxHeight;
  final AnimationController animation;
  final FocusNode focusNode;
  final VoidCallback onDismiss;
  final ValueChanged<TeakDropdownItem> onSelect;

  @override
  State<_TeakDropdownOverlay> createState() => _TeakDropdownOverlayState();
}

class _TeakDropdownOverlayState extends State<_TeakDropdownOverlay> {
  static const double _gap = 6;
  static const double _screenInset = 12;

  String _query = '';
  Size? _panelSize;

  @override
  void initState() {
    super.initState();
    widget.searchController.addListener(_onQueryChanged);
  }

  @override
  void dispose() {
    widget.searchController.removeListener(_onQueryChanged);
    super.dispose();
  }

  void _onQueryChanged() {
    final String next = widget.searchController.text.trim().toLowerCase();
    if (next == _query) return;
    setState(() => _query = next);
  }

  bool _matches(TeakDropdownItem item) {
    if (_query.isEmpty) return true;
    return item.text.toLowerCase().contains(_query);
  }

  void _onMeasured(Size size) {
    if (!mounted || _panelSize != null) return;
    setState(() => _panelSize = size);
    widget.animation.forward(from: 0);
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

    // 第一帧：以最终约束离屏测量高度，随后启动生长动画。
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
                  gap: _gap,
                  inset: _screenInset,
                  width: width,
                  height: null,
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
    final bool placeAbove = _spaceAbove(media) > _spaceBelow(media);
    final Rect finalRect = _resolveRect(media, width, panelSize.height);

    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: _onKeyEvent,
      child: AnimatedBuilder(
        animation: widget.animation,
        builder: (context, child) {
          final double t = Curves.easeOutCubic.transform(widget.animation.value);
          final Rect rect = Rect.lerp(widget.triggerRect, finalRect, t)!;
          final double radius = 10 + 6 * t;
          final double opacity = Curves.easeOut.transform(
            Interval(0, 0.35).transform(widget.animation.value),
          );
          return Stack(
            children: <Widget>[
              listener,
              Positioned.fromRect(
                rect: rect,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(radius),
                  child: Opacity(
                    opacity: opacity,
                    child: OverflowBox(
                      alignment: placeAbove
                          ? Alignment.bottomLeft
                          : Alignment.topLeft,
                      minWidth: panelSize.width,
                      maxWidth: panelSize.width,
                      minHeight: panelSize.height,
                      maxHeight: panelSize.height,
                      child: child,
                    ),
                  ),
                ),
              ),
            ],
          );
        },
        child: SizedBox(
          width: panelSize.width,
          height: panelSize.height,
          child: _buildPanel(context),
        ),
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

  Rect _resolveRect(MediaQueryData media, double width, double height) {
    final double spaceBelow = _spaceBelow(media);
    final double spaceAbove = _spaceAbove(media);
    final double y = spaceAbove > spaceBelow
        ? widget.triggerRect.top - _gap - height
        : widget.triggerRect.bottom + _gap;
    final double x = widget.triggerRect.left
        .clamp(
          _screenInset,
          math.max(_screenInset, media.size.width - width - _screenInset),
        )
        .toDouble();
    final double clampedY = y
        .clamp(
          _screenInset,
          math.max(_screenInset, media.size.height - height - _screenInset),
        )
        .toDouble();
    return Rect.fromLTWH(x, clampedY, width, height);
  }

  Widget _buildPanel(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    return Container(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(16),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: cs.scrim.withValues(alpha: 0.22),
            blurRadius: 26,
            offset: const Offset(0, 12),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(16),
        child: BackdropFilter(
          filter: ImageFilter.blur(sigmaX: 24, sigmaY: 24),
          child: DecoratedBox(
            decoration: BoxDecoration(
              color: cs.surfaceContainer.withValues(alpha: 0.78),
              borderRadius: BorderRadius.circular(16),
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
                    padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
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
                    child: SingleChildScrollView(
                      padding: const EdgeInsets.only(top: 6),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: _buildRows(cs),
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  List<Widget> _buildRows(TeakColorScheme cs) {
    final rows = <Widget>[];
    final visible = <TeakDropdownEntry>[];
    for (final TeakDropdownEntry entry in widget.entries) {
      final items = entry.items.where(_matches).toList();
      if (items.isEmpty) continue;
      visible.add(TeakDropdownEntry(items: items, enabled: entry.enabled));
    }
    if (visible.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
          child: Text(
            '没有匹配的国家/地区',
            style: TextStyle(
              fontSize: 14,
              color: cs.onSurfaceVariant,
              decoration: TextDecoration.none,
            ),
          ),
        ),
      );
      return rows;
    }
    for (int i = 0; i < visible.length; i++) {
      final entry = visible[i];
      for (final TeakDropdownItem item in entry.items) {
        rows.add(
          _TeakDropdownRow(
            item: item,
            enabled: entry.enabled && item.enabled,
            contentColor: cs.onSurface,
            selectedColor: cs.primary,
            onTap: () => widget.onSelect(item),
          ),
        );
      }
      if (i != visible.length - 1) {
        rows.add(
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
            child: Container(
              height: 1,
              color: cs.outlineVariant.withValues(alpha: 0.7),
            ),
          ),
        );
      }
    }
    return rows;
  }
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
            child: Text(
              widget.item.text,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: 15,
                color: textColor,
                fontWeight:
                    widget.item.selected ? FontWeight.w500 : FontWeight.w400,
                decoration: TextDecoration.none,
              ),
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

/// 首帧尺寸测量（离屏布局后回传，随后启动生长动画）。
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
    required this.gap,
    required this.inset,
    required this.width,
    required this.height,
    required this.maxHeight,
  });

  final Rect triggerRect;
  final double gap;
  final double inset;
  final double width;
  final double? height;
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
      gap != oldDelegate.gap ||
      inset != oldDelegate.inset ||
      width != oldDelegate.width ||
      height != oldDelegate.height ||
      maxHeight != oldDelegate.maxHeight;
}
