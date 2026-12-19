import 'dart:ui' show ImageFilter;

import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart' show TeakTheme, MiuixMotion;
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_motion.dart';

import 'app_transition.dart';
import 'app_transparent_host.dart';

/// 弹窗转场缩放层 Key（供无头测试读取实际缩放矩阵）。
const Key kAppDialogTransitionScaleKey =
    ValueKey<String>('app-dialog-transition-scale');

/// 弹窗转场运动模糊层 Key（退场中段存在，静止/进场不存在）。
const Key kAppDialogTransitionBlurKey =
    ValueKey<String>('app-dialog-transition-blur');

/// 对话框路由替身（取代 Material `showDialog` / `DialogRoute`）。
///
/// 关键契约（与 Material 版一致，保证切换后行为不变）：
/// - 仍是 **`PopupRoute` 子类型** → `AppEscapeScope` 的"栈顶是否弹层"判定
///   （`observer.hasPopupOnTop`，Esc 第一层）自动继续生效，无需改动；
/// - `barrierDismissible` / `barrierColor`（默认 42% 黑）/ `barrierLabel` 语义一致；
/// - 返回 `Future<T?>`，`await` 结果与 `showDialog` 相同。
///
/// 转场（2026-12-19 全局升级为 HyperOS 4 弹窗动效，2026-12-19 修订幅度）：
/// - 进场：弹簧缩放 **0.80 → 1**（对齐 Miuix 玻璃弹窗 `largeScreen` 的
///   0.8 + 0.2p 口径），透明度与缩放同进度（弹簧采样）；
/// - 退场：反向缩放 **1 → 0.82** + 淡出 + 运动模糊（**中段峰值 24dp**，
///   0 → 24 → 0 的钟形曲线，保证模糊出现在弹窗仍可见时）；
/// - 遮罩由 `PopupRoute` 跟随 animation 同步淡入淡出。
class AppDialogRoute<T> extends PopupRoute<T> {
  AppDialogRoute({
    required this.builder,
    this.barrierDismissible = true,
    this.barrierColor = AppColors.black54,
    this.barrierLabel = '关闭',
    this.enableScale = true,
    super.settings,
  });

  final WidgetBuilder builder;

  /// 是否使用路由级「全屏中心缩放」。锚定浮层（如投币浮层）需要以浮层自身
  /// 底边中心为缩放原点时置 false，由内容侧自行驱动 `ScaleTransition`。
  final bool enableScale;

  @override
  final bool barrierDismissible;

  @override
  final Color? barrierColor;

  @override
  final String barrierLabel;

  @override
  Duration get transitionDuration => kMiuixTransitionDuration;

  @override
  Duration get reverseTransitionDuration => AppMotionTokens.dialogFade;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // 2026-10-09 收口-3：对话框内容统一包一层透明祖先（对齐 AppSheetRoute 做法与
    // Material 原版 DialogRoute 契约）。此前无此祖先时，对话框内的 Material 控件
    // （TextButton/TextField 等，约 40 个 showAppDialog 调用点）在 debug 下红屏、
    // release 下 hover 空崩（当日崩溃日志实锤，含 2 起 _TextFieldState.build）。
    // B7-c7 第二批：material_ui 的透明 Material 层退役，替换为 [AppTransparentHost]
    // （等价"Material 祖先 + 默认文本样式"，见该文件复刻依据）；视觉零变化。
    return AppTransparentHost(child: builder(context));
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    // 锚定浮层（enableScale=false）只需淡入淡出，内容侧自行驱动缩放。
    if (!enableScale) {
      final curved = CurvedAnimation(
        parent: animation,
        curve: MiuixMotion.standardDecelerate,
        reverseCurve: MiuixMotion.standardAccelerate,
      );
      return FadeTransition(opacity: curved, child: child);
    }
    return _HyperOsDialogTransition(animation: animation, child: child);
  }
}

/// HyperOS 4 弹窗转场核（全局 `showAppDialog` 共用）。
///
/// 参数取自 Miuix 玻璃弹窗（`MiuixGlassDialog`）：
/// - 进场缩放 **0.80 → 1**（大屏口径 `0.8 + 0.2p`），透明度与缩放共用弹簧
///   进度；无模糊（避免打开瞬间糊一下）；
/// - 退场用 framework 反向进度（1 → 0）驱动缩放 **1 → 0.82**、淡出与
///   **运动模糊钟形曲线 0 → 24 → 0dp**：模糊峰值落在退场中段（弹窗仍有
///   约 50% 不透明度），不会像「尾段才增强」那样看不见；
/// - 模糊 > 0.5dp 才挂 `ImageFiltered`，开销可控。
class _HyperOsDialogTransition extends StatefulWidget {
  const _HyperOsDialogTransition({
    required this.animation,
    required this.child,
  });

  final Animation<double> animation;
  final Widget child;

  @override
  State<_HyperOsDialogTransition> createState() =>
      _HyperOsDialogTransitionState();
}

class _HyperOsDialogTransitionState extends State<_HyperOsDialogTransition> {
  bool _reversing = false;

  @override
  void initState() {
    super.initState();
    _reversing = widget.animation.status == AnimationStatus.reverse;
    widget.animation.addStatusListener(_onStatus);
  }

  @override
  void didUpdateWidget(_HyperOsDialogTransition oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.animation != widget.animation) {
      oldWidget.animation.removeStatusListener(_onStatus);
      _reversing = widget.animation.status == AnimationStatus.reverse;
      widget.animation.addStatusListener(_onStatus);
    }
  }

  @override
  void dispose() {
    widget.animation.removeStatusListener(_onStatus);
    super.dispose();
  }

  void _onStatus(AnimationStatus status) {
    final reversing = status == AnimationStatus.reverse;
    if (reversing == _reversing || !mounted) return;
    setState(() => _reversing = reversing);
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: widget.animation,
      child: widget.child,
      builder: (context, child) {
        final t = widget.animation.value.clamp(0.0, 1.0);
        double scale;
        double opacity;
        double blur;
        if (_reversing) {
          // 退场：t 1 → 0。
          final out = 1 - t;
          final eased = Curves.easeInCubic.transform(out);
          scale = 1 - 0.18 * eased;
          opacity = 1 - Curves.easeIn.transform(out);
          // 钟形模糊：0 → 峰值 → 0（峰值落在 out=0.5，此时仍有约 50% 不透明度）。
          final bell = 1 - (2 * out - 1).abs();
          blur = 24 * bell;
        } else {
          // 进场：t 0 → 1；缩放 0.80 → 1（Miuix 大弹窗口径），
          // 透明度与缩放共用弹簧进度。
          final spring = MiuixSpringCurve.standard.transform(t);
          scale = 0.80 + 0.20 * spring;
          opacity = spring.clamp(0.0, 1.0);
          blur = 0;
        }

        Widget result = Opacity(
          opacity: opacity.clamp(0.0, 1.0),
          child: Transform.scale(
            key: kAppDialogTransitionScaleKey,
            scale: scale,
            child: child,
          ),
        );
        if (blur > 0.5) {
          result = ImageFiltered(
            key: kAppDialogTransitionBlurKey,
            imageFilter: ImageFilter.blur(sigmaX: blur, sigmaY: blur),
            child: result,
          );
        }
        return result;
      },
    );
  }
}

/// 底部面板路由替身（取代 Material `showModalBottomSheet`）。
class AppSheetRoute<T> extends PopupRoute<T> {
  AppSheetRoute({
    required this.builder,
    this.barrierDismissible = true,
    this.barrierColor = AppColors.black54,
    this.barrierLabel = '关闭',
    this.isScrollControlled = false,
    this.backgroundColor,
    super.settings,
  });

  final WidgetBuilder builder;

  /// 面板底色（对齐 Material 同名参数；null = 由内容自绘底色）。
  final Color? backgroundColor;

  @override
  final bool barrierDismissible;

  @override
  final Color? barrierColor;

  @override
  final String barrierLabel;

  /// true 时内容可超过默认 90% 窗高上限（对齐 Material 同名参数语义）。
  final bool isScrollControlled;

  @override
  Duration get transitionDuration => kMiuixTransitionDuration;

  @override
  Duration get reverseTransitionDuration => AppMotionTokens.dialogFade;

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    // 高度上限对齐 Material：
    // - isScrollControlled=false → 9/16 屏高（_ModalBottomSheetLayout 默认比例）；
    // - isScrollControlled=true  → 整屏高度（**有界**，不是无限——否则内容里的
    //   Column + Expanded 会因无界高度塌陷，见 2026-10-08 收藏面板回归）。
    final screenHeight = MediaQuery.sizeOf(context).height;
    final maxHeight = isScrollControlled ? screenHeight : screenHeight * 9 / 16;
    // 宽度上限对齐 M3 默认（BottomSheetThemeData.constraints = maxWidth 640）：
    // 宽窗口下面板居中且不占满整屏。
    return Align(
      alignment: Alignment.bottomCenter,
      child: ConstrainedBox(
        constraints: BoxConstraints(maxHeight: maxHeight, maxWidth: 640),
        // Material 的面板会给内容套一层表面（底色 + 裁剪 + **Material 祖先**）；
        // 缺这层祖先时，面板内的 Material 控件（如 CheckboxListTile）会构建失败，
        // release 下渲染为大灰块（见 2026-10-08 收藏面板回归）。
        // B7-c7 第二批：material_ui 的 Material 表面退役 → `ClipRRect`（圆角 28 +
        // antiAlias 裁剪，逐项对齐 M3 BottomSheet 口径）+ `ColoredBox`（面板底色）
        // + [AppTransparentHost]（补"祖先 + 默认文本样式"），视觉零变化。
        child: ClipRRect(
          borderRadius: const BorderRadius.vertical(top: Radius.circular(28)),
          child: ColoredBox(
            color: backgroundColor ??
                TeakTheme.of(context).colors.surfaceContainerLow,
            child: AppTransparentHost(child: builder(context)),
          ),
        ),
      ),
    );
  }

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    final curved = CurvedAnimation(
      parent: animation,
      curve: MiuixMotion.standardDecelerate,
      reverseCurve: MiuixMotion.standardAccelerate,
    );
    return SlideTransition(
      position: Tween<Offset>(
        begin: const Offset(0, 1),
        end: Offset.zero,
      ).animate(curved),
      child: child,
    );
  }
}

/// 弹出对话框（替身：`showDialog`）。默认挂到根 Navigator，与 Material 版一致。
///
/// 签名与 Material 版对齐：`context` 为**具名必填**参数。
Future<T?> showAppDialog<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool enableScale = true,
  bool useRootNavigator = true,
}) {
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    AppDialogRoute<T>(
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor ?? AppColors.black54,
      barrierLabel: barrierLabel ?? '关闭',
      enableScale: enableScale,
    ),
  );
}

/// 弹出底部面板（替身：`showModalBottomSheet`）。
///
/// 签名与 Material 版对齐：`context` 为**具名必填**参数。
Future<T?> showAppSheet<T>({
  required BuildContext context,
  required WidgetBuilder builder,
  bool barrierDismissible = true,
  Color? barrierColor,
  String? barrierLabel,
  bool isScrollControlled = false,
  Color? backgroundColor,
  bool useRootNavigator = true,
}) {
  return Navigator.of(context, rootNavigator: useRootNavigator).push<T>(
    AppSheetRoute<T>(
      builder: builder,
      barrierDismissible: barrierDismissible,
      barrierColor: barrierColor ?? AppColors.black54,
      barrierLabel: barrierLabel ?? '关闭',
      isScrollControlled: isScrollControlled,
      backgroundColor: backgroundColor,
    ),
  );
}
