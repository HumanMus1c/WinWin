import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';

/// Teak 按钮配色。
@immutable
class TeakButtonColors {
  const TeakButtonColors({
    required this.color,
    required this.disabledColor,
    required this.contentColor,
    required this.disabledContentColor,
  });

  final Color color;
  final Color disabledColor;
  final Color contentColor;
  final Color disabledContentColor;
}

/// Teak 按钮默认值（HyperOS 4 口径）。
class TeakButtonDefaults {
  TeakButtonDefaults._();

  static const double minWidth = 58;
  static const double minHeight = 40;
  static const double cornerRadius = 16;
  static const EdgeInsets insideMargin =
      EdgeInsets.symmetric(horizontal: 16, vertical: 13);

  /// 主色按钮配色（品牌 primary 底 + onPrimary 内容）。
  static TeakButtonColors primaryColors(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return TeakButtonColors(
      color: cs.primary,
      disabledColor: cs.primary.withValues(alpha: 0.35),
      contentColor: cs.onPrimary,
      disabledContentColor: cs.onPrimary.withValues(alpha: 0.6),
    );
  }

  /// 次级按钮配色（中性面 + onSurface 内容，HyperOS 中性口径）。
  static TeakButtonColors secondaryColors(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return TeakButtonColors(
      color: cs.surfaceContainerHighest,
      disabledColor: cs.surfaceContainerHighest.withValues(alpha: 0.6),
      contentColor: cs.onSurface,
      disabledContentColor: cs.onSurface.withValues(alpha: 0.38),
    );
  }
}

/// Teak 按钮（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// HyperOS 4 观感：超椭圆圆角、纯色面、按压轻微下沉 + 悬停提亮；
/// 键盘 Enter/Space 可激活，禁用态降透明。
class TeakButton extends StatefulWidget {
  const TeakButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.enabled = true,
    this.cornerRadius = TeakButtonDefaults.cornerRadius,
    this.minWidth = TeakButtonDefaults.minWidth,
    this.minHeight = TeakButtonDefaults.minHeight,
    this.colors,
    this.insideMargin = TeakButtonDefaults.insideMargin,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool enabled;
  final double cornerRadius;
  final double minWidth;
  final double minHeight;

  /// 配色；null 时取次级按钮配色。
  final TeakButtonColors? colors;

  final EdgeInsetsGeometry insideMargin;

  @override
  State<TeakButton> createState() => _TeakButtonState();
}

class _TeakButtonState extends State<TeakButton> {
  bool _pressed = false;
  bool _hovered = false;

  bool get _effectiveEnabled => widget.enabled && widget.onPressed != null;

  void _setPressed(bool value) {
    if (!_effectiveEnabled || _pressed == value) return;
    setState(() => _pressed = value);
  }

  @override
  Widget build(BuildContext context) {
    final colors =
        widget.colors ?? TeakButtonDefaults.secondaryColors(context);
    final Color base = _effectiveEnabled ? colors.color : colors.disabledColor;
    final Color foreground = _effectiveEnabled
        ? colors.contentColor
        : colors.disabledContentColor;
    // 按压 / 悬停遮罩：以内容色叠加，暗色下提亮、亮色下压暗。
    final double overlayAlpha = _pressed ? 0.10 : (_hovered ? 0.06 : 0.0);
    final Color surface = overlayAlpha == 0
        ? base
        : Color.alphaBlend(
            foreground.withValues(alpha: overlayAlpha),
            base,
          );

    final Widget content = ConstrainedBox(
      constraints:
          BoxConstraints(minWidth: widget.minWidth, minHeight: widget.minHeight),
      child: Padding(
        padding: widget.insideMargin,
        child: DefaultTextStyle.merge(
          textAlign: TextAlign.center,
          style: TextStyle(
            fontSize: 17,
            fontWeight: FontWeight.w500,
            height: 1.2,
            color: foreground,
            decoration: TextDecoration.none,
          ),
          child: IconTheme.merge(
            data: IconThemeData(color: foreground, size: 18),
            child: widget.child,
          ),
        ),
      ),
    );

    final Widget body = AnimatedScale(
      scale: _pressed ? 0.96 : 1.0,
      duration: Duration(milliseconds: _pressed ? 90 : 160),
      curve: Curves.easeOutCubic,
      child: DecoratedBox(
        decoration: ShapeDecoration(
          color: surface,
          shape: RoundedSuperellipseBorder(
            borderRadius: BorderRadius.circular(widget.cornerRadius),
          ),
        ),
        child: Center(widthFactor: 1, heightFactor: 1, child: content),
      ),
    );

    return Semantics(
      button: true,
      enabled: _effectiveEnabled,
      onTap: _effectiveEnabled ? widget.onPressed : null,
      child: FocusableActionDetector(
        enabled: _effectiveEnabled,
        onShowHoverHighlight: (value) => setState(() => _hovered = value),
        shortcuts: const <ShortcutActivator, Intent>{
          SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
          SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
        },
        actions: <Type, Action<Intent>>{
          ActivateIntent: CallbackAction<ActivateIntent>(
            onInvoke: (_) {
              widget.onPressed?.call();
              return null;
            },
          ),
        },
        child: MouseRegion(
          cursor: _effectiveEnabled
              ? SystemMouseCursors.click
              : SystemMouseCursors.basic,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: (_) => _setPressed(true),
            onTapUp: (_) => _setPressed(false),
            onTapCancel: () => _setPressed(false),
            onTap: _effectiveEnabled ? widget.onPressed : null,
            child: body,
          ),
        ),
      ),
    );
  }
}
