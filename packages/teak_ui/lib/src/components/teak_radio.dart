import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';

/// Teak 单选钮默认值（HyperOS 4 口径）。
class TeakRadioDefaults {
  TeakRadioDefaults._();

  /// 外环直径。
  static const double size = 20;

  /// 外环描边宽度。
  static const double strokeWidth = 2;

  /// 选中内圆直径。
  static const double dotSize = 10;
}

/// Teak 单选钮（teak_ui 原生实现，不委托 flutter_miuix）。
///
/// HyperOS 4 观感：默认 20dp 细环，选中时环与内圆同时取品牌 primary，
/// 内圆以 160ms 缩放淡入。仅负责视觉，点击语义由宿主（选项行）承载。
class TeakRadioButton extends StatelessWidget {
  const TeakRadioButton({
    super.key,
    required this.selected,
    this.enabled = true,
    this.size = TeakRadioDefaults.size,
  });

  final bool selected;
  final bool enabled;
  final double size;

  @override
  Widget build(BuildContext context) {
    final colors = TeakTheme.of(context).colors;
    final disabledAlpha = enabled ? 1.0 : 0.38;
    final Color ring = selected
        ? colors.primary.withValues(alpha: disabledAlpha)
        : colors.onSurfaceVariant.withValues(alpha: 0.5 * disabledAlpha);
    final Color dot = colors.primary.withValues(alpha: disabledAlpha);

    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween<double>(begin: 0, end: selected ? 1 : 0),
        duration: const Duration(milliseconds: 160),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          painter: _TeakRadioPainter(
            ringColor: ring,
            dotColor: dot,
            progress: t,
          ),
        ),
      ),
    );
  }
}

class _TeakRadioPainter extends CustomPainter {
  _TeakRadioPainter({
    required this.ringColor,
    required this.dotColor,
    required this.progress,
  });

  final Color ringColor;
  final Color dotColor;
  final double progress;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - TeakRadioDefaults.strokeWidth / 2;
    canvas.drawCircle(
      center,
      radius,
      Paint()
        ..color = ringColor
        ..style = PaintingStyle.stroke
        ..strokeWidth = TeakRadioDefaults.strokeWidth,
    );
    if (progress > 0) {
      canvas.drawCircle(
        center,
        TeakRadioDefaults.dotSize / 2 * progress,
        Paint()..color = dotColor,
      );
    }
  }

  @override
  bool shouldRepaint(_TeakRadioPainter oldDelegate) =>
      ringColor != oldDelegate.ringColor ||
      dotColor != oldDelegate.dotColor ||
      progress != oldDelegate.progress;
}
