import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart'
    show MiuixDividerDefaults, MiuixHorizontalDivider;

/// Teak 水平分隔线。
///
/// 当前实现临时委托 flutter_miuix；后续批次替换为 teak_ui 原生实现，
/// app 侧 [TeakHorizontalDivider] API 保持不变。
class TeakHorizontalDivider extends StatelessWidget {
  const TeakHorizontalDivider({
    super.key,
    this.thickness = MiuixDividerDefaults.thickness,
    this.color,
  });

  /// 线宽（默认 0.75dp，与 HyperOS 口径一致）。
  final double thickness;

  /// 线色；null 时取主题 `dividerLine`。
  final Color? color;

  @override
  Widget build(BuildContext context) => MiuixHorizontalDivider(
        thickness: thickness,
        color: color,
      );
}
