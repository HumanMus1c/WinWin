import 'dart:math' as math;

import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';
import 'teak_dropdown.dart';
import 'teak_text_field.dart';

/// Teak 下拉选择菜单（teak_ui 原生弹层，不依赖 flutter_miuix / app 层组件）。
///
/// 用途：长列表单选（如国际冠码）。触发器由 [child] 提供，点击后在根 Overlay
/// 弹出 Teak 面板：
/// - 超椭圆面板 + 细描边 + 阴影；fade + 轻微上浮动画（无回弹）；
/// - 可选搜索框（[searchHint]），按条目文本实时过滤；
/// - 分组（[TeakDropdownEntry]）之间显示细分隔线，选中行品牌粉 + 勾选；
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
    duration: const Duration(milliseconds: 160),
    reverseDuration: const Duration(milliseconds: 120),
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
    _anim.forward(from: 0);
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
    // 先给 120ms 行按压反馈，再收起。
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

/// 弹层宿主：动画 / 焦点 / 搜索过滤 / 面板渲染。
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
  final Animation<double> animation;
  final FocusNode focusNode;
  final VoidCallback onDismiss;
  final ValueChanged<TeakDropdownItem> onSelect;

  @override
  State<_TeakDropdownOverlay> createState() => _TeakDropdownOverlayState();
}

class _TeakDropdownOverlayState extends State<_TeakDropdownOverlay> {
  String _query = '';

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

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final media = MediaQuery.of(context);
    const double gap = 6;
    const double screenInset = 12;

    final double spaceBelow =
        media.size.height - widget.triggerRect.bottom - gap - screenInset;
    final double spaceAbove =
        widget.triggerRect.top - gap - screenInset;
    final bool placeAbove = spaceAbove > spaceBelow;

    final CurvedAnimation curved =
        CurvedAnimation(parent: widget.animation, curve: Curves.easeOutCubic);

    final Widget panel = FadeTransition(
      opacity: curved,
      child: ScaleTransition(
        scale: Tween<double>(begin: 0.96, end: 1).animate(curved),
        alignment: placeAbove ? Alignment.bottomLeft : Alignment.topLeft,
        child: Container(
          decoration: BoxDecoration(
            color: cs.surfaceContainer,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: cs.outlineVariant, width: 1),
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: cs.scrim.withValues(alpha: 0.18),
                blurRadius: 24,
                offset: const Offset(0, 10),
              ),
            ],
          ),
          child: ClipRRect(
            borderRadius: BorderRadius.circular(15),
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
                        backgroundColor: cs.surfaceContainerHighest,
                        labelColor: cs.onSurfaceVariant,
                        borderColor: cs.primary,
                      ),
                    ),
                  ),
                Flexible(
                  child: SingleChildScrollView(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: _buildRows(cs),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    return Focus(
      focusNode: widget.focusNode,
      onKeyEvent: (node, event) {
        if (event is KeyDownEvent &&
            event.logicalKey == LogicalKeyboardKey.escape) {
          widget.onDismiss();
          return KeyEventResult.handled;
        }
        return KeyEventResult.ignored;
      },
      child: Stack(
        children: <Widget>[
          Positioned.fill(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerDown: (_) => widget.onDismiss(),
              child: const SizedBox.expand(),
            ),
          ),
          Positioned.fill(
            child: CustomSingleChildLayout(
              delegate: _TeakDropdownLayout(
                triggerRect: widget.triggerRect,
                gap: gap,
                inset: screenInset,
                minWidth: widget.minWidth,
                maxWidth: widget.maxWidth,
                maxHeight: widget.maxHeight,
              ),
              child: panel,
            ),
          ),
        ],
      ),
    );
  }

  List<Widget> _buildRows(TeakColorScheme cs) {
    final rows = <Widget>[];
    final List<TeakDropdownEntry> visible = <TeakDropdownEntry>[];
    for (final TeakDropdownEntry entry in widget.entries) {
      final items = entry.items.where(_matches).toList();
      if (items.isEmpty) continue;
      visible.add(TeakDropdownEntry(items: items, enabled: entry.enabled));
    }
    if (visible.isEmpty) {
      rows.add(
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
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
            child: Container(height: 1, color: cs.outlineVariant),
          ),
        );
      }
    }
    return rows;
  }
}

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
      margin: const EdgeInsets.symmetric(horizontal: 6),
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: widget.contentColor.withValues(alpha: highlight),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Row(
        children: <Widget>[
          if (widget.item.icon != null) ...[
            IconTheme(
              data: IconThemeData(color: textColor, size: 18),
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
                fontSize: 14,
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

/// 弹层视窗内自适应布局（先约束尺寸，再按上下空间决定展开方向并 clamp）。
class _TeakDropdownLayout extends SingleChildLayoutDelegate {
  _TeakDropdownLayout({
    required this.triggerRect,
    required this.gap,
    required this.inset,
    required this.minWidth,
    required this.maxWidth,
    required this.maxHeight,
  });

  final Rect triggerRect;
  final double gap;
  final double inset;
  final double minWidth;
  final double maxWidth;
  final double maxHeight;

  @override
  BoxConstraints getConstraintsForChild(BoxConstraints constraints) {
    final double width = math.min(
      maxWidth,
      math.max(minWidth, constraints.maxWidth - inset * 2),
    );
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
      minWidth != oldDelegate.minWidth ||
      maxWidth != oldDelegate.maxWidth ||
      maxHeight != oldDelegate.maxHeight;
}
