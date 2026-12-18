import 'dart:ui' show lerpDouble;

import 'package:flutter/services.dart' show HapticFeedback, LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';

/// Teak 开关配色。
@immutable
class TeakSwitchColors {
  const TeakSwitchColors({
    required this.checkedThumbColor,
    required this.uncheckedThumbColor,
    required this.disabledCheckedThumbColor,
    required this.disabledUncheckedThumbColor,
    required this.checkedTrackColor,
    required this.uncheckedTrackColor,
    required this.disabledCheckedTrackColor,
    required this.disabledUncheckedTrackColor,
  });

  final Color checkedThumbColor;
  final Color uncheckedThumbColor;
  final Color disabledCheckedThumbColor;
  final Color disabledUncheckedThumbColor;
  final Color checkedTrackColor;
  final Color uncheckedTrackColor;
  final Color disabledCheckedTrackColor;
  final Color disabledUncheckedTrackColor;
}

/// Teak 开关默认值（HyperOS 4 口径）。
class TeakSwitchDefaults {
  TeakSwitchDefaults._();

  static const double trackWidth = 49;
  static const double trackHeight = 28;
  static const double thumbSize = 20;
  static const double thumbOffsetOff = 4;
  static const double thumbOffsetOn = 25;
  static const double thumbScaleActive = 1.1;

  static TeakSwitchColors switchColors(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    // HyperOS：thumb 恒白；开=品牌 primary 轨道，关=中性容器面。
    return TeakSwitchColors(
      checkedThumbColor: cs.onPrimary,
      uncheckedThumbColor: cs.onPrimary,
      disabledCheckedThumbColor: cs.onPrimary.withValues(alpha: 0.8),
      disabledUncheckedThumbColor: cs.onPrimary.withValues(alpha: 0.6),
      checkedTrackColor: cs.primary,
      uncheckedTrackColor: cs.surfaceContainerHighest,
      disabledCheckedTrackColor: cs.primary.withValues(alpha: 0.35),
      disabledUncheckedTrackColor:
          cs.surfaceContainerHighest.withValues(alpha: 0.5),
    );
  }
}

/// Teak 开关（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// 49×28 胶囊轨道 + 20dp 圆形 thumb；支持点击、水平拖拽、Enter/Space
/// 键盘切换；按压 / 悬停 / 拖拽时 thumb 放大到 1.1，聚焦显示品牌描边环。
class TeakSwitch extends StatefulWidget {
  const TeakSwitch({
    super.key,
    required this.value,
    required this.onChanged,
    this.enabled = true,
    this.colors,
  });

  final bool value;
  final ValueChanged<bool>? onChanged;
  final bool enabled;
  final TeakSwitchColors? colors;

  @override
  State<TeakSwitch> createState() => _TeakSwitchState();
}

class _TeakSwitchState extends State<TeakSwitch>
    with SingleTickerProviderStateMixin {
  late final AnimationController _pos = AnimationController(
    vsync: this,
    duration: const Duration(milliseconds: 180),
    value: widget.value ? 1.0 : 0.0,
  );

  bool _pressed = false;
  bool _hovered = false;
  bool _dragging = false;
  bool _focused = false;
  double _dragOffset = 0;

  bool get _effectiveEnabled => widget.enabled && widget.onChanged != null;

  bool get _isRtl => Directionality.of(context) == TextDirection.rtl;

  bool get _thumbActive => _pressed || _hovered || _dragging;

  @override
  void didUpdateWidget(TeakSwitch oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.value != widget.value) {
      _pos.animateTo(
        widget.value ? 1.0 : 0.0,
        curve: Curves.easeOutCubic,
      );
    }
  }

  @override
  void dispose() {
    _pos.dispose();
    super.dispose();
  }

  void _toggle() {
    widget.onChanged?.call(!widget.value);
    HapticFeedback.lightImpact();
  }

  void _onDragStart(DragStartDetails details) {
    if (!_effectiveEnabled) return;
    setState(() {
      _pressed = false;
      _dragging = true;
      _dragOffset = 0;
    });
  }

  void _onDragUpdate(DragUpdateDetails details) {
    if (!_effectiveEnabled) return;
    final delta = _isRtl ? -details.delta.dx : details.delta.dx;
    _dragOffset = (_dragOffset + delta).clamp(-21.0, 21.0);
    final base = widget.value ? 1.0 : 0.0;
    _pos.value = (base + _dragOffset / 21.0).clamp(0.0, 1.0);
  }

  void _onDragEnd(DragEndDetails details) {
    if (!_effectiveEnabled) return;
    final bool toggle = _dragOffset.abs() > 21.0 / 2;
    final bool target = toggle ? !widget.value : widget.value;
    if (toggle) _toggle();
    setState(() {
      _dragging = false;
      _dragOffset = 0;
    });
    _pos.animateTo(target ? 1.0 : 0.0, curve: Curves.easeOutCubic);
  }

  void _onDragCancel() {
    setState(() {
      _dragging = false;
      _dragOffset = 0;
    });
    _pos.animateTo(widget.value ? 1.0 : 0.0, curve: Curves.easeOutCubic);
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors ?? TeakSwitchDefaults.switchColors(context);
    final cs = TeakTheme.of(context).colors;
    final enabled = _effectiveEnabled;

    final trackColor = widget.value
        ? (enabled ? colors.checkedTrackColor : colors.disabledCheckedTrackColor)
        : (enabled
            ? colors.uncheckedTrackColor
            : colors.disabledUncheckedTrackColor);
    final thumbColor = widget.value
        ? (enabled
            ? colors.checkedThumbColor
            : colors.disabledCheckedThumbColor)
        : (enabled
            ? colors.uncheckedThumbColor
            : colors.disabledUncheckedThumbColor);

    final Widget thumb = AnimatedBuilder(
      animation: _pos,
      builder: (context, child) {
        final t = _isRtl ? 1 - _pos.value : _pos.value;
        final left = lerpDouble(
          TeakSwitchDefaults.thumbOffsetOff,
          TeakSwitchDefaults.thumbOffsetOn,
          t,
        )!;
        return Positioned(
          left: left,
          top: (TeakSwitchDefaults.trackHeight -
                  TeakSwitchDefaults.thumbSize) /
              2,
          child: child!,
        );
      },
      child: AnimatedScale(
        scale: (enabled && _thumbActive)
            ? TeakSwitchDefaults.thumbScaleActive
            : 1.0,
        duration: const Duration(milliseconds: 150),
        curve: Curves.easeOutCubic,
        child: Container(
          width: TeakSwitchDefaults.thumbSize,
          height: TeakSwitchDefaults.thumbSize,
          decoration: BoxDecoration(
            color: thumbColor,
            shape: BoxShape.circle,
            boxShadow: <BoxShadow>[
              BoxShadow(
                color: const Color(0xFF000000).withValues(alpha: 0.18),
                blurRadius: 3,
                offset: const Offset(0, 1),
              ),
            ],
          ),
        ),
      ),
    );

    return Semantics(
      container: true,
      toggled: widget.value,
      enabled: widget.enabled,
      onTap: enabled ? _toggle : null,
      child: FocusableActionDetector(
        enabled: enabled,
        onShowFocusHighlight: (value) => setState(() => _focused = value),
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              _toggle();
              return null;
            },
          ),
        },
        child: MouseRegion(
          cursor:
              enabled ? SystemMouseCursors.click : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled ? (_) => setState(() => _pressed = true) : null,
            onTapUp: enabled
                ? (_) => setState(() => _pressed = false)
                : null,
            onTapCancel:
                enabled ? () => setState(() => _pressed = false) : null,
            onTap: enabled ? _toggle : null,
            onHorizontalDragStart: enabled ? _onDragStart : null,
            onHorizontalDragUpdate: enabled ? _onDragUpdate : null,
            onHorizontalDragEnd: enabled ? _onDragEnd : null,
            onHorizontalDragCancel: enabled ? _onDragCancel : null,
            child: SizedBox(
              width: TeakSwitchDefaults.trackWidth,
              height: TeakSwitchDefaults.trackHeight,
              child: Stack(
                children: [
                  Positioned.fill(
                    child: AnimatedContainer(
                      duration: const Duration(milliseconds: 200),
                      decoration: BoxDecoration(
                        color: trackColor,
                        borderRadius: BorderRadius.circular(
                          TeakSwitchDefaults.trackHeight / 2,
                        ),
                        border: _focused
                            ? Border.all(
                                color: cs.primary.withValues(alpha: 0.5),
                                width: 2,
                              )
                            : null,
                      ),
                    ),
                  ),
                  thumb,
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
