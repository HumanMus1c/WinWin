import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart'
    show MiuixIconButton, MiuixIconButtonDefaults;

/// Teak 图标按钮。
///
/// 当前实现临时委托 flutter_miuix；后续批次替换为 teak_ui 原生实现，
/// app 侧 [TeakIconButton] API 保持不变。
class TeakIconButton extends StatelessWidget {
  const TeakIconButton({
    super.key,
    required this.onPressed,
    required this.child,
    this.enabled = true,
    this.backgroundColor,
    this.cornerRadius = MiuixIconButtonDefaults.cornerRadius,
    this.minHeight = MiuixIconButtonDefaults.minHeight,
    this.minWidth = MiuixIconButtonDefaults.minWidth,
    this.holdDownState = false,
  });

  final VoidCallback? onPressed;
  final Widget child;
  final bool enabled;

  /// 背景色；null 表示透明。
  final Color? backgroundColor;

  final double cornerRadius;
  final double minHeight;
  final double minWidth;

  /// 强制按住视觉态（下拉菜单展开期间置 true）。
  final bool holdDownState;

  @override
  Widget build(BuildContext context) => MiuixIconButton(
        onPressed: onPressed,
        enabled: enabled,
        backgroundColor: backgroundColor,
        cornerRadius: cornerRadius,
        minHeight: minHeight,
        minWidth: minWidth,
        holdDownState: holdDownState,
        child: child,
      );
}
