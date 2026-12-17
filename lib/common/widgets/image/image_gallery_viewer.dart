import 'dart:math' as math;

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/gestures.dart'
    show
        kDefaultMouseScrollToScaleFactor,
        PointerDeviceKind,
        PointerScrollEvent,
        PointerSignalEvent;
import 'package:teak_ui/teak_ui.dart' show MiuixBasicComponent, MiuixIconButton;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_transparent_host.dart';
import 'package:winwin/http/init.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/theme/app_typography.dart';

/// 弹出多图画廊全屏浏览弹窗。
///
/// [imageUrls] 为要浏览的图片 URL 列表。
/// [initialIndex] 为初始展示的图片索引（从 0 开始）。
/// 弹出多图画廊全屏浏览弹窗。
///
/// [imageUrls] 为要浏览的图片 URL 列表。
/// [thumbnailUrls] 为对应的缩略图 URL 列表（可选，若提供则在原图未加载完成前以缩略图即时秒显，彻底消除开启动画掉帧与白屏）。
/// [initialIndex] 为初始展示的图片索引（从 0 开始）。
void showImageGallery(
  BuildContext context, {
  required List<String> imageUrls,
  List<String>? thumbnailUrls,
  int initialIndex = 0,
}) {
  if (imageUrls.isEmpty) return;
  final validIndex = initialIndex.clamp(0, imageUrls.length - 1);
  AppLogger.w(
    'Coverage',
    'gallery opened images=${imageUrls.length} initialIndex=$validIndex',
  );
  Navigator.of(context).push(
    _ImageGalleryRoute(
      builder: (context) => ImageGalleryViewer(
        imageUrls: imageUrls,
        thumbnailUrls: thumbnailUrls,
        initialIndex: validIndex,
      ),
    ),
  );
}

/// 图片画廊专用路由：以 [PopupRoute]（而非 PageRoute）承载。
///
/// 项目的 [RouteObserver] 类型为 `RouteObserver<PageRoute<dynamic>>`，仅当新压栈
/// 路由同为 PageRoute 时才向前一页派发 `didPushNext`。画廊改由 PopupRoute 承载后
/// 不再触发播放页的"离页暂停 / 卸载监听"逻辑，预览图片不会打断视频播放；
/// 关闭画廊时同理不触发 `didPopNext` 的重新加载与弹幕重建。
class _ImageGalleryRoute extends PopupRoute<void> {
  _ImageGalleryRoute({required this.builder});

  final WidgetBuilder builder;

  @override
  Duration get transitionDuration => const Duration(milliseconds: 280);

  @override
  Duration get reverseTransitionDuration => const Duration(milliseconds: 240);

  @override
  Color? get barrierColor => AppColors.transparent;

  @override
  bool get barrierDismissible => true;

  @override
  String get barrierLabel => '关闭图片预览';

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) =>
      builder(context);

  @override
  Widget buildTransitions(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
    Widget child,
  ) {
    return FadeTransition(
      opacity: animation.drive(CurveTween(curve: Curves.easeOutCubic)),
      child: child,
    );
  }
}

/// 多图画廊全屏查看组件（全面对标 PiliPlus GalleryViewer 手势体验）。
///
/// 特性：
/// - **点击图片边界外关闭**：精准计算图片实际渲染尺寸，点击黑边空白区域立即关闭画廊；
/// - **触摸滑动关闭（Swipe to Dismiss）**：在未放大状态下单指上下拖拽，背景透明度平滑衰减、图片等比缩小并跟随手指，松手超阈值自动关闭，否则弹性复原；
/// - **双击放大/复原**：双击图片任意位置平滑缩放到 2.5x 并居中该坐标，再次双击还原；
/// - **双指缩放与自由平移**：支持 1.0x ~ 6.0x 自由缩放，放大后拖拽限制在图片边缘内；
/// - **长按菜单**：长按触发震动反馈，呼出保存图片到本地、复制图片直链等操作菜单；
/// - **桌面端全能快捷控制**：支持鼠标滚轮缩放、左右方向键翻页、Esc 键退出及左右悬浮箭头。
class ImageGalleryViewer extends StatefulWidget {
  const ImageGalleryViewer({
    super.key,
    required this.imageUrls,
    this.thumbnailUrls,
    this.initialIndex = 0,
  });

  final List<String> imageUrls;
  final List<String>? thumbnailUrls;
  final int initialIndex;

  /// 剥除 B站 CDN 缩略图后缀，获取原始高清大图 URL。
  static String getRawUrl(String url) => _ImageGalleryViewerState.getRawUrl(url);

  @override
  State<ImageGalleryViewer> createState() => _ImageGalleryViewerState();
}

class _GalleryDragState {
  final Offset offset;
  final double progress;
  const _GalleryDragState(this.offset, this.progress);
  static const zero = _GalleryDragState(Offset.zero, 0.0);
}

class _ImageGalleryViewerState extends State<ImageGalleryViewer>
    with SingleTickerProviderStateMixin {
  late final PageController _pageController;
  late int _currentIndex;
  final FocusNode _focusNode = FocusNode();

  bool _isZoomed = false;

  // 滑动关闭手势状态（基于 ValueNotifier，拖拽时无需触发 setState 导致整树高频重构）
  final ValueNotifier<_GalleryDragState> _dragNotifier =
      ValueNotifier<_GalleryDragState>(_GalleryDragState.zero);
  bool _isDismissDragging = false;
  late final AnimationController _resetAnimController;
  Animation<Offset>? _offsetResetAnimation;
  Animation<double>? _progressResetAnimation;

  @override
  void initState() {
    super.initState();
    _currentIndex = widget.initialIndex;
    _pageController = PageController(initialPage: widget.initialIndex);
    _resetAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 240),
    )..addListener(() {
        final offset = _offsetResetAnimation?.value ?? Offset.zero;
        final progress = _progressResetAnimation?.value ?? 0.0;
        _dragNotifier.value = _GalleryDragState(offset, progress);
      });

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    AppLogger.w('Coverage', 'gallery closed at index=$_currentIndex');
    _focusNode.dispose();
    _pageController.dispose();
    _dragNotifier.dispose();
    _resetAnimController.dispose();
    super.dispose();
  }

  void _nextPage() {
    if (_currentIndex < widget.imageUrls.length - 1) {
      _pageController.nextPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  void _prevPage() {
    if (_currentIndex > 0) {
      _pageController.previousPage(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeInOut,
      );
    }
  }

  KeyEventResult _handleKeyEvent(FocusNode node, KeyEvent event) {
    if (event is KeyDownEvent) {
      if (event.logicalKey == LogicalKeyboardKey.arrowLeft) {
        _prevPage();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.arrowRight) {
        _nextPage();
        return KeyEventResult.handled;
      }
      if (event.logicalKey == LogicalKeyboardKey.escape) {
        Navigator.of(context).pop();
        return KeyEventResult.handled;
      }
    }
    return KeyEventResult.ignored;
  }

  /// 剥除 B站 CDN 缩略图后缀，获取原始高清大图 URL。
  static String getRawUrl(String url) {
    String cleanUrl = url.replaceFirst('http://', 'https://');
    final atIndex = cleanUrl.indexOf('@');
    if (atIndex != -1) {
      cleanUrl = cleanUrl.substring(0, atIndex);
    }
    return cleanUrl;
  }

  // ── 滑动关闭（Swipe-to-Dismiss）手势处理 ──

  void _onVerticalDragStart(DragStartDetails details) {
    if (_isZoomed) return;
    _resetAnimController.stop();
    _isDismissDragging = true;
  }

  void _onVerticalDragUpdate(DragUpdateDetails details, double screenHeight) {
    if (!_isDismissDragging || _isZoomed) return;
    final currentOffset = _dragNotifier.value.offset + details.delta;
    final progress =
        (currentOffset.dy.abs() / (screenHeight * 0.7)).clamp(0.0, 1.0);
    _dragNotifier.value = _GalleryDragState(currentOffset, progress);
  }

  void _onVerticalDragEnd(DragEndDetails details, double screenHeight) {
    if (!_isDismissDragging || _isZoomed) return;
    _isDismissDragging = false;

    final velocity = details.primaryVelocity ?? 0.0;
    final currentOffset = _dragNotifier.value.offset;
    final currentProgress = _dragNotifier.value.progress;
    final shouldDismiss = currentProgress > 0.18 || velocity.abs() > 500;

    if (shouldDismiss) {
      Navigator.of(context).pop();
    } else {
      // 弹性复原动画
      _offsetResetAnimation = Tween<Offset>(
        begin: currentOffset,
        end: Offset.zero,
      ).animate(CurvedAnimation(
        parent: _resetAnimController,
        curve: Curves.easeOutCubic,
      ));
      _progressResetAnimation = Tween<double>(
        begin: currentProgress,
        end: 0.0,
      ).animate(CurvedAnimation(
        parent: _resetAnimController,
        curve: Curves.easeOutCubic,
      ));
      _resetAnimController.forward(from: 0.0);
    }
  }

  Future<void> _saveImage(BuildContext context, String rawUrl) async {
    try {
      final res = await Request().get<List<int>>(
        rawUrl,
        options: Options(responseType: ResponseType.bytes),
      );
      final bytes = res.data;
      if (bytes == null || bytes.isEmpty) {
        throw Exception('下载图片数据为空');
      }

      final fileName = 'bilibili_img_${DateTime.now().millisecondsSinceEpoch}.jpg';
      final fileUri = await FilePicker.saveFile(
        dialogTitle: '保存图片到本地',
        fileName: fileName,
        bytes: Uint8List.fromList(bytes),
        type: FileType.image,
        allowedExtensions: ['jpg', 'jpeg', 'png', 'webp'],
      );
      if (fileUri == null) return;

      final savedPath = fileUri.isScheme('file')
          ? fileUri.toFilePath()
          : fileUri.toString();

      if (context.mounted) {
        showToast(
          context,
          '图片已成功保存至 $savedPath',
          duration: const Duration(seconds: 2),
        );
      }
    } catch (e) {
      if (context.mounted) {
        showToast(
          context,
          '保存图片失败：$e',
          duration: const Duration(seconds: 2),
        );
      }
    }
  }

  void _showActionMenu(BuildContext context, String rawUrl) {
    HapticFeedback.mediumImpact();
    showAppSheet<void>(
      context: context,
      backgroundColor: AppColors.transparent,
      builder: (ctx) {
        final cs = AppThemeHost.of(ctx).colors;
        return Container(
          decoration: BoxDecoration(
            color: cs.background,
            borderRadius: const BorderRadius.vertical(top: Radius.circular(16)),
          ),
          child: SafeArea(
            // ListTile 的背景与水波绘制在最近的 Material 祖先上；外层
            // AppSheetRoute 的表面会被中间 Container(DecoratedBox 底色) 遮挡
            //（见 session_list_section.dart 同类注释），在此补一层视口内透明宿主
            // 并硬裁剪，保证操作行样式正常显示。
            // B7-c7 第二批：material_ui 透明 Material → [AppTransparentHost]
            //（水波随 ListTile→MiuixBasicComponent 退役；硬裁剪保留以维持零视觉变化）。
            child: AppTransparentHost(
              hardClip: true,
              child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.symmetric(vertical: 10),
                  decoration: BoxDecoration(
                    color: cs.outlineVariant,
                    borderRadius: BorderRadius.circular(2),
                  ),
                ),
                MiuixBasicComponent(
                  // 图标对齐行标题字号（MiuixBasicComponent 标题取 headline1），
                  // 经 TextScaler 换算，与标题实际渲染高度一致。
                  startAction: AppIcon(
                    AppIcons.download(),
                    size: appRowIconSize(ctx),
                  ),
                  title: '保存图片到本地',
                  onClick: () {
                    Navigator.of(ctx).pop();
                    _saveImage(context, rawUrl);
                  },
                ),
                MiuixBasicComponent(
                  startAction: AppIcon(
                    AppIcons.copy(),
                    size: appRowIconSize(ctx),
                  ),
                  title: '复制图片直链',
                  onClick: () {
                    Navigator.of(ctx).pop();
                    Clipboard.setData(ClipboardData(text: rawUrl));
                    showToast(
                      context,
                      '已复制图片直链到剪贴板',
                      duration: const Duration(seconds: 1),
                    );
                  },
                ),
                MiuixBasicComponent(
                  startAction: AppIcon(
                    AppIcons.clear(),
                    size: appRowIconSize(ctx),
                  ),
                  title: '关闭预览',
                  onClick: () {
                    Navigator.of(ctx).pop();
                    Navigator.of(context).pop();
                  },
                ),
                const SizedBox(height: 8),
              ],
            ),
            ),
          ),
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final total = widget.imageUrls.length;
    final screenSize = MediaQuery.sizeOf(context);

    // 核心 PageView 画廊组件，作为 child 透传给 ValueListenableBuilder，手势拖拽时不发生任何重建
    final galleryPageView = PageView.builder(
      controller: _pageController,
      itemCount: total,
      physics: _isZoomed
          ? const NeverScrollableScrollPhysics()
          : const BouncingScrollPhysics(),
      onPageChanged: (index) {
        setState(() {
          _currentIndex = index;
          _isZoomed = false;
        });
      },
      itemBuilder: (context, index) {
        final rawUrl = getRawUrl(widget.imageUrls[index]);
        final thumbUrl = widget.thumbnailUrls != null &&
                index < widget.thumbnailUrls!.length
            ? widget.thumbnailUrls![index]
            : widget.imageUrls[index];

        return _GalleryItemView(
          key: ValueKey(rawUrl),
          rawUrl: rawUrl,
          thumbnailUrl: thumbUrl,
          onZoomChanged: (zoomed) {
            if (_isZoomed != zoomed) {
              setState(() => _isZoomed = zoomed);
            }
          },
          onTapOutside: () => Navigator.of(context).pop(),
          onLongPress: () => _showActionMenu(context, rawUrl),
        );
      },
    );

    return Focus(
      focusNode: _focusNode,
      autofocus: true,
      onKeyEvent: _handleKeyEvent,
      child: AppScaffold(
        reserveTopStrip: false,
        backgroundColor: AppColors.transparent,
        body: ValueListenableBuilder<_GalleryDragState>(
          valueListenable: _dragNotifier,
          child: galleryPageView,
          builder: (context, dragState, child) {
            final bgAlpha =
                (0.92 * (1.0 - dragState.progress)).clamp(0.0, 0.92);
            final dismissScale =
                (1.0 - dragState.progress * 0.35).clamp(0.5, 1.0);

            return Container(
              color: AppColors.black.withValues(alpha: bgAlpha),
              child: Stack(
                fit: StackFit.expand,
                children: [
                  // 核心手势与图片画廊
                  GestureDetector(
                    behavior: HitTestBehavior.translucent,
                    onVerticalDragStart: _onVerticalDragStart,
                    onVerticalDragUpdate: (d) =>
                        _onVerticalDragUpdate(d, screenSize.height),
                    onVerticalDragEnd: (d) =>
                        _onVerticalDragEnd(d, screenSize.height),
                    child: Transform.translate(
                      offset: dragState.offset,
                      child: Transform.scale(
                        scale: dismissScale,
                        child: child,
                      ),
                    ),
                  ),

              // 桌面端左翻页箭头
              if (total > 1 && _currentIndex > 0)
                Positioned(
                  left: 24,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: MiuixIconButton(
                      minWidth: 52,
                      minHeight: 52,
                      onPressed: _prevPage,
                      backgroundColor: AppColors.black.withValues(alpha: 0.5),
                      child: AppTooltip(
                        message: '上一张 (←)',
                        child: AppIcon(
                          AppIcons.galleryPrev(),
                          size: 28,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
                ),

              // 桌面端右翻页箭头
              if (total > 1 && _currentIndex < total - 1)
                Positioned(
                  right: 24,
                  top: 0,
                  bottom: 0,
                  child: Center(
                    child: MiuixIconButton(
                      minWidth: 52,
                      minHeight: 52,
                      onPressed: _nextPage,
                      backgroundColor: AppColors.black.withValues(alpha: 0.5),
                      child: AppTooltip(
                        message: '下一张 (→)',
                        child: AppIcon(
                          AppIcons.chevronForward(),
                          size: 28,
                          color: AppColors.white,
                        ),
                      ),
                    ),
                  ),
                ),

              // 顶部导航栏（图片序号指示器、保存、复制、关闭）
              Positioned(
                top: 0,
                left: 0,
                right: 0,
                child: Container(
                  padding: const EdgeInsets.fromLTRB(20, 16, 20, 16),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topCenter,
                      end: Alignment.bottomCenter,
                      colors: [
                        AppColors.black.withValues(alpha: 0.7),
                        AppColors.transparent,
                      ],
                    ),
                  ),
                  child: SafeArea(
                    child: Row(
                      children: [
                        // 序号指示器（顶部居中）
                        Expanded(
                          child: Center(
                            child: Container(
                              padding: const EdgeInsets.symmetric(
                                horizontal: 10,
                                vertical: 4,
                              ),
                              decoration: BoxDecoration(
                                color: AppColors.black.withValues(alpha: 0.5),
                                borderRadius: BorderRadius.circular(16),
                                border: Border.all(
                                  color: AppColors.white.withValues(alpha: 0.2),
                                  width: 0.5,
                                ),
                              ),
                              child: Text(
                                '${_currentIndex + 1} / $total',
                                style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: AppFontSizes.bodyMedium,
                                  fontWeight: FontWeight.w600,
                                  letterSpacing: 1,
                                ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              // 底部操作栏（下载/复制/关闭：水平居中、底部稍偏上；42 尺寸对齐全局返回按钮）
              Positioned(
                left: 0,
                right: 0,
                bottom: 0,
                child: SafeArea(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: 28),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        MiuixIconButton(
                          minWidth: 42,
                          minHeight: 42,
                          backgroundColor:
                              AppColors.black.withValues(alpha: 0.4),
                          child: AppTooltip(
                            message: '保存图片',
                            child: AppIcon(
                              AppIcons.download(),
                              size: 20,
                              color: AppColors.white,
                            ),
                          ),
                          onPressed: () {
                            final curUrl =
                                getRawUrl(widget.imageUrls[_currentIndex]);
                            _saveImage(context, curUrl);
                          },
                        ),
                        const SizedBox(width: 16),
                        MiuixIconButton(
                          minWidth: 42,
                          minHeight: 42,
                          backgroundColor:
                              AppColors.black.withValues(alpha: 0.4),
                          child: AppTooltip(
                            message: '复制图片链接',
                            child: AppIcon(
                              AppIcons.copy(),
                              size: 20,
                              color: AppColors.white,
                            ),
                          ),
                          onPressed: () {
                            final curUrl =
                                getRawUrl(widget.imageUrls[_currentIndex]);
                            Clipboard.setData(ClipboardData(text: curUrl));
                            showToast(
                              context,
                              '已复制图片链接到剪贴板',
                              duration: const Duration(seconds: 1),
                            );
                          },
                        ),
                        const SizedBox(width: 16),
                        MiuixIconButton(
                          minWidth: 42,
                          minHeight: 42,
                          backgroundColor:
                              AppColors.black.withValues(alpha: 0.4),
                          child: AppTooltip(
                            message: '关闭 (Esc)',
                            child: AppIcon(
                              AppIcons.clear(),
                              size: 20,
                              color: AppColors.white,
                            ),
                          ),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              ],
            ),
          );
          },
        ),
      ),
    );
  }
}

/// 单张图片的交互展示层。
///
/// 包含图片固有尺寸解析、双击平滑缩放、双指多点触控与边界外点击识别。
class _GalleryItemView extends StatefulWidget {
  const _GalleryItemView({
    super.key,
    required this.rawUrl,
    this.thumbnailUrl,
    required this.onZoomChanged,
    required this.onTapOutside,
    required this.onLongPress,
  });

  final String rawUrl;
  final String? thumbnailUrl;
  final ValueChanged<bool> onZoomChanged;
  final VoidCallback onTapOutside;
  final VoidCallback onLongPress;

  @override
  State<_GalleryItemView> createState() => _GalleryItemViewState();
}

class _GalleryItemViewState extends State<_GalleryItemView>
    with SingleTickerProviderStateMixin {
  late final TransformationController _transformController;
  late final AnimationController _zoomAnimController;
  Animation<Matrix4>? _zoomAnimation;

  Size? _intrinsicImageSize;
  bool _isZoomed = false;
  bool _sizeProbeStarted = false;

  @override
  void initState() {
    super.initState();
    _transformController = TransformationController()
      ..addListener(_onTransformUpdated);

    _zoomAnimController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
    )..addListener(() {
        if (_zoomAnimation != null) {
          _transformController.value = _zoomAnimation!.value;
        }
      });
  }

  /// 尺寸探测（供"点击图片外关闭"的命中判定）。
  ///
  /// 使用与主图**完全同键**的 provider（同 URL、同磁盘缩放参数）：两者共享同一
  /// 个 ImageCache 条目，全程只发生一次下载/解码。旧实现用 256 尺寸独立管线拉取
  /// 同一 URL，探查器与主图并发下载、先后 rename 同一缓存文件——Windows 上目标
  /// 被读句柄占用时改名抛 Access denied，导致首次预览偶发"图片加载失败"。
  void _startSizeProbeIfNeeded(BuildContext context, Size containerSize) {
    if (_sizeProbeStarted) return;
    _sizeProbeStarted = true;
    final provider = CachedNetworkImageProvider(
      widget.rawUrl,
      maxWidth: _diskBoundW(context, containerSize),
      maxHeight: _diskBoundH(context, containerSize),
    );
    final stream = provider.resolve(ImageConfiguration.empty);
    late ImageStreamListener listener;
    listener = ImageStreamListener(
      (info, _) {
        if (mounted) {
          setState(() {
            _intrinsicImageSize = Size(
              info.image.width.toDouble(),
              info.image.height.toDouble(),
            );
          });
        }
        stream.removeListener(listener);
      },
      onError: (_, _) {
        stream.removeListener(listener);
      },
    );
    stream.addListener(listener);
  }

  /// 主图磁盘缓存缩放盒（与主图 CachedNetworkImage 参数保持一致）。
  int _diskBoundW(BuildContext context, Size containerSize) =>
      ImageUtils.decodeClamp(containerSize.width, context, max: 2048);

  int _diskBoundH(BuildContext context, Size containerSize) =>
      ImageUtils.decodeClamp(containerSize.height, context, max: 2048);

  @override
  void dispose() {
    _transformController.removeListener(_onTransformUpdated);
    _transformController.dispose();
    _zoomAnimController.dispose();
    super.dispose();
  }

  void _onTransformUpdated() {
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    final zoomed = currentScale > 1.05;
    if (zoomed != _isZoomed) {
      _isZoomed = zoomed;
      widget.onZoomChanged(zoomed);
      // 重建 IgnorePointer 门控：缩放态放行 InteractiveViewer 手势。
      setState(() {});
    }
  }

  /// 未缩放时接管鼠标滚轮缩放。
  ///
  /// InteractiveViewer 未缩放时被 [IgnorePointer] 门控（为其识别器让出竞技场），
  /// 其滚轮监听随之不可达，故在此复刻其焦点缩放公式；缩放态守卫返回、由 IV
  /// 原生处理。
  void _handlePointerSignal(PointerSignalEvent event) {
    if (_isZoomed || event is! PointerScrollEvent) return;
    if (event.kind == PointerDeviceKind.trackpad) return; // 触控板事件维持原语义
    final dy = event.scrollDelta.dy;
    if (dy == 0) return; // 忽略横向滚轮
    final controller = _transformController;
    final current = controller.value.getMaxScaleOnAxis();
    final target =
        (current * math.exp(-dy / kDefaultMouseScrollToScaleFactor))
            .clamp(1.0, 6.0);
    final applied = target / current;
    if ((applied - 1).abs() < 0.0001) return;
    final local = event.localPosition;
    final sceneBefore = controller.toScene(local);
    controller.value = controller.value.clone()
      ..scaleByDouble(applied, applied, applied, 1);
    final sceneAfter = controller.toScene(local);
    controller.value = controller.value.clone()
      ..translateByDouble(
        sceneAfter.dx - sceneBefore.dx,
        sceneAfter.dy - sceneBefore.dy,
        0,
        1,
      );
  }

  void _handleDoubleTap(TapDownDetails details) {
    final currentScale = _transformController.value.getMaxScaleOnAxis();
    final Matrix4 endMatrix;

    if (currentScale > 1.1) {
      // 当前处于放大状态，双击复原
      endMatrix = Matrix4.identity();
    } else {
      // 双击放大至 2.5 倍，并以双击点击处为中心
      const targetScale = 2.5;
      final tapPos = details.localPosition;
      final x = -tapPos.dx * (targetScale - 1);
      final y = -tapPos.dy * (targetScale - 1);

      // ignore: deprecated_member_use
      endMatrix = Matrix4.identity()
        // ignore: deprecated_member_use
        ..translate(x, y)
        // ignore: deprecated_member_use
        ..scale(targetScale);
    }

    _zoomAnimation = Matrix4Tween(
      begin: _transformController.value,
      end: endMatrix,
    ).animate(CurvedAnimation(
      parent: _zoomAnimController,
      curve: Curves.easeInOutCubic,
    ));

    _zoomAnimController.forward(from: 0.0);
  }

  /// 计算在 BoxFit.contain 下图片在屏幕上的实际绘制 Rect
  Rect _calculateRenderedImageRect(Size containerSize) {
    if (_intrinsicImageSize == null ||
        _intrinsicImageSize!.width <= 0 ||
        _intrinsicImageSize!.height <= 0) {
      return Rect.fromLTWH(0, 0, containerSize.width, containerSize.height);
    }

    final fittedSize = applyBoxFit(
      BoxFit.contain,
      _intrinsicImageSize!,
      containerSize,
    ).destination;

    final left = (containerSize.width - fittedSize.width) / 2;
    final top = (containerSize.height - fittedSize.height) / 2;
    return Rect.fromLTWH(left, top, fittedSize.width, fittedSize.height);
  }

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final containerSize = Size(constraints.maxWidth, constraints.maxHeight);
        _startSizeProbeIfNeeded(context, containerSize);
        final renderedRect = _calculateRenderedImageRect(containerSize);

        return GestureDetector(
          behavior: HitTestBehavior.opaque,
          onDoubleTapDown: _handleDoubleTap,
          onDoubleTap: () {}, // 占位激活 onDoubleTapDown
          onLongPress: widget.onLongPress,
          onSecondaryTapUp: (_) => widget.onLongPress(),
          onTapUp: (details) {
            // 精确判断是否点击在图片实际显示区域以外（仅图片外黑边点击关闭）
            if (!_isZoomed && !renderedRect.contains(details.localPosition)) {
              widget.onTapOutside();
            }
          },
          child: Center(
            child: Listener(
              behavior: HitTestBehavior.opaque,
              onPointerSignal: _handlePointerSignal,
              child: IgnorePointer(
                // 未缩放时屏蔽 InteractiveViewer 的识别器参与手势竞技场：
                // 其 Scale 识别器层级最深、逐事件最先裁决，鼠标快拖时会把
                // PageView 水平翻页与外层垂直关闭的手势捷足抢走（实测 3px
                // 步长即被截获且无任何响应）；缩放态放行（平移/双指缩放）。
                // IgnorePointer 仅影响命中测试，渲染不受影响。
                ignoring: !_isZoomed,
                child: InteractiveViewer(
                  transformationController: _transformController,
                  minScale: 1.0,
                  maxScale: 6.0,
                  panEnabled: _isZoomed,
                  scaleEnabled: true,
                  clipBehavior: Clip.none,
                  child: CachedNetworkImage(
                    imageUrl: widget.rawUrl,
                    fit: BoxFit.contain,
                    // 全屏大图走磁盘级等比缩放盒（fit within，而非引擎双维 exact）：
                    // memCacheWidth+memCacheHeight 双非空会命中 ResizeImagePolicy.exact，
                    // 引擎按 min(w,原宽)×min(h,原高) 强制解码——源图仅超单边时即被
                    // 拉伸变形（等价 BoxFit.fill，竖图被压扁）；磁盘级缩放按等比缩放
                    // 因子收进 ≤2048 盒内，比例真实且解码内存有界。
                    maxWidthDiskCache: _diskBoundW(context, containerSize),
                    maxHeightDiskCache: _diskBoundH(context, containerSize),
                    fadeInDuration: const Duration(milliseconds: 180),
                    fadeOutDuration: Duration.zero,
                    placeholder: (context, _) {
                      if (widget.thumbnailUrl != null &&
                          widget.thumbnailUrl!.isNotEmpty &&
                          widget.thumbnailUrl != widget.rawUrl) {
                        return CachedNetworkImage(
                          imageUrl: widget.thumbnailUrl!,
                          fit: BoxFit.contain,
                          // 缩略图同口径（磁盘级等比盒）；小缩略图不触发缩放零成本。
                          maxWidthDiskCache: ImageUtils.decodeClamp(
                              containerSize.width, context,
                              max: 1080),
                          maxHeightDiskCache: ImageUtils.decodeClamp(
                              containerSize.height, context,
                              max: 1080),
                          fadeInDuration: Duration.zero,
                          fadeOutDuration: Duration.zero,
                          placeholder: (context, _) => const SizedBox.shrink(),
                          errorBuilder: (context, _, _) => const Center(
                            child: SizedBox(
                              width: 32,
                              height: 32,
                              child: AppProgressIndicator(
                                strokeWidth: 2,
                                color: AppColors.white54,
                              ),
                            ),
                          ),
                        );
                      }
                      return const Center(
                        child: SizedBox(
                          width: 32,
                          height: 32,
                          child: AppProgressIndicator(
                            strokeWidth: 2,
                            color: AppColors.white54,
                          ),
                        ),
                      );
                    },
                    errorBuilder: (context, _, _) => Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        AppIcon(
                          AppIcons.imageBroken(),
                          size: 56,
                          color: AppColors.white54,
                        ),
                        const SizedBox(height: 12),
                        Text(
                          '图片加载失败',
                          style: TextStyle(
                            color: AppColors.white70,
                            fontSize: AppFontSizes.bodyMedium,
                          ),
                        ),
                      ],
                    ),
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
