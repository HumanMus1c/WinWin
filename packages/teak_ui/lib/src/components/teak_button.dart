import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart'
    show MiuixButton, MiuixButtonColors, MiuixButtonDefaults;

/// Teak 按钮配色（镜像 Miuix `ButtonColors`）。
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

  MiuixButtonColors _toMiuix() => MiuixButtonColors(
        color: color,
        disabledColor: disabledColor,
        contentColor: contentColor,
        disabledContentColor: disabledContentColor,
      );
}

/// Teak 按钮默认值（镜像 Miuix `ButtonDefaults`）。
class TeakButtonDefaults {
  TeakButtonDefaults._();

  static const double minWidth = MiuixButtonDefaults.minWidth;
  static const double minHeight = MiuixButtonDefaults.minHeight;
  static const double cornerRadius = MiuixButtonDefaults.cornerRadius;
  static const EdgeInsets insideMargin = MiuixButtonDefaults.insideMargin;

  /// 主色按钮配色（品牌 primary 底 + onPrimary 内容）。
  static TeakButtonColors primaryColors(BuildContext context) {
    final c = MiuixButtonDefaults.buttonColorsPrimary(context);
    return TeakButtonColors(
      color: c.color,
      disabledColor: c.disabledColor,
      contentColor: c.contentColor,
      disabledContentColor: c.disabledContentColor,
    );
  }
}

/// Teak 按钮。
///
/// 当前实现临时委托 flutter_miuix；后续批次替换为 teak_ui 原生实现，
/// app 侧 [TeakButton] API 保持不变。
class TeakButton extends StatelessWidget {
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

  /// 配色；null 时取默认次级按钮配色。
  final TeakButtonColors? colors;

  final EdgeInsetsGeometry insideMargin;

  @override
  Widget build(BuildContext context) => MiuixButton(
        onPressed: onPressed,
        enabled: enabled,
        cornerRadius: cornerRadius,
        minWidth: minWidth,
        minHeight: minHeight,
        colors: colors?._toMiuix(),
        insideMargin: insideMargin,
        child: child,
      );
}
