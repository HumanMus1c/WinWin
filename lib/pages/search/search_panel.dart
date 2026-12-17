import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart' show MiuixCard, MiuixPressFeedbackType, MiuixPressable, MiuixButton;
import 'package:cached_network_image_ce/cached_network_image.dart';

import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/list_load_footer.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/video_card/video_card_h.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/search.dart';
import 'package:winwin/models/search/result.dart';
import 'package:winwin/models/search/search_type.dart';
import 'package:winwin/pages/article/article_page.dart';
import 'package:winwin/pages/bangumi/bangumi_detail_page.dart';
import 'package:winwin/pages/live/live_room_page.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/search/services/search_history_service.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/grid.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/utils/load_more_gate.dart';
import 'package:winwin/utils/num_utils.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/theme/app_typography.dart';

/// 搜索面板 — 单个 Tab 对应的结果列表。
///
/// 移植自 PiliPlus 的 `CommonSearchPanel`，去除 GetX 依赖。
/// 统一处理分页加载、Loading/Error/Success 状态。
class SearchPanel extends StatefulWidget {
  const SearchPanel({
    super.key,
    required this.keyword,
    required this.searchType,
  });

  final String keyword;
  final SearchType searchType;

  @override
  State<SearchPanel> createState() => _SearchPanelState();
}

class _SearchPanelState extends State<SearchPanel>
    with AutomaticKeepAliveClientMixin {
  final ScrollController _scrollController = AppScrollController();

  /// 滚动补货门闩：跨过「距底 1 屏」只触发一次。
  final LoadMoreGate _loadGate = LoadMoreGate();
  final List<dynamic> _items = [];
  int _page = 1;
  bool _loading = false;
  bool _hasMore = true;
  bool _firstLoaded = false;
  String? _errorMsg;

  @override
  bool get wantKeepAlive => true;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _loadData();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _checkAutoLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_hasMore || _loading || !_firstLoaded) return;
      if (_scrollController.hasClients &&
          _scrollController.position.hasContentDimensions) {
        final pos = _scrollController.position;
        // 首屏 / 补批后：不足「视口 + 1 屏」时主动补齐下一批（无需等滚动）。
        if (_loadGate.shouldTrigger(pos)) {
          _loadMore();
        }
      }
    });
  }

  void _onScroll() {
    if (_scrollController.hasClients &&
        _scrollController.position.hasContentDimensions &&
        _loadGate.shouldTrigger(_scrollController.position)) {
      _loadMore();
    }
  }

  Future<void> _loadData() async {
    if (_loading) return;
    setState(() {
      _loading = true;
      _errorMsg = null;
      if (_page == 1) _firstLoaded = false;
    });

    // 视口预算：搜索结果卡片约 110 行高，冷启动首批最多 2 屏、补批最多 1 屏。
    final pageSize = ViewportLoadBudget.capRequestItems(
      fallback: 20,
      visibleItems: ViewportLoadBudget.visibleGridItems(
        viewportExtent: ViewportLoadBudget.viewportExtentOf(
          _scrollController,
          reservedHeight: 160,
        ),
        viewportWidth: ViewportLoadBudget.windowLogicalWidth - 24,
        rowExtent: 118,
        maxCrossAxisExtent: 440,
      ),
      firstPage: _page == 1,
    );
    final res = await SearchHttp.searchByType(
      searchType: widget.searchType,
      keyword: widget.keyword,
      page: _page,
      pageSize: pageSize,
    );

    if (!mounted) return;
    setState(() {
      _loading = false;
      _firstLoaded = true;
      switch (res) {
        case Success(:final response):
          final list = response.list ?? [];
          if (_page == 1) _items.clear();
          _items.addAll(list);
          _hasMore = list.length >= pageSize;
          if (_hasMore) _page++;
        case Error(:final errMsg):
          _errorMsg = errMsg ?? '加载失败';
        case Loading():
          break;
      }
    });
    _checkAutoLoad();
  }

  void _loadMore() {
    if (!_loading && _hasMore && _firstLoaded) {
      _loadData();
    }
  }

  Future<void> _onRefresh() async {
    _loadGate.reset();
    _page = 1;
    _hasMore = true;
    await _loadData();
  }

  SliverGridDelegate _getGridDelegate() {
    switch (widget.searchType) {
      case SearchType.video:
        return Grid.videoCardHDelegate(
          maxCrossAxisExtent: 440.0,
          mainAxisExtent: 110.0,
        );
      case SearchType.biliUser:
        return Grid.userCardDelegate(
          maxCrossAxisExtent: 440.0,
          mainAxisExtent: 76.0,
        );
      case SearchType.liveRoom:
        return Grid.videoCardHDelegate(
          maxCrossAxisExtent: 440.0,
          mainAxisExtent: 110.0,
        );
      case SearchType.mediaBangumi:
      case SearchType.mediaFt:
        return Grid.pgcCardDelegate(
          maxCrossAxisExtent: 440.0,
          mainAxisExtent: 130.0,
        );
      case SearchType.article:
        return Grid.videoCardHDelegate(
          maxCrossAxisExtent: 440.0,
          mainAxisExtent: 110.0,
        );
    }
  }

  @override
  Widget build(BuildContext context) {
    super.build(context);
    if (Pref.demoMode) {
      return const DemoListSkeleton();
    }
    if (!_firstLoaded && _loading) {
      return const Center(child: AppProgressIndicator());
    }
    if (_firstLoaded && _items.isEmpty && _errorMsg != null) {
      return _buildErrorView();
    }
    if (_firstLoaded && _items.isEmpty) {
      return _buildEmptyView();
    }
    return AppRefreshIndicator(
      displacement: 40.0,
      strokeWidth: 2.5,
      onRefresh: _onRefresh,
      child: CustomScrollView(
        controller: _scrollController,
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid.builder(
              gridDelegate: _getGridDelegate(),
              itemCount: _items.length,
              itemBuilder: (context, index) => _buildItem(_items[index]),
            ),
          ),
          SliverToBoxAdapter(
            child: _buildFooter(),
          ),
        ],
      ),
    );
  }

  Widget _buildItem(dynamic item) {
    return switch (widget.searchType) {
      SearchType.video => _buildVideoCard(item as SearchVideoItemModel),
      SearchType.biliUser => _buildUserCard(item as SearchUserItemModel),
      SearchType.liveRoom => _buildLiveCard(item as SearchLiveItemModel),
      SearchType.mediaBangumi || SearchType.mediaFt =>
        _buildPgcCard(item as SearchPgcItemModel),
      SearchType.article => _buildArticleCard(item as SearchArticleItemModel),
    };
  }

  // ─────────────────────────── 视频卡片 ───────────────────────────

  Widget _buildVideoCard(SearchVideoItemModel item) {
    return VideoCardH(
      videoItem: item,
      coverWidth: 144,
      onTap: () {
        if (item.mid != null && (item.author?.isNotEmpty ?? false)) {
          SearchHistoryService().addVisitedUser(
            mid: item.mid!,
            name: item.author!,
            face: item.face ?? '',
          );
        }
        // 直播条目（`type == 'live_room'`，模型标记 `isLive`）无 bvid，
        // 按直播间 ID 跳转，否则会命中下方 bvid 空判而静默无响应。
        if (item.isLive && item.roomId != null) {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => LiveRoomPage(roomId: item.roomId!),
            ),
          );
          return;
        }
        if (item.bvid != null) {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => VideoDetailPage(bvid: item.bvid!),
            ),
          );
        }
      },
    );
  }

  // ─────────────────────────── 用户卡片 ───────────────────────────

  Widget _buildUserCard(SearchUserItemModel item) {
    final tokens = AppThemeHost.of(context);
    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          if (item.mid != null && (item.uname?.isNotEmpty ?? false)) {
            SearchHistoryService().addVisitedUser(
              mid: item.mid!,
              name: item.uname!,
              face: item.upic ?? '',
            );
          }
          if (item.mid != null) {
            Navigator.push(
              context,
              AppRoute(
                builder: (_) => MemberSpacePage(mid: item.mid!),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
          child: Row(
            children: [
              ClipOval(
                child: CachedNetworkImage(
                  imageUrl: ImageUtils.thumbnailUrl(item.upic, type: 'avatar'),
                  width: 48,
                  height: 48,
                  fit: BoxFit.cover,
                  memCacheWidth: ImageUtils.decodeClamp(48, context, max: 256),
                  memCacheHeight: ImageUtils.decodeClamp(48, context, max: 256),
                  placeholder: (_, _) => Container(
                    color: tokens.colors.surfaceContainer,
                  ),
                  errorBuilder: (_, _, _) => Container(
                    color: tokens.colors.surfaceContainer,
                    child: AppIcon(AppIcons.profile()),
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            item.uname ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: tokens.text.titleSmall?.copyWith(
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                        if (item.level != null) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 4, vertical: 1),
                            decoration: BoxDecoration(
                              color: AppColors.orange,
                              borderRadius: BorderRadius.circular(2),
                            ),
                            child: Text(
                              'Lv${item.level}',
                              style: const TextStyle(
                                  color: AppColors.white,
                                  fontSize: AppFontSizes.labelSmall,
                                  fontWeight: FontWeight.bold),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 3),
                    Text(
                      '粉丝: ${NumUtils.formatNum(item.fans)}  视频: ${NumUtils.formatNum(item.videos)}',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                    ),
                    if (item.verifyInfo != null &&
                        item.verifyInfo!.isNotEmpty)
                      Text(
                        item.verifyInfo!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                      ),
                  ],
                ),
              ),
              if (item.isLive == 1)
                Container(
                  margin: const EdgeInsets.only(left: 6),
                  padding:
                      const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                  decoration: BoxDecoration(
                    color: biliPink,
                    borderRadius: BorderRadius.circular(4),
                  ),
                  child: const Text(
                    '直播中',
                    style: TextStyle(color: AppColors.white, fontSize: AppFontSizes.labelSmall),
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── 直播卡片 ───────────────────────────

  Widget _buildLiveCard(SearchLiveItemModel item) {
    final tokens = AppThemeHost.of(context);
    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          final roomId = item.roomid;
          if (roomId == null) {
            showToast(
              context,
              '暂不支持打开该直播间',
              duration: const Duration(seconds: 2),
            );
            return;
          }
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => LiveRoomPage(
                roomId: roomId,
                title: item.title,
                uname: item.uname,
                cover: item.cover,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                child: SizedBox(
                  width: 144,
                  height: 144 * 9 / 16,
                  child: Stack(
                    fit: StackFit.expand,
                    children: [
                      CachedNetworkImage(
                        imageUrl: ImageUtils.thumbnailUrl(item.cover,
                            width: 144, height: 81),
                        fit: BoxFit.cover,
                        memCacheWidth:
                            ImageUtils.decodeClamp(144, context, max: 1080),
                        memCacheHeight:
                            ImageUtils.decodeClamp(81, context, max: 1080),
                        placeholder: (_, _) => Container(
                          color: tokens.colors.surfaceContainer,
                        ),
                        errorBuilder: (_, _, _) => Container(
                          color: tokens.colors.surfaceContainer,
                          child: AppIcon(AppIcons.error()),
                        ),
                      ),
                      Positioned(
                        left: 4,
                        bottom: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: biliPink,
                            borderRadius: BorderRadius.circular(2),
                          ),
                          child: Text(
                            '${NumUtils.formatNum(item.online)}人气',
                            style: const TextStyle(
                                color: AppColors.white, fontSize: AppFontSizes.labelSmall),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall,
                    ),
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        AppIcon(AppIcons.profile(),
                            size: 13, color: tokens.colors.onSurfaceVariant),
                        const SizedBox(width: 3),
                        Flexible(
                          child: Text(
                            item.uname ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: TextStyle(
                                fontSize: AppFontSizes.bodySmall, color: tokens.colors.onSurfaceVariant),
                          ),
                        ),
                      ],
                    ),
                    if (item.cateName != null) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.cateName!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── 番剧/影视卡片 ───────────────────────────

  Widget _buildPgcCard(SearchPgcItemModel item) {
    final tokens = AppThemeHost.of(context);
    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => BangumiDetailPage(
                seasonId: item.seasonId,
                mediaId: item.mediaId,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                child: SizedBox(
                  width: 80,
                  height: 114,
                  child: CachedNetworkImage(
                    imageUrl: ImageUtils.thumbnailUrl(item.cover,
                        width: 80, height: 114),
                    fit: BoxFit.cover,
                    memCacheWidth:
                        ImageUtils.decodeClamp(80, context, max: 1080),
                    memCacheHeight:
                        ImageUtils.decodeClamp(114, context, max: 1080),
                    placeholder: (_, _) => Container(
                      color: tokens.colors.surfaceContainer,
                    ),
                    errorBuilder: (_, _, _) => Container(
                      color: tokens.colors.surfaceContainer,
                      child: AppIcon(AppIcons.error()),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall,
                    ),
                    if (item.orgTitle != null &&
                        item.orgTitle!.isNotEmpty) ...[
                      const SizedBox(height: 2),
                      Text(
                        item.orgTitle!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                      ),
                    ],
                    const SizedBox(height: 4),
                    if (item.areas != null || item.styles != null)
                      Text(
                        [item.areas, item.styles]
                            .where((s) => s != null && s.isNotEmpty)
                            .join(' · '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                      ),
                    const Spacer(),
                    if (item.indexShow != null)
                      Text(
                        item.indexShow!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                            fontSize: AppFontSizes.labelMedium,
                            color: biliPink,
                            fontWeight: FontWeight.w500),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── 专栏卡片 ───────────────────────────

  Widget _buildArticleCard(SearchArticleItemModel item) {
    final tokens = AppThemeHost.of(context);
    final hasImg = item.imageUrls != null && item.imageUrls!.isNotEmpty;
    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          final articleId = item.id;
          if (articleId == null) {
            showToast(
              context,
              '暂不支持打开该专栏',
              duration: const Duration(seconds: 2),
            );
            return;
          }
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => ArticlePage(
                id: articleId.toString(),
                title: item.title,
                cover: hasImg ? item.imageUrls!.first : null,
                desc: item.desc,
              ),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(8),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (hasImg) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                  child: SizedBox(
                    width: 120,
                    height: 94,
                    child: CachedNetworkImage(
                      imageUrl: ImageUtils.thumbnailUrl(item.imageUrls!.first,
                          width: 120, height: 94),
                      fit: BoxFit.cover,
                      memCacheWidth:
                          ImageUtils.decodeClamp(120, context, max: 1080),
                      memCacheHeight:
                          ImageUtils.decodeClamp(94, context, max: 1080),
                      placeholder: (_, _) => Container(
                        color: tokens.colors.surfaceContainer,
                      ),
                      errorBuilder: (_, _, _) => const SizedBox.shrink(),
                    ),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      item.title ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall,
                    ),
                    if (item.desc != null && item.desc!.isNotEmpty) ...[
                      const SizedBox(height: 4),
                      Text(
                        item.desc!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                      ),
                    ],
                    const Spacer(),
                    Text(
                      '${NumUtils.formatNum(item.view)}阅读 · ${NumUtils.formatNum(item.like)}喜欢',
                      style: TextStyle(
                          fontSize: AppFontSizes.labelMedium, color: tokens.colors.onSurfaceVariant),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ─────────────────────────── 状态视图 ───────────────────────────

  Widget _buildFooter() {
    // 恒高槽位：转圈 / 没有更多 / 失败重试 / 空白 切换不改变内容总长。
    return ListLoadFooter(
      loading: _loading,
      hasMore: _hasMore,
      errorText: _hasMore ? _errorMsg : null,
      onRetry: _loadMore,
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(AppIcons.error(), size: 48),
          const SizedBox(height: Style.sm),
          Text(_errorMsg!),
          const SizedBox(height: Style.md),
          MiuixButton(onPressed: _onRefresh, child: const Text('重试')),
        ],
      ),
    );
  }

  Widget _buildEmptyView() {
    return Center(
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          AppIcon(AppIcons.searchEmpty(),
              size: 48, color: AppThemeHost.of(context).colors.onSurfaceVariant),
          const SizedBox(height: Style.sm),
          Text(
            '没有找到相关内容',
            style: TextStyle(color: AppThemeHost.of(context).colors.onSurfaceVariant),
          ),
        ],
      ),
    );
  }
}
