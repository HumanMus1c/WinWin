import 'package:teak_ui/teak_ui.dart'
    show MiuixCard, MiuixIconButton, MiuixPressFeedbackType, MiuixPressable, MiuixTextButton;
import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/list_load_footer.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/skeleton/video_card_h.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/common/widgets/video_card/video_card_info.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/demo/demo_overrides.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/history.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/models/history/history_models.dart';
import 'package:winwin/pages/article/article_page.dart';
import 'package:winwin/pages/bangumi/bangumi_detail_page.dart';
import 'package:winwin/pages/live/live_room_page.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/services/history_recovery.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_empty_state.dart';
import 'package:winwin/utils/duration_utils.dart';
import 'package:winwin/utils/grid.dart';
import 'package:winwin/utils/load_more_gate.dart';
import 'package:winwin/utils/utils.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tab_view.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/theme/app_shapes.dart';

/// 历史记录页面（移植自 PiliPlus `lib/pages/history/`，重构为自适应多列宫格排版）。
///
/// 多类型支持（对标官方 `/x/web-interface/history/cursor` 与上游 PiliPlus）：
/// - 分类栏由服务端 `data.tab` 动态下发（官方 `type` 全集 `all/archive/live/article`）；
/// - 切换分类按 `type` 重新分页，各分类独立缓存（切回不重拉）；
/// - 点击按 `history.business` 跳转对应落地页：稿件→视频、番剧/影视(pgc)→番剧详情、
///   直播(live)→直播间、专栏/文集(article/article-list)→文章页。
void showHistoryPage(BuildContext context) {
  Navigator.of(
    context,
  ).push(AppRoute<void>(builder: (_) => const HistoryPage()));
}

/// 单个分类（type）的分页状态（对齐上游「每 type 一个 Controller 保活」）。
class _HistoryTabState {
  final List<HistoryItem> items = [];
  int? max;
  int? viewAt;
  bool hasMore = true;
  bool loading = true;
  bool isLoadingMore = false;
  String? error;

  /// 是否已完成过一次**成功**加载（切回该分类时据此判断是否需重新请求）。
  bool loaded = false;

  /// 该分类页是否已发起过一次加载（[AppTabPager] 首次构建该页时触发）。
  bool started = false;
}

class HistoryPage extends StatefulWidget {
  const HistoryPage({super.key});

  @override
  State<HistoryPage> createState() => _HistoryPageState();
}

class _HistoryPageState extends State<HistoryPage> {
  /// 各分类独立的滚动控制器（[AppTabPager] 每页保活，滚动位置互不影响）。
  final Map<String, ScrollController> _scrollControllers = {};

  /// 各分类独立的滚动补货门闩（跨过「距底 1 屏」只触发一次）。
  final Map<String, LoadMoreGate> _loadGates = {};

  /// 当前分类（官方 `type`：all/archive/live/article）。
  String _type = 'all';

  /// 各分类独立状态缓存。
  final Map<String, _HistoryTabState> _tabStates = {};

  /// 服务端下发的分类列表（仅在 `all` 首次刷新时捕获）。
  List<HistoryTab> _tabs = const [];

  /// 演示模式：本地追加的演示卡片数量（滚动每次仅 +1 行）。
  int _demoExtra = 0;

  /// 演示模式：上次追加行的滚动位置（需继续滚动约半屏后才再追加）。
  double _demoLastAppendAt = double.negativeInfinity;

  _HistoryTabState get _state => _stateOf(_type);

  _HistoryTabState _stateOf(String type) =>
      _tabStates.putIfAbsent(type, _HistoryTabState.new);

  /// 分类对应的滚动控制器（首次取用时创建并挂载滚动监听）。
  ScrollController _scrollControllerFor(String type) =>
      _scrollControllers.putIfAbsent(type, () {
        final controller = AppScrollController();
        controller.addListener(() => _onScroll(type));
        return controller;
      });

  LoadMoreGate _loadGateFor(String type) =>
      _loadGates.putIfAbsent(type, LoadMoreGate.new);

  @override
  void initState() {
    super.initState();
    AccountService().addListener(_onAccountChanged);
    _load('all', refresh: true);
    // 演示模式切换时重建（骨架即时生效）。
    Pref.demoModeNotifier.addListener(_onDemoChanged);
  }

  void _onDemoChanged() {
    if (!mounted) return;
    setState(() {});
    if (!Pref.demoMode && _state.items.isEmpty) {
      _load(_type, refresh: true);
    }
  }

  @override
  void dispose() {
    AccountService().removeListener(_onAccountChanged);
    Pref.demoModeNotifier.removeListener(_onDemoChanged);
    for (final controller in _scrollControllers.values) {
      controller.dispose();
    }
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    if (AccountService().isLogin) {
      _load(_type, refresh: true);
    } else {
      setState(() {
        _tabStates.clear();
        _tabs = const [];
        _type = 'all';
        final s = _state;
        s.loading = false;
        s.error = '请先登录';
      });
    }
  }

  /// 切换分类（内容由 [AppTabPager] 承载；首次进入该分类页时才请求数据）。
  void _switchType(String type) {
    if (_type == type) return;
    setState(() => _type = type);
  }

  void _checkAutoLoad(String type) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final s = _stateOf(type);
      if (!s.hasMore || s.loading || s.isLoadingMore) return;
      final controller = _scrollControllerFor(type);
      if (controller.hasClients &&
          controller.position.hasContentDimensions) {
        final pos = controller.position;
        // 首屏 / 补批后：不足「视口 + 1 屏」时主动补齐下一批（无需等滚动）。
        if (_loadGateFor(type).shouldTrigger(pos)) {
          _load(type);
        }
      }
    });
  }

  Future<void> _load(String type, {bool refresh = false}) async {
    final s = _stateOf(type);
    s.started = true;
    // 演示模式：不拉取云端列表（滚动追加在 _onScroll 中本地处理）。
    if (Pref.demoMode) {
      s.loading = false;
      return;
    }
    await ensureBootstrap();
    if (refresh) {
      _loadGateFor(type).reset();
      s.max = null;
      s.viewAt = null;
      s.hasMore = true;
      s.items.clear();
      s.loading = true;
      s.isLoadingMore = false;
      s.error = null;
      setState(() {});
    } else {
      if (!s.hasMore || s.isLoadingMore) return;
      s.isLoadingMore = true;
      setState(() {});
    }

    if (!Accounts.main.isLogin) {
      AppLogger.w(
        'HistoryPage',
        'Accounts.main is not login: ${Accounts.main.runtimeType}',
      );
      setState(() {
        s.loading = false;
        s.isLoadingMore = false;
        s.error = '请先登录';
      });
      return;
    }

    AppLogger.d(
      'HistoryPage',
      'Loading history type: $type max: ${s.max}, viewAt: ${s.viewAt}',
    );
    // 视口预算：历史卡片为 VideoCardH 宫格，冷启动首批最多 2 屏、
    // 滚动补批最多 1 屏；小窗口下自动收紧每页条数。
    final visibleItems = ViewportLoadBudget.visibleGridItems(
      viewportExtent: ViewportLoadBudget.viewportExtentOf(
        _scrollControllerFor(type),
        reservedHeight: 160,
      ),
      viewportWidth: ViewportLoadBudget.windowLogicalWidth - 24,
      rowExtent: 116,
      maxCrossAxisExtent: 420,
    );
    final pageSize = ViewportLoadBudget.capRequestItems(
      fallback: 20,
      visibleItems: visibleItems,
      firstPage: refresh || s.max == null,
    );
    final res = await HistoryHttp.historyList(
      type: type,
      max: s.max,
      viewAt: s.viewAt,
      ps: pageSize,
    );
    if (!mounted) return;

    switch (res) {
      case Success(:final response):
        AppLogger.d('HistoryPage', 'Loaded ${response.list?.length} items');
        setState(() {
          s.loading = false;
          s.isLoadingMore = false;
          s.error = null;
          s.loaded = true;
          if (response.list != null) s.items.addAll(response.list!);
          // 分类栏仅由 `all` 首次刷新时捕获（官方仅在默认分类下发 tab）。
          if (refresh &&
              type == 'all' &&
              response.tab != null &&
              response.tab!.isNotEmpty) {
            _tabs = response.tab!;
          }
          // 游标分页：优先使用服务端下发的 cursor，回退到末尾项推算
          if (response.cursor != null &&
              response.cursor!.max != null &&
              response.cursor!.max! > 0) {
            s.max = response.cursor!.max;
            s.viewAt = response.cursor!.viewAt;
            s.hasMore = (response.list?.length ?? 0) >= pageSize && s.max != 0;
          } else if (response.list != null && response.list!.isNotEmpty) {
            final last = response.list!.last;
            s.max = last.history.oid;
            s.viewAt = last.viewAt;
            s.hasMore = response.list!.length >= pageSize;
          } else {
            s.hasMore = false;
          }
        });
        _checkAutoLoad(type);
      case Error(:final errMsg):
        AppLogger.e('HistoryPage', 'Load failed: $errMsg');
        setState(() {
          s.loading = false;
          s.isLoadingMore = false;
          if (s.items.isEmpty) {
            s.error = errMsg ?? '加载失败';
          }
        });
      case Loading():
        break;
    }
  }

  void _onScroll(String type) {
    final s = _stateOf(type);
    if (!s.hasMore || s.loading || s.isLoadingMore) return;
    final controller = _scrollControllerFor(type);
    if (controller.hasClients && controller.position.hasContentDimensions) {
      final pos = controller.position;
      // 演示模式：滚动仅本地追加"一行"（数量=视口列数），不请求云端。
      if (Pref.demoMode) {
        if (pos.pixels < pos.maxScrollExtent - 240) return;
        if (pos.pixels <= _demoLastAppendAt + pos.viewportDimension * 0.5) {
          return;
        }
        _demoLastAppendAt = pos.pixels;
        final perRow = (pos.viewportDimension / 460).floor().clamp(2, 8);
        setState(() => _demoExtra += perRow);
        return;
      }
      // 跨过「距底 1 屏」只触发一次（贴底不重复请求）。
      if (!_loadGateFor(type).shouldTrigger(pos)) return;
      _load(type);
    }
  }

  Future<void> _deleteItem(HistoryItem item) async {
    final res = await HistoryHttp.delHistory(item.delKid);
    if (!mounted) return;
    switch (res) {
      case Success():
        setState(() => _state.items.remove(item));
      case Error(:final errMsg):
        showToast(context, errMsg ?? '删除失败');
      case Loading():
        break;
    }
  }

  /// 打开历史项：按 `history.business` 分发到对应落地页。
  ///
  /// - `archive`/空 → 普通视频详情（可续播）；
  /// - `pgc` → 番剧/影视详情（按 epid）；
  /// - `live` → 直播间（未开播则提示）；
  /// - `article`/`article-list` → 专栏/文集文章页；
  /// - `cheese`（课程）→ 暂不支持（WinWin 尚无课程落地页）。
  Future<void> _openItem(HistoryItem item) async {
    final business = item.history.business ?? 'archive';

    // 失效稿件（标题为空）：先尝试恢复档案，再决定打开还是展示不可见详情。
    if (item.isUnavailable && (business == 'archive' || business.isEmpty)) {
      final info = HistoryRecoveryService.cached(item.history.oid) ??
          await HistoryRecoveryService.lookup(item);
      if (!mounted) return;
      if (info?.accessible != true) {
        await _showUnavailableDialog(item, info);
        return;
      }
    }

    // 专栏 / 文集
    if (business.contains('article')) {
      final id =
          business == 'article-list' ? item.history.cid : item.history.oid;
      if (id == null) {
        showToast(context, '暂不支持打开该类型记录');
        return;
      }
      Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => ArticlePage(
            id: id.toString(),
            title: item.title,
            cover: item.coverUrl,
          ),
        ),
      );
      return;
    }

    // 直播
    if (business == 'live') {
      if (item.liveStatus != 1) {
        showToast(context, '直播未开播');
        return;
      }
      final roomId = item.history.oid;
      if (roomId == null) {
        showToast(context, '暂不支持打开该类型记录');
        return;
      }
      Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => LiveRoomPage(
            roomId: roomId,
            title: item.title,
            cover: item.coverUrl,
          ),
        ),
      );
      return;
    }

    // 番剧 / 影视（pgc）
    if (business == 'pgc') {
      final epId = item.history.epid;
      if (epId == null) {
        showToast(context, '暂不支持打开该类型记录');
        return;
      }
      Navigator.of(context).push(
        AppRoute<void>(
          builder: (_) => BangumiDetailPage(
            epId: epId,
            cover: item.coverUrl,
            title: item.title,
          ),
        ),
      );
      return;
    }

    // 稿件（archive / 空）
    final bvid = item.history.bvid;
    final isArchive = business == 'archive' || business.isEmpty;
    if (bvid == null || bvid.isEmpty || !isArchive) {
      showToast(context, '暂不支持打开该类型记录');
      return;
    }
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => VideoDetailPage(
          bvid: bvid,
          cover: item.coverUrl,
          heroTag: 'history_$bvid',
        ),
      ),
    );
  }

  /// 失效稿件详情弹窗：展示状态、UP、播放时间、恢复的简介，并支持复制 AV 号。
  Future<void> _showUnavailableDialog(
    HistoryItem item,
    HistoryRecoveryInfo? info,
  ) async {
    final title = info?.title?.isNotEmpty == true
        ? info!.title!
        : (item.title?.isNotEmpty == true ? item.title! : '稿件不可见');
    final reason = info?.reason ?? '该稿件当前不可访问';
    final aid = item.history.oid;
    final buffer = StringBuffer()
      ..write('状态：$reason')
      ..write('\nUP 主：${(item.authorName ?? '').isEmpty ? '未知' : item.authorName}')
      ..write('\n播放时间：${VideoCardInfoText.playedAt(item.viewAt)}');
    if (info?.description?.isNotEmpty == true) {
      buffer
        ..write('\n\n简介：')
        ..write(info!.description);
    }

    await showAppDialog<void>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: Text(title, maxLines: 2, overflow: TextOverflow.ellipsis),
        content: SingleChildScrollView(
          child: Text(buffer.toString(), style: const TextStyle(height: 1.5)),
        ),
        actions: [
          MiuixTextButton('关闭', onPressed: () => Navigator.pop(ctx)),
          if (aid != null && aid > 0)
            AppPrimaryButton(
              onPressed: () {
                Utils.copyText('av$aid');
                Navigator.pop(ctx);
                showToast(context, '已复制 AV 号：av$aid');
              },
              child: const Text('复制 AV 号'),
            ),
        ],
      ),
    );
  }

  Future<void> _clearAll() async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: const Text('清空历史'),
        content: const Text('确定清空所有观看历史？此操作不可撤销。'),
        actions: [
          MiuixTextButton('取消', onPressed: () => Navigator.pop(ctx, false)),
          AppPrimaryButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('清空')),
        ],
      ),
    );
    if (confirmed != true) return;

    final res = await HistoryHttp.clearHistory();
    if (!mounted) return;
    switch (res) {
      case Success():
        setState(() {
          // 服务端清空所有类型，同步清空全部分类缓存。
          for (final st in _tabStates.values) {
            st.items.clear();
            st.hasMore = false;
          }
        });
      case Error(:final errMsg):
        showToast(context, errMsg ?? '清空失败');
      case Loading():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      title: '历史',
      actions: [
        if (!Pref.demoMode && _state.items.isNotEmpty)
          MiuixIconButton(
            onPressed: _clearAll,

            child: AppTooltip(
              message: '清空',
              child: AppIcon(AppIcons.clearAll()),
            ),
          ),
      ],
      body: Pref.demoMode ? _buildDemoList() : _buildContent(context),
    );
  }

  /// 分类项：`全部` + 服务端下发分类（顺序与分类条一致）。
  List<({String type, String label})> get _tabEntries =>
      <({String type, String label})>[
        (type: 'all', label: '全部'),
        for (final t in _tabs)
          if (t.type != null && t.type!.isNotEmpty && t.name != null)
            (type: t.type!, label: t.name!),
      ];

  /// 正文：分类栏 + 内容区（分类未下发或演示模式下退化为纯内容）。
  Widget _buildContent(BuildContext context) {
    final entries = _tabEntries;
    if (entries.isEmpty) return _buildTabPage('all');
    final selected = entries.indexWhere((entry) => entry.type == _type);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _buildTabBar(context, entries),
        Expanded(
          // 跟手翻页：每类独立页面并保活，转场与评论区/相关推荐一致。
          child: AppTabPager(
            index: selected < 0 ? 0 : selected,
            pageCount: entries.length,
            onChanged: (index) => _switchType(entries[index].type),
            pageKey: (index) => entries[index].type,
            builder: (context, index) => _buildTabPage(entries[index].type),
          ),
        ),
      ],
    );
  }

  /// 单个分类页内容（[AppTabPager] 首次构建该页时发起首屏请求）。
  Widget _buildTabPage(String type) {
    final s = _stateOf(type);
    if (!s.started) {
      // 页面首次滑入：标记并在本帧后发请求（不阻塞首帧布局）。
      s.started = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) _load(type, refresh: true);
      });
    }
    if (s.loading && s.items.isEmpty) return _buildSkeleton(type);
    if (s.error != null && s.items.isEmpty) return _buildError(type, s);
    if (s.items.isEmpty) {
      return AppEmptyState(
        icon: AppIcon(AppIcons.history(selected: false)),
        title: '暂无观看记录',
        subtitle: '看过的视频会出现在这里',
      );
    }
    return _buildList(type, s);
  }

  /// 分类胶囊栏：`全部` + 服务端下发分类（对齐上游 PiliPlus）。
  ///
  /// 形态由 [AppTabStrip] 按窗口宽度自动切换：宽屏为紧凑胶囊轨道（鼠标优先：
  /// hover / 手型光标 / 滚轮横滚），窄屏为 42 高宽体页签（手指优先）。
  /// 分类数量由服务端下发、会变化，故走 `selectedIndex / onSelected`
  /// 而不是 [AppTabController]（后者长度为 final）。
  Widget _buildTabBar(
    BuildContext context,
    List<({String type, String label})> entries,
  ) {
    final selected = entries.indexWhere((entry) => entry.type == _type);
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: Style.safeSpace),
      child: AppTabStrip(
        tabs: [for (final entry in entries) entry.label],
        selectedIndex: selected < 0 ? 0 : selected,
        onSelected: (index) => _switchType(entries[index].type),
        // 外框总高 = 34 + 4×2 = 42，与动态页 TAB 栏同高、同悬浮材质。
        railHeight: 34,
        wideHeight: 34,
        surface: true,
      ),
    );
  }

  /// 内容列表（指定分类）。
  Widget _buildList(String type, _HistoryTabState s) {
    return NotificationListener<ScrollNotification>(
      onNotification: (n) {
        if (n is ScrollUpdateNotification || n is ScrollEndNotification) {
          _onScroll(type);
        }
        return false;
      },
      child: AppRefreshIndicator(
        displacement: 40.0,
        strokeWidth: 2.5,
        color: biliPink,
        onRefresh: () => _load(type, refresh: true),
        child: CustomScrollView(
          controller: _scrollControllerFor(type),
          physics: const AlwaysScrollableScrollPhysics(),
          slivers: [
            SliverPadding(
              padding: const EdgeInsets.all(Style.safeSpace),
              sliver: SliverGrid.builder(
                gridDelegate: Grid.videoCardHDelegate(
                  maxCrossAxisExtent: 440.0,
                  mainAxisExtent: _historyRowExtent(context),
                ),
                itemCount: s.items.length,
                itemBuilder: (context, index) {
                  final item = s.items[index];
                  return _HistoryCard(
                    item: item,
                    onDelete: () => _deleteItem(item),
                    onTap: () => _openItem(item),
                  );
                },
              ),
            ),
            // 恒高槽位：转圈 / 没有更多 / 空白 切换不改变内容总长。
            SliverToBoxAdapter(
              child: ListLoadFooter(
                loading: s.isLoadingMore,
                hasMore: s.hasMore,
                errorText: s.error,
                onRetry: s.items.isNotEmpty ? () => _load(type) : null,
              ),
            ),
          ],
        ),
      ),
    );
  }

  /// 演示模式：本地列表（初始仅填充视口所需行数；滚动每次仅 +1 行）。
  Widget _buildDemoList() {
    final perRow = (MediaQuery.sizeOf(context).width / 460).floor().clamp(2, 8);
    final rowsFit = ((MediaQuery.sizeOf(context).height - 160) / 122)
        .ceil()
        .clamp(3, 12);
    return CustomScrollView(
      controller: _scrollControllerFor('all'),
      physics: const AlwaysScrollableScrollPhysics(),
      slivers: [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverGrid.builder(
            gridDelegate: Grid.videoCardHDelegate(
              maxCrossAxisExtent: 440.0,
              mainAxisExtent: _historyRowExtent(context),
            ),
            itemCount: rowsFit * perRow + _demoExtra,
            itemBuilder: (context, index) => DemoVideoCardH(
              seed: index,
              onTap: () => _openDemoVideo(context, index),
            ),
          ),
        ),
      ],
    );
  }

  /// 演示模式：打开本地演示视频详情（不拉取云端数据）。
  void _openDemoVideo(BuildContext context, int index) {
    Navigator.push(
      context,
      AppRoute(builder: (_) => VideoDetailPage(bvid: 'BV1demo$index')),
    );
  }

  Widget _buildSkeleton(String type) {
    return AppRefreshIndicator(
      displacement: 40.0,
      strokeWidth: 2.5,
      color: biliPink,
      onRefresh: () => _load(type, refresh: true),
      child: CustomScrollView(
        controller: _scrollControllerFor(type),
        physics: const AlwaysScrollableScrollPhysics(),
        slivers: [
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid.builder(
              gridDelegate: Grid.videoCardHDelegate(
                maxCrossAxisExtent: 440.0,
                mainAxisExtent: _historyRowExtent(context),
              ),
              itemCount: 12,
              itemBuilder: (context, index) =>
                  const VideoCardHSkeleton(coverWidth: 140, inCard: true, showProgressSlot: true),
            ),
          ),
        ],
      ),
    );
  }

  /// 错误/未登录态：未登录用语义空态，其余用统一错误态（含重试）。
  Widget _buildError(String type, _HistoryTabState s) {
    final err = s.error;
    if (err == '请先登录') {
      return AppEmptyState(
        icon: AppIcon(AppIcons.profile()),
        title: '请先登录',
        subtitle: '登录后可查看历史记录',
      );
    }
    return AppErrorState(
      message: err ?? '加载失败',
      onRetry: () => _load(type, refresh: true),
    );
  }

  /// 历史卡片行高：随全局文本缩放增高，避免 150% 下标题/进度行垂直溢出。
  ///
  /// 基准 110dp 为 100% 缩放实测高度；每 0.1× 增加 5dp，封顶 +25dp
  /// （2× 及以上不再继续拉高，避免卡片过度空旷）。
  double _historyRowExtent(BuildContext context) {
    final scale = MediaQuery.textScalerOf(context).scale(1);
    return 110.0 + 50.0 * (scale - 1).clamp(0.0, 0.5);
  }
}

/// 历史记录多列横向卡片（统一历史 / 收藏夹 / 稍后再看的信息布局规范）。
///
/// 标题为空的历史项视为失效稿件：先按 aid 尝试 BiliPlus 档案恢复，
/// 卡片显示恢复标题 / 封面与状态角标；点击弹「不可见详情」而非进入详情页。
class _HistoryCard extends StatefulWidget {
  const _HistoryCard({required this.item, required this.onDelete, this.onTap});

  final HistoryItem item;
  final VoidCallback onDelete;
  final VoidCallback? onTap;

  @override
  State<_HistoryCard> createState() => _HistoryCardState();
}

class _HistoryCardState extends State<_HistoryCard> {
  HistoryRecoveryInfo? _recovery;
  bool _recovering = false;

  bool get _titleMissing => widget.item.isUnavailable;

  @override
  void initState() {
    super.initState();
    _recovery = HistoryRecoveryService.cached(widget.item.history.oid);
    _maybeRecover();
  }

  @override
  void didUpdateWidget(covariant _HistoryCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.item.history.oid != widget.item.history.oid) {
      _recovery = HistoryRecoveryService.cached(widget.item.history.oid);
      _recovering = false;
      _maybeRecover();
    }
  }

  void _maybeRecover() {
    if (!_titleMissing || Pref.demoMode || _recovery != null) return;
    _recovering = true;
    HistoryRecoveryService.lookup(widget.item).then((info) {
      if (!mounted) return;
      setState(() {
        _recovery = info;
        _recovering = false;
      });
    });
  }

  String _unavailableBadge(String? reason) {
    if (reason == null || reason.isEmpty) return '已失效';
    if (reason.contains('仅作者')) return '仅作者可见';
    if (reason.contains('删除')) return '已删除';
    if (reason.contains('下架')) return '已下架';
    if (reason.contains('审核')) return '审核中';
    if (reason.contains('无权')) return '无权访问';
    return '已失效';
  }

  @override
  Widget build(BuildContext context) {
    final item = widget.item;
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    const shapes = AppShapes.miuix;
    final radius = shapes.medium;
    final duration = item.duration ?? 0;
    final progress = item.progress ?? 0;
    final bvid = item.history.bvid;
    final authorName = item.authorName ?? '';
    final authorMid = item.authorMid ?? 0;

    final recovery = _recovery;
    final unavailable = _titleMissing && !(recovery?.accessible ?? false);
    final recoveredTitle = recovery?.title?.isNotEmpty == true
        ? recovery!.title!
        : null;
    final effectiveTitle = unavailable
        ? (recoveredTitle ?? '稿件不可见')
        : (_titleMissing ? (recoveredTitle ?? '') : (item.title ?? ''));
    final effectiveCover = item.coverUrl ?? recovery?.cover;

    // 类型角标：失效状态优先，其次已收藏 / 服务端 badge（如「番剧」「直播」）。
    final badgeText = unavailable
        ? (_recovering ? '恢复中…' : _unavailableBadge(recovery?.reason))
        : item.isFav == 1
            ? '已收藏'
            : (item.badge?.isNotEmpty == true ? item.badge : null);

    double progressFraction = 0.0;
    if (progress > 0 && duration > 0) {
      progressFraction = (progress / duration).clamp(0.0, 1.0);
    } else if (progress == -1) {
      progressFraction = 1.0;
    }

    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: widget.onTap,
        borderRadius: BorderRadius.all(radius),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.all(8),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  // 封面与进度
                  ClipRRect(
                    borderRadius: BorderRadius.all(radius),
                    child: SizedBox(
                      width: 140,
                      height: 140 * 9 / 16,
                      child: Stack(
                        children: [
                          Positioned.fill(
                            child: NetworkImgLayer(
                              src: effectiveCover,
                              width: 140,
                              height: 140 * 9 / 16,
                              borderRadius: BorderRadius.all(radius),
                              heroTag: !unavailable &&
                                      bvid != null &&
                                      bvid.isNotEmpty
                                  ? 'history_$bvid'
                                  : null,
                            ),
                          ),
                          if (badgeText != null)
                            Positioned(
                              left: 4,
                              top: 4,
                              child: PBadge(
                                text: badgeText,
                                type: unavailable
                                    ? PBadgeType.badge
                                    : item.isFav == 1
                                        ? PBadgeType.status
                                        : PBadgeType.primary,
                              ),
                            ),
                          if (duration > 0 || Pref.demoMode)
                            Positioned(
                              right: 4,
                              bottom: 4,
                              child: PBadge(
                                text: DurationUtils.formatDuration(
                                  Pref.demoMode
                                      ? DemoOverrides.durationSeconds(
                                          'demo.hist.${bvid ?? ''}',
                                        )
                                      : duration,
                                ),
                                type: PBadgeType.duration,
                              ),
                            ),
                          // B7 反馈轮#2：进度条已移出封面（改置于卡片下边框上方）。
                        ],
                      ),
                    ),
                  ),
                  const SizedBox(width: 10),
                  // 右侧描述（统一信息列：标题 → UP/时间 → 进度/动作）
                  Expanded(
                    child: VideoCardInfoColumn(
                      title: effectiveTitle,
                      ownerName: authorName,
                      demo: Pref.demoMode,
                      titleColor: unavailable ? cs.onSurfaceVariant : null,
                      titleDecoration: unavailable && recoveredTitle != null
                          ? TextDecoration.lineThrough
                          : null,
                      timeText:
                          Pref.demoMode ? '' : VideoCardInfoText.playedAt(item.viewAt),
                      progressText: Pref.demoMode
                          ? ''
                          : VideoCardInfoText.progress(
                              item.progress,
                              item.duration,
                            ),
                      onOwnerTap: authorMid > 0
                          ? () {
                              Navigator.push(
                                context,
                                AppRoute(
                                  builder: (_) => MemberSpacePage(mid: authorMid),
                                ),
                              );
                            }
                          : null,
                      // B7 反馈轮#2：改紧凑按压原语（24×24 命中盒），
                      // 与右/下边框保留安全空间，杜绝溢出导致不可点。
                      trailing: MiuixPressable(
                        borderRadius: BorderRadius.circular(6),
                        onPressed: widget.onDelete,
                        child: AppTooltip(
                          message: '删除此记录',
                          child: Padding(
                            padding: const EdgeInsets.fromLTRB(6, 5, 4, 5),
                            child: AppIcon(
                              AppIcons.clear(),
                              size: 14,
                              color: cs.onSurfaceVariant,
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            // 进度条：移出封面，置于卡片下边框上方（增强视觉样式）。
            if (progressFraction > 0)
              Padding(
                padding: const EdgeInsets.fromLTRB(8, 0, 8, 8),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(2.5),
                  child: AppLinearProgressIndicator(
                    value: progressFraction,
                    minHeight: 4,
                    backgroundColor: cs.primary.withValues(alpha: 0.16),
                    color: cs.primary,
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }
}
