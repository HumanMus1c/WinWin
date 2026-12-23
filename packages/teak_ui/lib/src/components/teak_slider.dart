import 'package:flutter/physics.dart';
import 'package:flutter/widgets.dart';

import '../theme/teak_theme.dart';

/// 进度动画弹簧（拖拽中）。
final SpringDescription _progressSpringDragging =
    SpringDescription.withDampingRatio(mass: 1, stiffness: 1755, ratio: 0.9);

/// 进度动画弹簧（非拖拽 / 回弹）。
final SpringDescription _progressSpringSettle =
    SpringDescription.withDampingRatio(mass: 1, stiffness: 322, ratio: 0.96);

/// thumb 缩放弹簧。
final SpringDescription _thumbScaleSpring =
    SpringDescription.withDampingRatio(mass: 1, stiffness: 987, ratio: 0.6);

/// 滑块颜色配置。
@immutable
class TeakSliderColors {
  const TeakSliderColors({
    required this.foregroundColor,
    required this.disabledForegroundColor,
    required this.backgroundColor,
    required this.disabledBackgroundColor,
    required this.thumbColor,
    required this.disabledThumbColor,
    required this.keyPointColor,
    required this.keyPointForegroundColor,
  });

  final Color foregroundColor;
  final Color disabledForegroundColor;
  final Color backgroundColor;
  final Color disabledBackgroundColor;
  final Color thumbColor;
  final Color disabledThumbColor;
  final Color keyPointColor;
  final Color keyPointForegroundColor;

  Color foregroundColorFor(bool enabled) =>
      enabled ? foregroundColor : disabledForegroundColor;
  Color backgroundColorFor(bool enabled) =>
      enabled ? backgroundColor : disabledBackgroundColor;
  Color thumbColorFor(bool enabled) =>
      enabled ? thumbColor : disabledThumbColor;
}

/// 滑块默认值（HyperOS 4 口径）。
class TeakSliderDefaults {
  TeakSliderDefaults._();

  /// 水平滑块高度（即轨道胶囊的直径）。
  static const double minHeight = 28;

  /// thumb 在按下 / 拖拽 / 悬停时的放大系数。
  static const double thumbScaleActive = 1.127;

  /// thumb 实际半径相对轨道半径的比例。
  static const double thumbRadiusRatio = 0.72;

  /// 拖拽时的轨道压暗 alpha。
  static const double dragOverlayAlpha = 0.044;

  /// 把值域关键点换算为归一化轨道分数（越界夹到 [0, 1]）。
  ///
  /// [keyPoints] 为空时返回空列表，即不绘制任何关键点。
  static List<double> keyPointFractions({
    required List<double>? keyPoints,
    required double min,
    required double max,
  }) {
    if (keyPoints == null || keyPoints.isEmpty) return const [];
    final span = max - min;
    return [
      for (final point in keyPoints)
        ((point - min) / span).clamp(0.0, 1.0).toDouble(),
    ];
  }

  static TeakSliderColors sliderColors(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final colors = tokens.colors;
    // 轨道用前景墨色的低透明度打底，深浅色分别取不同浓淡。
    return TeakSliderColors(
      foregroundColor: colors.primary,
      disabledForegroundColor: colors.primary.withValues(alpha: 0.35),
      backgroundColor: colors.onSurface
          .withValues(alpha: tokens.isDark ? 0.15 : 0.06),
      disabledBackgroundColor: colors.onSurface
          .withValues(alpha: tokens.isDark ? 0.08 : 0.03),
      thumbColor: colors.onPrimary,
      disabledThumbColor: colors.onPrimary.withValues(alpha: 0.6),
      keyPointColor: colors.onSurfaceVariant.withValues(alpha: 0.35),
      keyPointForegroundColor: colors.onPrimary.withValues(alpha: 0.9),
    );
  }
}

/// Teak 风格的水平滑块（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// 28dp 胶囊轨道：前景线用同高描边从起点铺到 thumb（圆头），thumb 圆形
/// 半径取轨道半径 × 0.72；按压 / 悬停 / 拖拽时 thumb 走弹簧放大到 1.127，
/// 拖拽期间轨道压暗 4.4%。[steps] > 0 时只做量化吸附、不绘制步进点；
/// 语义关键点（如默认值 1.0）通过 [keyPoints] 显式传入才画。
class TeakSlider extends StatefulWidget {
  const TeakSlider({
    super.key,
    required this.value,
    required this.onValueChanged,
    this.enabled = true,
    this.min = 0.0,
    this.max = 1.0,
    this.steps = 0,
    this.keyPoints,
    this.onValueChangeFinished,
    this.height = TeakSliderDefaults.minHeight,
    this.colors,
  })  : assert(steps >= 0, 'steps should be >= 0'),
        assert(min < max, 'min should be less than max');

  final double value;
  final ValueChanged<double>? onValueChanged;
  final bool enabled;
  final double min;
  final double max;
  final int steps;

  /// 语义关键点（值域坐标，例如默认值 1.0）。
  ///
  /// 仅作视觉锚点绘制；[steps] 只负责拖拽量化，不再把每个步进点画成圆点
  ///（高密度步进时点径会超过间距而连成一串）。
  final List<double>? keyPoints;
  final VoidCallback? onValueChangeFinished;
  final double height;
  final TeakSliderColors? colors;

  @override
  State<TeakSlider> createState() => _TeakSliderState();
}

class _TeakSliderState extends State<TeakSlider>
    with TickerProviderStateMixin {
  late final AnimationController _animatedValue;
  late final AnimationController _thumbScale;
  late final AnimationController _dragOverlay;

  // 合并三个控制器的重绘监听，只建一次；否则 build() 每帧（拖拽中父级会每帧
  // 重建本组件）都 new 一个 Listenable.merge，导致监听反复订阅/退订。
  late final Listenable _repaint;

  bool _isDragging = false;
  bool _isHoveringThumb = false;
  bool _isPressed = false;

  double _layoutWidth = 0;
  double _layoutHeight = 0;

  @override
  void initState() {
    super.initState();
    _animatedValue = AnimationController.unbounded(
      vsync: this,
      value: _coercedValue,
    );
    _thumbScale = AnimationController.unbounded(vsync: this, value: 1.0);
    _dragOverlay = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      value: 0.0,
    );
    _repaint = Listenable.merge([_animatedValue, _thumbScale, _dragOverlay]);
  }

  double get _coercedValue => widget.value.clamp(widget.min, widget.max);
  bool get _effectiveEnabled => widget.enabled && widget.onValueChanged != null;

  @override
  void didUpdateWidget(TeakSlider oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 拖拽中不响应外部 value 回灌——拖拽路径已直接驱动 _animatedValue。
    // 否则父级每帧 setState 会在这里再触发一次 spring，造成双重动画 + 掉帧。
    if (_isDragging) return;
    if (oldWidget.value != widget.value ||
        oldWidget.min != widget.min ||
        oldWidget.max != widget.max) {
      _animateValueTo(_coercedValue);
    }
  }

  @override
  void dispose() {
    _animatedValue.dispose();
    _thumbScale.dispose();
    _dragOverlay.dispose();
    super.dispose();
  }

  void _animateValueTo(double target) {
    final spring =
        _isDragging ? _progressSpringDragging : _progressSpringSettle;
    _animatedValue.animateWith(
      SpringSimulation(spring, _animatedValue.value, target, 0),
    );
  }

  void _updateThumbScale() {
    final active = _isPressed || _isDragging || _isHoveringThumb;
    final target = active ? TeakSliderDefaults.thumbScaleActive : 1.0;
    _thumbScale.animateWith(
      SpringSimulation(_thumbScaleSpring, _thumbScale.value, target, 0),
    );
  }

  List<double> get _keyPointFractions => TeakSliderDefaults.keyPointFractions(
        keyPoints: widget.keyPoints,
        min: widget.min,
        max: widget.max,
      );

  double _fractionToValue(double fraction) {
    final f = fraction.clamp(0.0, 1.0);
    if (widget.steps > 0) {
      final stepCount = widget.steps + 1;
      final stepIndex = (f * stepCount).round().clamp(0, stepCount);
      return widget.min + (widget.max - widget.min) * stepIndex / stepCount;
    }
    return widget.min + (widget.max - widget.min) * f;
  }

  double _visualFraction(double offsetX) {
    final thumbRadius = _layoutHeight / 2;
    final availableWidth =
        (_layoutWidth - 2 * thumbRadius).clamp(0.0, double.infinity);
    if (availableWidth == 0) return 0;
    return ((offsetX - thumbRadius) / availableWidth).clamp(0.0, 1.0);
  }

  void _onDragStart(double localX) {
    if (!_effectiveEnabled) return;
    // 直接改字段而非 setState：build() 不读 _isDragging，视觉全靠
    // _thumbScale/_dragOverlay 控制器经 AnimatedBuilder 驱动。避免起手时
    // 多一次无谓的整树重建 + relayout（掉帧主因）。
    _isDragging = true;
    _dragOverlay.animateTo(TeakSliderDefaults.dragOverlayAlpha);
    _updateThumbScale();
    _setValueDuringDrag(_fractionToValue(_visualFraction(localX)));
  }

  // 用指针的绝对本地坐标（与 onDragStart/onTapUp 同坐标系），而非累加
  // details.delta 的每帧增量——后者会导致 thumb 几乎不动、拖不跟手。
  void _onDragUpdate(double localX) {
    if (!_effectiveEnabled) return;
    _setValueDuringDrag(_fractionToValue(_visualFraction(localX)));
  }

  /// 拖拽中：thumb 直接跟指针（直接赋值，不每帧分配 SpringSimulation），
  /// 再通知父级。thumb 已 1:1 跟手，spring 只留给点击 / 外部值变更。
  void _setValueDuringDrag(double newValue) {
    _animatedValue.value = newValue.clamp(widget.min, widget.max);
    widget.onValueChanged?.call(newValue);
  }

  void _onDragEnd() {
    if (!_effectiveEnabled) return;
    _isDragging = false;
    _dragOverlay.animateTo(0);
    _updateThumbScale();
    widget.onValueChangeFinished?.call();
  }

  /// 单击直接跳转到点击位置（不进入拖拽态）。
  void _jumpTo(double localX) {
    if (!_effectiveEnabled) return;
    final newValue = _fractionToValue(_visualFraction(localX));
    widget.onValueChanged?.call(newValue);
    _animateValueTo(newValue);
  }

  void _onHover(double localX) {
    if (!_effectiveEnabled || _layoutWidth == 0) return;
    final thumbRadius = _layoutHeight / 2;
    final availableWidth =
        (_layoutWidth - 2 * thumbRadius).clamp(0.0, double.infinity);
    final knobRadius = thumbRadius * TeakSliderDefaults.thumbRadiusRatio;
    final hitRadius = knobRadius + thumbRadius * 0.5;

    final fraction =
        (_animatedValue.value - widget.min) / (widget.max - widget.min);
    final thumbX = thumbRadius + fraction * availableWidth;
    final isOver = (localX - thumbX).abs() <= hitRadius;
    if (_isHoveringThumb != isOver) {
      _isHoveringThumb = isOver;
      _updateThumbScale();
    }
  }

  @override
  Widget build(BuildContext context) {
    final colors = widget.colors ?? TeakSliderDefaults.sliderColors(context);
    final enabled = _effectiveEnabled;

    return LayoutBuilder(
      builder: (context, constraints) {
        _layoutWidth = constraints.maxWidth;
        _layoutHeight = widget.height;
        return MouseRegion(
          onHover: enabled ? (e) => _onHover(e.localPosition.dx) : null,
          onExit: enabled
              ? (_) {
                  if (_isHoveringThumb) {
                    _isHoveringThumb = false;
                    _updateThumbScale();
                  }
                }
              : null,
          child: GestureDetector(
            behavior: HitTestBehavior.opaque,
            onTapDown: enabled
                ? (_) {
                    _isPressed = true;
                    _updateThumbScale();
                  }
                : null,
            onTapUp: enabled
                ? (d) {
                    _isPressed = false;
                    _updateThumbScale();
                    _jumpTo(d.localPosition.dx);
                  }
                : null,
            onTapCancel: enabled
                ? () {
                    _isPressed = false;
                    _updateThumbScale();
                  }
                : null,
            onHorizontalDragStart:
                enabled ? (d) => _onDragStart(d.localPosition.dx) : null,
            onHorizontalDragUpdate:
                enabled ? (d) => _onDragUpdate(d.localPosition.dx) : null,
            onHorizontalDragEnd: enabled ? (_) => _onDragEnd() : null,
            child: SizedBox(
              height: widget.height,
              child: AnimatedBuilder(
                animation: _repaint,
                builder: (context, _) => CustomPaint(
                  // 有界宽度下显式撑满，避免宽松语境（Column 默认对齐）里
                  // CustomPaint 坍缩为 0 宽而"看不到滑块"。
                  size: constraints.hasBoundedWidth
                      ? Size(constraints.maxWidth, widget.height)
                      : Size.zero,
                  painter: _TeakSliderTrackPainter(
                    backgroundColor: colors.backgroundColorFor(enabled),
                    foregroundColor: colors.foregroundColorFor(enabled),
                    thumbColor: colors.thumbColorFor(enabled),
                    keyPointColor: colors.keyPointColor,
                    keyPointForegroundColor: colors.keyPointForegroundColor,
                    value: _animatedValue.value,
                    min: widget.min,
                    max: widget.max,
                    keyPointFractions: _keyPointFractions,
                    thumbScale: _thumbScale.value,
                    dragOverlayAlpha: _dragOverlay.value,
                  ),
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

class _TeakSliderTrackPainter extends CustomPainter {
  _TeakSliderTrackPainter({
    required this.backgroundColor,
    required this.foregroundColor,
    required this.thumbColor,
    required this.keyPointColor,
    required this.keyPointForegroundColor,
    required this.value,
    required this.min,
    required this.max,
    required this.keyPointFractions,
    required this.thumbScale,
    required this.dragOverlayAlpha,
  });

  final Color backgroundColor;
  final Color foregroundColor;
  final Color thumbColor;
  final Color keyPointColor;
  final Color keyPointForegroundColor;
  final double value;
  final double min;
  final double max;
  final List<double> keyPointFractions;
  final double thumbScale;
  final double dragOverlayAlpha;

  @override
  void paint(Canvas canvas, Size size) {
    final fraction = ((value - min) / (max - min)).clamp(0.0, 1.0);

    // 背景轨道（全高胶囊填充）。
    final bgPaint = Paint()..color = backgroundColor;
    final bgRect = RRect.fromRectAndRadius(
      Offset.zero & size,
      Radius.circular(size.height / 2),
    );
    // 把绘制裁进胶囊轨道内：前景线用 StrokeCap.round，在 0%/100% 端点圆头
    // 半径为 height/2，不裁剪会溢出轨道左/右边界。
    canvas.clipRRect(bgRect);
    canvas.drawRRect(bgRect, bgPaint);

    // 拖拽时的压暗叠层。
    if (dragOverlayAlpha > 0) {
      canvas.drawRRect(
        bgRect,
        Paint()..color = const Color(0xFF000000).withValues(
            alpha: dragOverlayAlpha),
      );
    }

    final thumbRadius = size.height / 2;
    final availableWidth =
        (size.width - 2 * thumbRadius).clamp(0.0, double.infinity);
    final centerX = thumbRadius + fraction * availableWidth;
    final centerY = size.height / 2;

    // 前景线（起点 → thumb）。
    final fgPaint = Paint()
      ..color = foregroundColor
      ..strokeWidth = size.height
      ..strokeCap = StrokeCap.round;
    canvas.drawLine(Offset(0, centerY), Offset(centerX, centerY), fgPaint);

    // 语义关键点（显式传入才绘制；steps 本身不再生成刻度点）。
    if (keyPointFractions.isNotEmpty) {
      final kpRadius = size.height / 7.5;
      for (final fraction in keyPointFractions) {
        final x = thumbRadius + fraction * availableWidth;
        final kpColor =
            x <= centerX ? keyPointForegroundColor : keyPointColor;
        canvas.drawCircle(
          Offset(x, centerY),
          kpRadius,
          Paint()..color = kpColor,
        );
      }
    }

    // Thumb。
    canvas.drawCircle(
      Offset(centerX, centerY),
      thumbRadius * TeakSliderDefaults.thumbRadiusRatio * thumbScale,
      Paint()..color = thumbColor,
    );
  }

  @override
  bool shouldRepaint(_TeakSliderTrackPainter oldDelegate) =>
      backgroundColor != oldDelegate.backgroundColor ||
      foregroundColor != oldDelegate.foregroundColor ||
      thumbColor != oldDelegate.thumbColor ||
      keyPointColor != oldDelegate.keyPointColor ||
      keyPointForegroundColor != oldDelegate.keyPointForegroundColor ||
      value != oldDelegate.value ||
      min != oldDelegate.min ||
      max != oldDelegate.max ||
      thumbScale != oldDelegate.thumbScale ||
      dragOverlayAlpha != oldDelegate.dragOverlayAlpha ||
      !identical(keyPointFractions, oldDelegate.keyPointFractions);
}
