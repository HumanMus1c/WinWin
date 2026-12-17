import 'package:flutter/widgets.dart';

import 'package:winwin/theme/app_shapes.dart';
import 'package:get/get.dart';
import 'package:winwin/common/widgets/app_scroll_bar.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/skeleton/video_card_v.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/video_card/video_card_adapter.dart';
import 'package:winwin/common/widgets/video_card/video_card_v.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/models/video/rec_video_item.dart';
import 'package:winwin/pages/rcmd/controller.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/services/video_card_meta_service.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/grid.dart';
import 'package:winwin/utils/load_more_gate.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/ui/home/home_chrome_metrics.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/theme/app_typography.dart';

/// Recommended videos feed — ported from PiliPlus's RcmdPage.
class RcmdPage extends StatefulWidget {
  const RcmdPage({super.key});

  @override
  State<RcmdPage> createState() => _RcmdPageState();
}

class _RcmdPageState extends State<RcmdPage>
    with AutomaticKeepAliveClientMixin {
  final RcmdController controller = Get.put(RcmdController());

  /// 演示模式：本地生成的演示卡片数量（向下滚动每次追加"一行"）。
  int _demoCount = 12;

  /// 演示模式：上次追加行的滚动位置（需继续滚动约半屏后才再追加）。
  double _demoLastAppendAt = double.negativeInfinity;

  /// 滚动补货门闩：跨过「距底 1 屏」只触发一次，避免贴底每帧重发请求。
  final LoadMoreGate _loadGate = LoadMoreGate();

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    Pref.demoModeNotifier.addListener(_onDemoChanged);
    controller.scrollController.addListener(_onDemoScroll);
    controller.scrollController.addListener(_onFeedScroll);
  }

  @override
  void dispose() {
    controller.scrollController.removeListener(_onFeedScroll);
    controller.scrollController.removeListener(_onDemoScroll);
    Pref.demoModeNotifier.removeListener(_onDemoChanged);
    super.dispose();
  }

  /// 无限推荐流提前补货：距底不足 1 屏才发起拉取。
  ///
  /// 只允许在视口之外多预取约一屏（2026-10-27 视口预算统一口径）；
  /// 更早触发会把后面多屏内容提前拉回，徒增接口压力。
  void _onFeedScroll() {
    if (Pref.demoMode) return;
    final sc = controller.scrollController;
    if (!sc.hasClients || !sc.position.hasContentDimensions) return;
    if (!_loadGate.shouldTrigger(sc.position)) return;
    controller.onLoadMore();
  }

  /// 下拉刷新：重置门闩（列表内容会被整体替换，重新按「未触底」处理）。
  Future<void> _refresh() {
    _loadGate.reset();
    return controller.onRefresh();
  }

  /// 已自动补货检查过的条目数。
  int _prefillCheckedFor = -1;

  /// 首次进入 / 每批追加后：内容不足「视口 + 1 屏」时主动补一批。
  ///
  /// 解决「首次进入只有一屏、必须手动滚一下才加载 n+1」；滚动中的 n+2
  /// 仍由 [_onFeedScroll] 的 1 屏缓冲触发。
  void _schedulePrefill(int itemCount) {
    if (_prefillCheckedFor == itemCount) return;
    _prefillCheckedFor = itemCount;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || Pref.demoMode) return;
      final sc = controller.scrollController;
      if (!sc.hasClients || !sc.position.hasContentDimensions) return;
      if (!_loadGate.shouldTrigger(sc.position)) return;
      controller.onLoadMore();
    });
  }

  void _onDemoChanged() {
    if (!mounted) return;
    setState(() {});
    if (!Pref.demoMode && controller.loadingState.value is Loading) {
      controller.onRefresh();
    }
  }

  /// 演示模式滚动追加：到达底部且再滚动约半屏后，追加"一行"本地卡片。
  void _onDemoScroll() {
    if (!Pref.demoMode) return;
    final sc = controller.scrollController;
    if (!sc.hasClients || !sc.position.hasContentDimensions) return;
    final pos = sc.position;
    if (pos.pixels < pos.maxScrollExtent - 240) return;
    if (pos.pixels <= _demoLastAppendAt + pos.viewportDimension * 0.5) {
      return;
    }
    _demoLastAppendAt = pos.pixels;
    final perRow = (pos.viewportDimension / 250).floor().clamp(2, 8);
    setState(() => _demoCount += perRow);
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    final colorScheme = AppThemeHost.of(context).colors;
    return AppScrollBar(
      controller: controller.scrollController,
      child: AppRefreshIndicator(
        // 实机反馈#5：指示器出现在可见滚动区域顶部（浮动组合控件下方）。
        // 预留高度随分类行形态变化（宽屏 120 / 窄屏 130），见 HomeChromeMetrics。
        displacement: 12,
        edgeOffset: HomeChromeMetrics.topReserveOf(context),
        strokeWidth: 2.5,
        onRefresh: _refresh,
        child: CustomScrollView(
          controller: controller.scrollController,
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              // 顶部留白避开浮动顶栏 + 分类标签行（宽屏/窄屏高度不同）。
              padding: EdgeInsets.fromLTRB(
                Style.safeSpace,
                HomeChromeMetrics.topReserveOf(context),
                Style.safeSpace,
                100,
              ),
              sliver: Obx(
                () => _buildBody(colorScheme, controller.loadingState.value),
              ),
            ),
          ],
        ),
      ),
    );
  }

  late final gridDelegate = SliverGridDelegateWithExtentAndRatio(
    mainAxisSpacing: Style.cardSpace,
    crossAxisSpacing: Style.cardSpace,
    maxCrossAxisExtent: 240.0,
    childAspectRatio: Style.aspectRatio,
    mainAxisExtent: MediaQuery.textScalerOf(context)
        .scale(Grid.videoCardVInfoExtent),
  );

  Widget _buildBody(
    AppPalette colorScheme,
    LoadingState<List<dynamic>?> loadingState,
  ) {
    // 演示模式：完全使用本地生成的卡片（滚动追加一行，不拉取云端）。
    if (Pref.demoMode) return _buildDemoGrid();
    return switch (loadingState) {
      Loading() => _buildSkeleton,
      Success(:final response) =>
        response != null && response.isNotEmpty
            ? _buildFeedGrid(colorScheme, response)
            : _buildError(colorScheme),
      Error(:final errMsg) => _buildError(colorScheme, errMsg),
    };
  }

  /// 推荐卡片网格；刷新保留旧内容时，在旧内容起点插入「上次看到这里」分隔卡。
  Widget _buildFeedGrid(AppPalette colorScheme, List<dynamic> response) {
    _schedulePrefill(response.length);
    final int? tipAt = controller.lastRefreshAt;
    final bool showTip = tipAt != null && tipAt > 0 && tipAt < response.length;
    return SliverGrid.builder(
      gridDelegate: gridDelegate,
      itemCount: response.length + (showTip ? 1 : 0),
      itemBuilder: (context, index) {
        if (showTip && index == tipAt) {
          return GestureDetector(
            onTap: controller.onRefresh,
            child: Container(
              alignment: Alignment.center,
              padding: const EdgeInsets.all(Style.md),
              decoration: BoxDecoration(
                color: colorScheme.surfaceContainerHigh,
                borderRadius: BorderRadius.circular(AppShapes.miuix.medium.x),
              ),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    '上次看到这里',
                    style: TextStyle(
                      color: colorScheme.onSurfaceVariant,
                      fontSize: AppFontSizes.bodySmall,
                    ),
                  ),
                  const SizedBox(height: 4),
                  Text(
                    '点击刷新',
                    style: TextStyle(color: colorScheme.primary, fontSize: AppFontSizes.bodySmall),
                  ),
                ],
              ),
            ),
          );
        }
        final int itemIndex = showTip && index > tipAt ? index - 1 : index;
        final item = response[itemIndex];
        return _RcmdVideoCard(
          item: item,
          heroTag: 'rcmd_${item.bvid}',
          onTap: () {
            // 推荐流同时可能是 App 模型或 Web 模型，二者均继承
            // BaseRcmdVideoItemModel（含 bvid/cover）。
            if (item is! BaseRcmdVideoItemModel) return;
            final bvid = item.bvid;
            if (bvid == null) return;
            AppLogger.w('Nav', 'tap rcmd bvid=$bvid');
            Navigator.push(
              context,
              AppRoute(
                builder: (_) => VideoDetailPage(
                  bvid: bvid,
                  cover: item.cover,
                  heroTag: 'rcmd_$bvid',
                ),
              ),
            );
          },
          onRemove: () {
            if (controller.loadingState.value case Success(:final response)) {
              if (response != null && itemIndex < response.length) {
                response.removeAt(itemIndex);
                // 溢出点之后的卡片仍有效，只有移除点早于分隔位时才需要左移。
                final tip = controller.lastRefreshAt;
                if (tip != null && itemIndex < tip) {
                  controller.lastRefreshAt = tip - 1;
                }
                controller.loadingState.refresh();
              }
            }
          },
        );
      },
    );
  }

  Widget get _buildSkeleton => SliverGrid.builder(
    gridDelegate: gridDelegate,
    itemBuilder: (context, index) => const VideoCardVSkeleton(),
    itemCount: 10,
  );

  /// 演示模式：本地生成卡片网格（滚动追加见 [_onDemoScroll]）。
  Widget _buildDemoGrid() {
    return SliverGrid.builder(
      gridDelegate: gridDelegate,
      itemCount: _demoCount,
      itemBuilder: (context, index) => DemoVideoCard(
        seed: index,
        onTap: () => _openDemoDetail(context, index),
      ),
    );
  }

  void _openDemoDetail(BuildContext context, int index) {
    Navigator.push(
      context,
      AppRoute(
        builder: (_) => VideoDetailPage(bvid: 'BV1demo$index'),
      ),
    );
  }

  /// Empty / error state with a reload button.
  Widget _buildError(AppPalette colorScheme, [String? errMsg]) {
    return SliverFillRemaining(
      hasScrollBody: false,
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(
            AppIcons.loadFailed(),
            size: 48,
            color: colorScheme.onSurfaceVariant,
          ),
          const SizedBox(height: 16),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24),
            child: Text(
              errMsg ?? '没有数据',
              textAlign: TextAlign.center,
              style: TextStyle(color: colorScheme.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: 24),
          MiuixButton(onPressed: controller.onReload, child: const Text('点击重试')),
        ],
      ),
    );
  }
}

/// 首页推荐卡：App 推荐流不下发 `pubdate`，卡片可见时按 bvid 懒补一次详情元数据。
///
/// 只补齐缺失的发布时间 / 点赞等字段；Web 推荐流已有 `pubdate`，不会发请求。
/// 详情元数据按 bvid 在 [VideoCardMetaService] 内缓存，滚动回来不重复请求。
class _RcmdVideoCard extends StatefulWidget {
  const _RcmdVideoCard({
    required this.item,
    this.heroTag,
    this.onTap,
    this.onRemove,
  });

  final BaseRcmdVideoItemModel item;
  final Object? heroTag;
  final VoidCallback? onTap;
  final VoidCallback? onRemove;

  @override
  State<_RcmdVideoCard> createState() => _RcmdVideoCardState();
}

class _RcmdVideoCardState extends State<_RcmdVideoCard> {
  late VideoCardData _data;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void didUpdateWidget(covariant _RcmdVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.bvid != widget.item.bvid) _load();
  }

  /// 首帧就叠加已缓存统计：App 兜底流在控制器侧已整页补全，
  /// 这里同步命中缓存后点赞与发布时间不会再晚一帧「蹦」出来。
  void _load() {
    final base = VideoCardData.from(widget.item);
    // Web 流自身已带完整统计，不用旧缓存覆盖；只有缺发布时间的 App 流才叠加。
    _data = base.publishedAt == null
        ? VideoCardMetaService.applyCached(base)
        : base;
    _enrich();
  }

  void _enrich() {
    final bvid = _data.bvid;
    if (bvid == null || bvid.isEmpty || _data.publishedAt != null) return;
    VideoCardMetaService.enrich(_data).then((data) {
      if (!mounted || data.bvid != widget.item.bvid) return;
      if (!identical(data, _data)) setState(() => _data = data);
    });
  }

  @override
  Widget build(BuildContext context) {
    return VideoCardV(
      videoItem: _data,
      heroTag: widget.heroTag,
      onTap: widget.onTap,
      onRemove: widget.onRemove,
    );
  }
}
