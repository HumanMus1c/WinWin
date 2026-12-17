import 'package:teak_ui/teak_ui.dart'
    show
        MiuixCard,
        MiuixCardColors,
        MiuixCardDefaults,
        MiuixPressFeedbackType,
        MiuixPressable,
        MiuixSquircleBorder,
        MiuixTextButton;
import 'package:flutter/widgets.dart';

import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/list_load_footer.dart';
import 'package:winwin/common/widgets/miuix_context_menu.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/msg.dart';
import 'package:winwin/pages/whisper/msg_feed/msg_feed_page.dart'
    show MsgFeedAvatar, MsgFeedEmptyView, msgFeedTime;
import 'package:winwin/pages/whisper/session/chat_detail_page.dart';
import 'package:winwin/pages/whisper/session/message_preview_parser.dart';
import 'package:winwin/pages/whisper/session/session_account_resolver.dart';
import 'package:winwin/pages/whisper/session/session_more_menu_button.dart';
import 'package:winwin/pages/whisper/session/session_pagination_policy.dart';
import 'package:winwin/pages/whisper/session/session_read_state.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/load_more_gate.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tab_view.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/theme/app_typography.dart';

/// 会话列表区（消息页内嵌）。
///
/// **仅承载列表**：顶部「分类栏」（筛选 chips）已上移到消息页的**浮动毛玻璃合并栏**
/// （[SessionFilterBar]），筛选类型经 [sessionType] 由宿主页下传；本部件不再持有
/// 筛选状态，[sessionType] 变化时自动重载。列表顶部按 [topInset] 避让合并栏。
class SessionListSection extends StatefulWidget {
  const SessionListSection({
    super.key,
    this.onRefreshUnread,
    this.sessionType = 4,
    this.topInset = 0,
  });

  final VoidCallback? onRefreshUnread;

  /// 当前筛选类型（服务端 `session_type`；[kSpecialSessionFilterType] = 特别关注）。
  final int sessionType;

  /// 滚动内容顶部避让高度（宿主页浮动合并栏的高度），使会话行不被合并栏遮住，
  /// 同时内容可从合并栏**后方穿过** → 合并栏毛玻璃可见。
  final double topInset;

  @override
  State<SessionListSection> createState() => SessionListSectionState();
}

class SessionListSectionState extends State<SessionListSection> {
  final List<Map<String, dynamic>> _sessions = [];

  /// 特别关注筛选模式下维护的完整合并列表（仅显示其中特别关注会话）。
  final List<Map<String, dynamic>> _mergedAll = [];
  Set<int>? _specialMids;
  int _endTs = 0;
  bool _hasMore = true;
  bool _loading = true;
  String? _error;
  bool _isLoadingMore = false;

  /// 在途请求世代号：下拉刷新会**抢占**在途补批，旧请求返回后按世代号丢弃
  /// （否则「补批在途时刷新」会被 `_isLoadingMore` 拦截，刷新静默无效）。
  int _requestId = 0;

  /// 服务端「全部」分类的单批上限（实测值，见 [_serverSupportsCursor]）。
  static const int _allSessionFetchSize =
      SessionPaginationPolicy.allSessionFetchSize;

  bool get _isSpecialMode =>
      widget.sessionType == kSpecialSessionFilterType;

  /// 当前分类是否支持服务端游标分页。
  ///
  /// `session_type=4`（全部；特别关注也走同一接口）**不支持游标翻页**：
  /// 2026-11-01 实测 `end_ts`（微秒-1 / 微秒 / 毫秒 / 秒四种口径）与 `pn=2`
  /// 全部被服务端忽略，任何游标都从最新开始返回同一段（第二批 11/11 重复）；
  /// 且单批上限恒为 100（size=200/300/500 均只回 100）。该分类只能
  /// 「一次取满 100 条 + 判定没有更多」——继续带游标请求只会拿到重复页，
  /// 三轮重试后 `hasMore=false`，表现为滚到底不再出现新会话。
  /// 其余分类（私信/关注/未关注/陌生人/粉丝团/拦截/系统）游标分页正常
  /// （实测第二批 overlap=0）。
  bool get _serverSupportsCursor =>
      SessionPaginationPolicy.supportsCursorPaging(
        specialMode: _isSpecialMode,
        sessionType: widget.sessionType,
      );

  /// 演示模式：本地追加的会话行数（滚动每次仅 +1 行）。
  int _demoExtra = 0;

  /// 演示模式：上次追加行的滚动位置（需继续滚动约半屏后才再追加）。
  double _demoLastAppendAt = double.negativeInfinity;

  final ScrollController _scrollCtrl = AppScrollController();

  /// 滚动补货门闩：跨过「距底 1 屏」只触发一次。
  final LoadMoreGate _loadGate = LoadMoreGate();

  @override
  void initState() {
    super.initState();
    AccountService().addListener(_onAccountChanged);
    Pref.demoModeNotifier.addListener(_onDemoChanged);
    SessionReadState.instance.addListener(_onSessionRead);
    _scrollCtrl.addListener(_onDemoScroll);
    _scrollCtrl.addListener(_onScrollLoad);
    _load();
  }

  /// 滚动补货：替代原「列表末尾构造时触发」的写法。
  void _onScrollLoad() {
    if (Pref.demoMode) return;
    if (!_hasMore || _isLoadingMore || _loading) return;
    if (!_scrollCtrl.hasClients || !_scrollCtrl.position.hasContentDimensions) {
      return;
    }
    if (!_loadGate.shouldTrigger(_scrollCtrl.position)) return;
    _load();
  }

  /// 首屏内容不足一屏时继续补货（此前由末尾加载项的 post-frame 触发）。
  void _checkAutoLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_hasMore || _isLoadingMore || _loading) return;
      if (_scrollCtrl.hasClients &&
          _scrollCtrl.position.hasContentDimensions &&
          _loadGate.shouldTrigger(_scrollCtrl.position)) {
        _load();
      }
    });
  }

  @override
  void didUpdateWidget(covariant SessionListSection oldWidget) {
    super.didUpdateWidget(oldWidget);
    // 顶部「分类栏」切换筛选类型（宿主页下传）→ 重载该类型会话。
    if (oldWidget.sessionType != widget.sessionType) {
      _load(refresh: true);
    }
  }

  @override
  void dispose() {
    SessionReadState.instance.removeListener(_onSessionRead);
    _scrollCtrl.removeListener(_onScrollLoad);
    _scrollCtrl.removeListener(_onDemoScroll);
    _scrollCtrl.dispose();
    Pref.demoModeNotifier.removeListener(_onDemoChanged);
    AccountService().removeListener(_onAccountChanged);
    super.dispose();
  }

  /// 聊天页已读进度变化后，同步各保活分类列表里该会话的未读气泡。
  void _onSessionRead() {
    if (!mounted) return;
    var changed = false;
    for (final session in _mergedAll) {
      if (_applyReadState(session)) changed = true;
    }
    // 普通分类的 _sessions 与 _mergedAll 共享 Map 引用，此处兜底遍历，
    // 防后续实现改成深拷贝后漏清。
    for (final session in _sessions) {
      if (_applyReadState(session)) changed = true;
    }
    if (changed) setState(() {});
  }

  /// 会话被最近一次已读进度覆盖时同步未读气泡与 ack_seqno。
  bool _applyReadState(Map<String, dynamic> session) {
    return SessionReadState.instance.applyTo(session);
  }

  void _onDemoChanged() {
    if (!mounted) return;
    setState(() {});
    if (!Pref.demoMode && _sessions.isEmpty) {
      _load(refresh: true);
    }
  }

  /// 演示模式滚动追加：到达底部且再滚动约半屏后，追加"一行"（一个会话项）。
  void _onDemoScroll() {
    if (!Pref.demoMode) return;
    if (!_scrollCtrl.hasClients || !_scrollCtrl.position.hasContentDimensions) {
      return;
    }
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 80 &&
        pos.pixels > _demoLastAppendAt + pos.viewportDimension * 0.5) {
      _demoLastAppendAt = pos.pixels;
      setState(() => _demoExtra += 1);
    }
  }

  /// 演示模式：初始仅填充当前视口所需的会话行数（+ 滚动追加数）。
  int _demoVisibleRows(BuildContext context) {
    final rowsFit = ((MediaQuery.sizeOf(context).height - 260) / 76)
        .ceil()
        .clamp(4, 20);
    return rowsFit + _demoExtra;
  }

  void _onAccountChanged() {
    if (!mounted) return;
    if (AccountService().isLogin) {
      _load(refresh: true);
    } else {
      setState(() {
        _sessions.clear();
        _mergedAll.clear();
        _specialMids = null;
        _endTs = 0;
        _hasMore = true;
        _loading = false;
        _isLoadingMore = false;
        _error = null;
      });
    }
  }

  Future<void> reload() => _load(refresh: true);

  Future<void> _load({bool refresh = false, int dupRetry = 0}) async {
    // 演示模式：不拉取云端会话（滚动追加在 _onDemoScroll 中本地处理）。
    if (Pref.demoMode) {
      _loading = false;
      return;
    }
    // 启动时本页可能先于 bootstrap 完成前构建（main 不阻塞 runApp），
    // 须先等 Dio 初始化，否则 Request.dio LateInitializationError 导致白屏。
    await ensureBootstrap();
    if (!mounted) return;
    if (!AccountService().isLogin) {
      setState(() {
        _loading = false;
        _isLoadingMore = false;
        _sessions.clear();
        _mergedAll.clear();
        _error = null;
      });
      return;
    }
    if (refresh) {
      _loadGate.reset();
      _endTs = 0;
      _hasMore = true;
      // B7 反馈轮#2：刷新期间保留现有列表（不再清空置 _loading —— 消除与
      // Miuix 下拉指示器同屏的居中加载环）；成功路径（merged.sessions）
      // 仍整体替换列表内容。
    } else if (!_hasMore || _isLoadingMore) {
      return;
    }
    // 刷新优先：世代号递增后，在途补批的结果按世代号丢弃，刷新照常发出。
    final requestId = ++_requestId;
    _isLoadingMore = true;
    final requestedEndTs = _endTs;
    try {
      // 特别关注筛选依赖分组 mid 全集，先拉取（进程内缓存）。
      if (_isSpecialMode && _specialMids == null) {
        _specialMids = await SessionAccountResolver.fetchSpecialMids() ?? {};
        if (!mounted || requestId != _requestId) return;
      }
      // 视口预算：冷启动首批最多 2 屏、滚动补批最多 1 屏，避免一次拉回
      // 远超一屏的会话；置顶重复页由 SessionPaginationPolicy 兜底。
      // 「全部」分类例外：服务端不认游标且单批上限 100，只能一次取满
      // （见 [_serverSupportsCursor]），否则滚到底永远拿不到新会话。
      final pageSize = _serverSupportsCursor
          ? ViewportLoadBudget.capRequestItems(
              fallback: 100,
              visibleItems: ViewportLoadBudget.visibleRows(
                viewportExtent: ViewportLoadBudget.viewportExtentOf(
                  _scrollCtrl,
                  reservedHeight: 150,
                ),
                rowExtent: 72,
              ),
              firstPage: refresh || _endTs == 0,
            )
          : _allSessionFetchSize;
      final res = await MsgHttp.sessionList(
        sessionType: _isSpecialMode ? 4 : widget.sessionType,
        size: pageSize,
        endTs: requestedEndTs > 0 ? requestedEndTs : null,
      );
      if (!mounted || requestId != _requestId) return;
      switch (res) {
        case Success(:final response):
          final incoming =
              (response['session_list'] as List?)
                  ?.map((e) => (e as Map).cast<String, dynamic>())
                  .toList() ??
              const [];
          // mergePage：置顶优先排序 + 按会话键去重 + 严格递减游标。
          // 「全部」分类服务端不认游标（`has_more` 恒为 1 但翻不动），
          // 必须按「没有更多」处理，避免整页重复的无效重试。
          final merged = SessionPaginationPolicy.mergePage(
            existing: refresh ? const [] : _mergedAll,
            incoming: incoming,
            responseHasMore:
                _serverSupportsCursor && response['has_more'] == 1,
            requestedEndTs: requestedEndTs,
            canRetryDuplicatePage: dupRetry < 3,
          );
          // 与已读回执并发时服务端可能仍返回旧未读：以最近一次已读事件为准，
          // 避免刚清掉的气泡被在途刷新结果覆盖回来。
          for (final session in merged.sessions) {
            _applyReadState(session);
          }
          setState(() {
            _loading = false;
            _error = null;
            _mergedAll
              ..clear()
              ..addAll(merged.sessions);
            _sessions
              ..clear()
              ..addAll(
                _isSpecialMode
                    ? _mergedAll.where(_isSpecialSession)
                    : merged.sessions,
              );
            _hasMore = merged.hasMore;
            _endTs = merged.nextEndTs;
          });
          _checkAutoLoad();
          // 整页重复时用更早的游标自动重试（对齐 BiliPai 分页策略）。
          if (merged.shouldRetry) {
            _load(dupRetry: dupRetry + 1);
            return;
          }
          // 加载成功后通知父组件清零私信未读角标
          if (refresh && merged.newCount > 0) {
            widget.onRefreshUnread?.call();
          }
          // 异步补全会话用户信息（get_sessions 通常不带 account_info）
          final filled = await SessionAccountResolver.fillSessionAccounts(
            merged.sessions,
          );
          final specialUpdated = await SessionAccountResolver
              .fillSpecialFollows(merged.sessions);
          if (mounted &&
              requestId == _requestId &&
              (filled || specialUpdated)) {
            setState(() {});
          }
        case Error(:final errMsg):
          setState(() {
            _loading = false;
            _error = errMsg ?? '加载失败';
          });
        case Loading():
          break;
      }
    } catch (_) {
      // 网络/解析异常不能让 `_isLoadingMore` 永久卡 true（否则此后刷新与
      // 补批全部失效，只能退出页面重进）。
      if (mounted && requestId == _requestId) {
        setState(() {
          _loading = false;
          _error = '加载失败';
        });
      }
    } finally {
      // 只有当前世代才复位：被刷新抢占的旧请求不能清掉新请求的标志。
      if (requestId == _requestId) _isLoadingMore = false;
    }
  }

  bool _isSpecialSession(Map<String, dynamic> s) {
    final talkerId = (s['talker_id'] as num?)?.toInt() ?? 0;
    return talkerId > 0 && (_specialMids?.contains(talkerId) ?? false);
  }

  // 回调处理方法 - 避免闭包创建
  void _handleToggleTop(int index) => _toggleTop(_sessions[index]);
  void _handleToggleDnd(int index) => _toggleDnd(_sessions[index]);
  void _handleRemove(int index) => _removeSession(_sessions[index], index);

  Future<void> _toggleTop(Map<String, dynamic> session) async {
    final talkerId = session['talker_id'];
    final isPinned = (session['top_ts'] as num?)?.toInt() ?? 0;
    final res = await MsgHttp.setTop(
      talkerId: talkerId,
      opType: isPinned > 0 ? 1 : 0,
    );
    if (!mounted) return;
    if (res.isSuccess) {
      setState(() {
        session['top_ts'] = isPinned > 0 ? 0 : _nowMicros();
      });
      _load(refresh: true);
    } else {
      _toast(res);
    }
  }

  Future<void> _toggleDnd(Map<String, dynamic> session) async {
    final talkerId = session['talker_id'];
    final isDnd = (session['is_dnd'] as num?)?.toInt() ?? 0;
    final res = await MsgHttp.setMsgDnd(
      uid: Accounts.main.mid,
      setting: isDnd == 1 ? 0 : 1,
      dndUid: talkerId,
    );
    if (!mounted) return;
    if (res.isSuccess) {
      setState(() => session['is_dnd'] = isDnd == 1 ? 0 : 1);
    } else {
      _toast(res);
    }
  }

  Future<void> _removeSession(Map<String, dynamic> session, int index) async {
    final res = await MsgHttp.removeMsg(session['talker_id']);
    if (!mounted) return;
    if (res.isSuccess) {
      setState(() => _sessions.removeAt(index));
      showToast(context, '已删除会话', duration: const Duration(seconds: 1));
    } else {
      _toast(res);
    }
  }

  void _toast(LoadingState res) {
    final msg = res is Error ? (res.errMsg ?? '操作失败') : '操作失败';
    showToast(context, msg);
  }

  static int _nowMicros() => DateTime.now().microsecondsSinceEpoch;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    // 仅会话列表；顶部「分类栏」已上移到宿主页的浮动合并栏（[SessionFilterBar]）。
    // 顶部按 [SessionListSection.topInset] 避让合并栏，使会话行不被遮住，且内容可
    // 从合并栏**后方穿过**（合并栏毛玻璃因此可见）。
    return CustomScrollView(
      controller: _scrollCtrl,
      // AlwaysScrollable：列表不满一屏时仍可下拉刷新。
      // Clamping 包裹：MiuixPullToRefresh 靠 OverscrollNotification 驱动
      // （裸 AlwaysScrollable 无边界条件、不产生过卷通知 → 下拉无响应）。
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      slivers: [
        // 顶部避让：宿主页浮动合并栏的高度（会话行不被遮住，且内容从其后方穿过）。
        if (widget.topInset > 0)
          SliverToBoxAdapter(child: SizedBox(height: widget.topInset)),
        // 会话列表
        if (Pref.demoMode)
          SliverList(
            delegate: SliverChildBuilderDelegate(
              (context, index) => _SessionTile(
                session: const {'talker_id': 0, 'session_type': 1},
                index: index,
                onToggleTop: _handleToggleTop,
                onToggleDnd: _handleToggleDnd,
                onRemove: _handleRemove,
              ),
              childCount: _demoVisibleRows(context),
            ),
          )
        else if (_loading && _sessions.isEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.all(Style.xxl),
              child: Center(child: AppProgressIndicator(color: biliPink)),
            ),
          )
        else if (_error != null && _sessions.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(Style.xxl),
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _error!,
                      style: TextStyle(color: tokens.colors.error),
                    ),
                    const SizedBox(height: Style.sm),
                    MiuixTextButton('重试', onPressed: () => _load(refresh: true)),
                  ],
                ),
              ),
            ),
          )
        else if (_sessions.isEmpty && !_hasMore)
          const SliverToBoxAdapter(child: MsgFeedEmptyView())
        else
          SliverList(
            delegate: SliverChildBuilderDelegate((context, index) {
              if (index == _sessions.length) {
                // 恒高槽位：加载 / 没有更多 / 空白 切换不改变内容总长。
                return ListLoadFooter(
                  loading: _isLoadingMore,
                  hasMore: _hasMore,
                );
              }
              return _SessionTile(
                session: _sessions[index],
                index: index,
                onToggleTop: _handleToggleTop,
                onToggleDnd: _handleToggleDnd,
                onRemove: _handleRemove,
              );
            }, childCount: _sessions.length + 1),
          ),
      ],
    );
  }
}

/// 特别关注筛选类的客户端标记（非服务端 session_type）。
const kSpecialSessionFilterType = -10;

/// 会话分类项（顺序即分类栏顺序）。
class SessionFilterCategory {
  const SessionFilterCategory(this.label, this.type);

  final String label;
  final int type;
}

/// 会话分类（顺序即分类栏顺序）。
///
/// 公开给宿主页用：左右滑动切换分类时需按 [type] ↔ 索引换算
/// （见 [SessionFilterBar] 与消息页的 [AppTabPager] 接线）。
const kSessionFilterCategories = <SessionFilterCategory>[
  SessionFilterCategory('全部', 4),
  SessionFilterCategory('特别关注', kSpecialSessionFilterType),
  SessionFilterCategory('关注', 9),
  SessionFilterCategory('未关注', 2),
  SessionFilterCategory('陌生人', 8),
  SessionFilterCategory('粉丝团', 3),
  SessionFilterCategory('拦截', 5),
  SessionFilterCategory('系统', 7),
];

/// 会话分类栏（筛选 chips）。
///
/// 由宿主页（消息页）的**浮动毛玻璃合并栏**承载，故本身不持有筛选状态：
/// 选中项经 [selectedType] 传入、点击经 [onSelected] 回传（状态由宿主页持有，
/// 并经 [SessionListSection.sessionType] 下传列表区）。
class SessionFilterBar extends StatelessWidget {
  const SessionFilterBar({
    super.key,
    required this.selectedType,
    required this.onSelected,
  });

  final int selectedType;
  final ValueChanged<int> onSelected;

  @override
  Widget build(BuildContext context) {
    final selected =
        kSessionFilterCategories.indexWhere((c) => c.type == selectedType);
    return Align(
      // 胶囊容器随标签收缩，统一左对齐落位。
      alignment: AlignmentDirectional.centerStart,
      child: Padding(
        // 与合并栏内互动入口行的水平内距同源（Style.md），两行左缘对齐。
        padding: const EdgeInsets.symmetric(horizontal: Style.md),
        child: AppTabStrip(
          tabs: [for (final c in kSessionFilterCategories) c.label],
          selectedIndex: selected < 0 ? 0 : selected,
          onSelected: (index) =>
              onSelected(kSessionFilterCategories[index].type),
          // 分类条已并入宿主合并栏：不再自绘悬浮容器（无独立描边与投影），
          // 整块面板只有一层轮廓/一层阴影。
          railHeight: 34,
          wideHeight: 34,
          surface: false,
        ),
      ),
    );
  }
}

/// 会话列表项。
class _SessionTile extends StatelessWidget {
  const _SessionTile({
    required this.session,
    required this.index,
    required this.onToggleTop,
    required this.onToggleDnd,
    required this.onRemove,
  });

  final Map<String, dynamic> session;
  final int index;
  final void Function(int) onToggleTop;
  final void Function(int) onToggleDnd;
  final void Function(int) onRemove;

  Map? get _lastMsg => session['last_msg'] as Map?;

  String get _name => SessionAccountResolver.displayName(session);

  String get _avatar => SessionAccountResolver.displayAvatar(session);

  bool get _isPinned => ((session['top_ts'] as num?)?.toInt() ?? 0) > 0;

  bool get _isDnd => (session['is_dnd'] as num?)?.toInt() == 1;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final unread = (session['unread_count'] as num?)?.toInt() ?? 0;
    final isPinned = _isPinned;
    final isDnd = _isDnd;
    final isSpecial = SessionAccountResolver.isSpecialFollow(session);
    final msgType = (_lastMsg?['msg_type'] as num?)?.toInt() ?? 1;
    final content = _lastMsg?['content']?.toString();
    final ts = (_lastMsg?['timestamp'] as num?)?.toInt();

    // 会话行 = **圆角长条 MiuixCard**（与会话列表外的历史/收藏列表卡片同源）。
    // 此前用无背景的 `MiuixBasicComponent`（透明行，靠 12px 内距分隔），观感是
    // 无缝列表；改为卡片后：左右 12px 出血边距 + 卡间纵向 4px 外距（视觉 8px），
    // 内容内距 12×8，squircle 圆角走库默认 [MiuixCardDefaults.cornerRadius]。
    //
    // 悬停/按压反馈包裹**整张卡片**（而非卡内内容）：`MiuixPressable` 在
    // `MiuixCard` **外侧**，遮罩铺满卡面全宽全高、sink 缩放的是卡片本体；
    // 此前反向嵌套（Pressable 在 Card 内）时反馈只落在 12×8 内距里的子容器上，
    // 卡底与出血区不响应 hover/press（2026-11-02 CVO 反馈）。
    return Padding(
      padding: const EdgeInsets.symmetric(
        horizontal: Style.md,
        vertical: Style.xs,
      ),
      child: GestureDetector(
        onSecondaryTapUp: (details) =>
            _openMoreMenu(context, details.globalPosition),
        child: MiuixPressable(
          onPressed: () => showChatDetailPage(
            context,
            talkerId: (session['talker_id'] as num?)?.toInt() ?? 0,
            sessionType: (session['session_type'] as num?)?.toInt() ?? 1,
            // 头像/昵称下传聊天页顶栏（复用列表已解析好的同一份数据）。
            peerName: _name,
            peerAvatar: _avatar,
            // 未读上下文：聊天页据此定位首条未读并实时回传剩余未读数。
            unreadCount: (session['unread_count'] as num?)?.toInt() ?? 0,
            ackSeqno: (session['ack_seqno'] as num?)?.toInt() ?? 0,
            maxSeqno: (session['max_seqno'] as num?)?.toInt() ?? 0,
          ),
          // 整卡轻下沉微缩（项目既定点击反馈），替代整卡变暗/波纹。
          feedbackType: MiuixPressFeedbackType.sink,
          sinkAmount: 0.98,
          // 遮罩/裁剪形状与卡片同源（squircle 16，非圆弧），否则悬停遮罩
          // 会在卡片四角露出圆角矩形边缘。
          shape: const MiuixSquircleBorder(
            cornerRadius: MiuixCardDefaults.cornerRadius,
          ),
          child: MiuixCard(
            // HyperOS 白卡：显式取页面 `surface`，不依赖库默认容器色。
            colors: MiuixCardColors(
              color: cs.surface,
              contentColor: cs.onSurface,
            ),
            insideMargin: const EdgeInsets.symmetric(
              horizontal: Style.md,
              vertical: Style.sm,
            ),
            child: Row(
              children: [
                Stack(
                  clipBehavior: Clip.none,
                  children: [
                    MsgFeedAvatar(src: _avatar),
                    if (!Pref.demoMode && unread > 0)
                      Positioned(
                        right: -4,
                        top: -4,
                        child: Container(
                          constraints: const BoxConstraints(minWidth: 18),
                          padding: const EdgeInsets.symmetric(
                            horizontal: 4,
                            vertical: 1,
                          ),
                          decoration: BoxDecoration(
                            color: tokens.colors.error,
                            border: Border.all(
                              color: tokens.colors.background,
                              width: 1.5,
                            ),
                            borderRadius: BorderRadius.circular(100),
                          ),
                          child: Text(
                            unread > 99 ? '99+' : '$unread',
                            style: const TextStyle(
                              color: AppColors.white,
                              fontSize: AppFontSizes.labelSmall,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(width: Style.md),
                Expanded(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Flexible(
                            child: Pref.demoMode
                                ? const SkeletonLine(width: 120, height: 14)
                                : Text(
                                    _name,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: tokens.text.bodyLarge,
                                  ),
                          ),
                          if (isPinned) _flag(tokens, '置顶'),
                          if (isSpecial)
                            _flag(tokens, '特别关注', color: biliPink),
                          if (isDnd) _flag(tokens, '免打扰'),
                        ],
                      ),
                      const SizedBox(height: Style.xs),
                      (Pref.demoMode
                          ? const SkeletonLine(
                              width: double.infinity,
                              height: 12,
                            )
                          : Text(
                              MessagePreviewParser.parseSessionPreview(
                                content,
                                msgType,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: tokens.text.bodySmall?.copyWith(
                                color: tokens.colors.onSurfaceVariant,
                              ),
                            )),
                    ],
                  ),
                ),
                const SizedBox(width: Style.sm),
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (!Pref.demoMode && ts != null && ts > 0)
                      Text(
                        msgFeedTime(ts),
                        style: tokens.text.bodySmall?.copyWith(
                          color: tokens.colors.onSurfaceVariant,
                        ),
                      ),
                    SessionMoreMenuButton(
                      isPinned: isPinned,
                      isDnd: isDnd,
                      onToggleTop: () => onToggleTop(index),
                      onToggleDnd: () => onToggleDnd(index),
                      onReport: () => reportSession(
                        context,
                        talkerId: (session['talker_id'] as num?)?.toInt() ?? 0,
                        sessionType:
                            (session['session_type'] as num?)?.toInt() ?? 1,
                      ),
                      onRemove: () => _confirmRemove(context),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 右键弹出与三点按钮一致的「更多选项」菜单（删除走二次确认）。
  Future<void> _openMoreMenu(BuildContext context, Offset position) async {
    final selected = await showMiuixContextMenu(
      context: context,
      position: position,
      actions: buildSessionMenuActions(
        context: context,
        isPinned: _isPinned,
        isDnd: _isDnd,
        onToggleTop: () => onToggleTop(index),
        onToggleDnd: () => onToggleDnd(index),
        onReport: () => reportSession(
          context,
          talkerId: (session['talker_id'] as num?)?.toInt() ?? 0,
          sessionType: (session['session_type'] as num?)?.toInt() ?? 1,
        ),
        onRemove: () => _confirmRemove(context),
      ),
      title: '更多选项',
    );
    selected?.call();
  }

  Widget _flag(AppTokens tokens, String text, {Color? color}) {
    final c = color ?? tokens.colors.primary;
    return Container(
      margin: const EdgeInsets.only(left: 6),
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
      decoration: BoxDecoration(
        color: c.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(2),
      ),
      child: Text(text, style: TextStyle(fontSize: AppFontSizes.labelSmall, color: c)),
    );
  }

  Future<void> _confirmRemove(BuildContext context) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: const Text('删除会话'),
        content: const Text('会话会从列表中移除，但不会删除聊天记录。'),
        actions: [
          MiuixTextButton('取消', onPressed: () => Navigator.pop(ctx, false)),
          MiuixTextButton('删除', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok == true) onRemove(index);
  }
}
