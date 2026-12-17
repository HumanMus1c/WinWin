import 'dart:async';

import 'package:teak_ui/teak_ui.dart'
    show
        MiuixHorizontalDivider,
        MiuixIconButton,
        MiuixPressFeedbackType,
        MiuixPressable, MiuixTextButton, MiuixButton, MiuixSmallTopAppBar;
import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

import 'package:winwin/ui/components/app_tab_view.dart';
import 'package:winwin/common/widgets/app_scroll_bar.dart';
import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/common/skeleton/video_card_h.dart';
import 'package:winwin/common/widgets/comment/comment_action_pill.dart';
import 'package:winwin/common/widgets/comment/comment_input_bar.dart';
import 'package:winwin/common/widgets/comment/reply_content_view.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/sliver/video_header.dart';
import 'package:winwin/common/widgets/video_card/video_card_h.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/account/login_guard.dart';
import 'package:winwin/core/app_messenger.dart' as app_messenger;
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/log/sync_trace.dart';
import 'package:winwin/common/widgets/demo_editable.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/demo_player_chrome.dart';
import 'package:winwin/common/widgets/follow_cancel_menu.dart';
import 'package:winwin/core/demo/demo_overrides.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/follow.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/reply.dart';
import 'package:winwin/http/video.dart';
import 'package:winwin/core/shell/global_back_button.dart';
import 'package:winwin/main.dart';
import 'package:winwin/models/video/related_video.dart';
import 'package:winwin/models/video/reply_item.dart';
import 'package:winwin/models/video/video_detail.dart';
import 'package:winwin/models/video/play_info.dart';
import 'package:winwin/models/video/video_tag.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/search/search_result_page.dart';
import 'package:winwin/core/window/desktop_fullscreen.dart';
import 'package:winwin/pages/video/desktop_pip.dart';
import 'package:winwin/pages/video/mixins/video_interaction_mixin.dart';
import 'package:winwin/pages/video/player_controller.dart';
import 'package:winwin/pages/video/player_panel.dart';
import 'package:winwin/pages/video/send_danmaku_panel.dart';
import 'package:winwin/pages/video/video_action_row.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/ui/components/app_empty_state.dart';
import 'package:winwin/ui/components/immersive_title_bar.dart';
import 'package:winwin/utils/duration_utils.dart';
import 'package:winwin/utils/num_utils.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/ui/components/app_selectable_text.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/theme/app_typography.dart';

/// 详情页窄屏断点：窗口宽度低于该值时切换单列布局
/// （对标 BiliPai Tablet/Phone 按宽度分发）。
const double kDetailNarrowBreakpoint = 900;

/// 评论互动胶囊的字号口径 = 评论正文行高的 70%：
/// 主评论 14.5 × 1.55 × 0.7 ≈ 15.7；楼中楼 13.5 × 1.5 × 0.7 ≈ 14.2。
const double _kReplyActionFontSize = 14.5 * 1.55 * 0.7;
const double _kSubReplyActionFontSize = 13.5 * 1.5 * 0.7;

/// 左栏滚动条独立通道宽度：滚动条独占该宽度的右侧条带，不覆盖任何内容。
const double kDetailScrollBarLane = AppScrollBar.laneThickness + Style.xs;

/// 宽屏双栏之间的隔离带宽（左栏滚动条通道之外再留一段空白）。
const double kDetailColumnGutter = Style.sm;

/// 左栏内容（视频 / 弹幕条 / 信息卡片）的统一水平内边距：
/// 左与卡片基线一致，右为滚动条通道让位。
const EdgeInsets kDetailContentPadding = EdgeInsets.only(
  left: Style.safeSpace,
  right: kDetailScrollBarLane,
);

/// 视频详情页 — 桌面宽屏双栏布局（对标 BiliPai TabletVideoLayout）。
///
/// 左栏（flex 7）：播放器、弹幕发送栏、标题/数据/UP、简介、标签；
/// 右栏（flex 3）：评论 (N) / 相关推荐双 Tab。窄屏断点以下
/// 退化为单列（评论内联左栏，推荐追加尾部）。视觉沿用 BiliPai 的
/// iOS 风格（圆角卡片、safeSpace 边距、扁平无阴影）。
class VideoDetailPage extends StatefulWidget {
  const VideoDetailPage({
    super.key,
    required this.bvid,
    this.cover,
    this.heroTag,
  });

  final String bvid;
  final String? cover;
  final Object? heroTag;

  @override
  State<VideoDetailPage> createState() => _VideoDetailPageState();
}

/// 演示模式：评论条目 —— 文本灰色占位；点赞/点踩可切换、点赞数随机（双击可编辑）；
/// 互动按钮与正常模式一致（点赞、点踩、回复、展开 N 条回复）。
class _DemoReplyTile extends StatefulWidget {
  const _DemoReplyTile({required this.bvid, required this.seed});

  final String bvid;
  final int seed;

  @override
  State<_DemoReplyTile> createState() => _DemoReplyTileState();
}

class _DemoReplyTileState extends State<_DemoReplyTile> {
  bool _liked = false;
  bool _disliked = false;
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final outline = tokens.colors.onSurfaceVariant;
    final key = 'demo.reply.${widget.bvid}.${widget.seed}';
    final subCount = DemoOverrides.count('$key.sub', min: 0, max: 5);
    return Container(
      margin: const EdgeInsets.only(top: Style.sm),
      padding: const EdgeInsets.all(Style.md),
      decoration: BoxDecoration(
        color: tokens.colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonCircle(size: 38),
          const SizedBox(width: Style.md),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const SkeletonLine(width: 90, height: 13),
                    const Spacer(),
                    const SkeletonLine(width: 40, height: 11),
                  ],
                ),
                const SizedBox(height: Style.xs),
                const SkeletonLine(width: double.infinity, height: 12),
                const SizedBox(height: 6),
                const SkeletonLine(width: 200, height: 12),
                const SizedBox(height: Style.sm),
                Wrap(
                  spacing: Style.sm,
                  runSpacing: Style.xs,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    CommentActionPill(
                      icon: AppIcons.like(active: _liked),
                      labelWidget: DemoInlineEditNumber(
                        overrideKey: '$key.like',
                        value: DemoOverrides.count(
                          '$key.like',
                          min: 10,
                          max: 99999,
                        ),
                        builder: (context, v) => Text(
                          NumUtils.formatNum(v?.toInt()),
                          style: TextStyle(
                            fontSize: _kReplyActionFontSize,
                            color: _liked ? biliPink : outline,
                          ),
                        ),
                      ),
                      fontSize: _kReplyActionFontSize,
                      color: _liked ? biliPink : outline,
                      onPressed: () => setState(() {
                        _liked = !_liked;
                        if (_liked) _disliked = false;
                      }),
                    ),
                    CommentActionPill(
                      icon: AppIcons.dislike(active: _disliked),
                      fontSize: _kReplyActionFontSize,
                      color: _disliked ? biliPink : outline,
                      onPressed: () => setState(() {
                        _disliked = !_disliked;
                        if (_disliked) _liked = false;
                      }),
                    ),
                    CommentActionPill(
                      icon: AppIcons.reply(),
                      label: '回复',
                      fontSize: _kReplyActionFontSize,
                      color: outline,
                      onPressed: () {},
                    ),
                    if (subCount > 0)
                      CommentActionPill(
                        label: _expanded
                            ? '收起 $subCount条回复'
                            : '展开 $subCount条回复',
                        trailingIcon: _expanded
                            ? AppIcons.chevronUp()
                            : AppIcons.expandMore(),
                        fontSize: _kReplyActionFontSize,
                        color: tokens.colors.primary,
                        fontWeight: FontWeight.w500,
                        onPressed: () =>
                            setState(() => _expanded = !_expanded),
                      ),
                  ],
                ),
                if (_expanded) ...[
                  const SizedBox(height: Style.sm),
                  const Padding(
                    padding: EdgeInsets.only(left: 30),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLine(width: 70, height: 11),
                        SizedBox(height: 6),
                        SkeletonLine(width: double.infinity, height: 11),
                        SizedBox(height: 4),
                        SkeletonLine(width: 160, height: 11),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _VideoDetailPageState extends State<VideoDetailPage>
    with
        RouteAware,
        WindowListener,
        VideoInteractionMixin<VideoDetailPage> {
  final ScrollController scrollController = AppScrollController();

  /// 分P 切换条的横向滚动控制器（多分P稿件专用）。
  final ScrollController _pageScrollController = AppScrollController();

  /// 右栏评论区滚动控制器。
  ///
  /// 评论区列表此前没有 controller，走 SDK 默认 `ScrollPosition`：
  /// 滚轮仍是逐刻度 `forcePixels` 硬跳，所以只有左栏是平滑滚动。
  final ScrollController _commentScrollController = AppScrollController();

  /// 右栏「相关推荐」滚动控制器（同上，需显式平滑滚动）。
  final ScrollController _relatedScrollController = AppScrollController();

  /// 分P 切换进行中：阻止快速连点引发连续换源竞态。
  bool _pageSwitching = false;

  WinWinPlayerController? playerController;

  /// 播放器二级弹层可见性（章节面板 / 音量 / 菜单 / 设置对话框 / 截图预览）：
  /// 任一弹层打开期间锁定左栏滚动，防止滚轮/拖动把弹层背后的列表带走。
  bool _playerPopupLocked = false;

  LoadingState<VideoDetailData> _detailState = LoadingState.loading();
  LoadingState<List<RelatedVideoItem>> _relatedState = LoadingState.loading();

  /// 「显示在线人数」：当前视频实时在看人数展示串（null = 不显示）。
  String? _onlineTotal;

  final List<ReplyItemModel> _replies = [];
  String? _nextOffset;
  bool _replyEnd = false;
  bool _loadingReplies = false;
  bool _replyFailed = false;

  /// 评论排序模式（对标 BiliPai CommentSortHeader 最热/最新切换）：
  /// 3=最热（默认），2=最新。切换时清空列表重新加载。
  int _replyMode = 3;

  /// 服务端评论总数（评论接口 cursor.all_count）：优先于稿件 stat.reply，
  /// 与列表已加载条数无关。
  int? _replyTotal;

  /// 宽屏右栏 Tab 控制器（对标 BiliPai TabletSecondaryContent：
  /// 评论 (N) / 相关推荐 双 Tab）。窄屏单列布局不使用。
  late final AppTabController _rightTabCtrl;

  /// 楼中楼展开状态：key = 根评论 rpid，value = 二级回复列表。
  final Map<int, List<ReplyItemModel>> _subReplies = {};
  // 楼中楼为己方页码分页（key = 根评论 rpid，value = 待请求的页码），翻页走 `pn`。
  final Map<int, int> _subPage = {};
  final Map<int, bool> _subEnd = {};
  final Map<int, bool> _subLoading = {};

  /// 评论输入框。
  final TextEditingController _commentCtrl = TextEditingController();
  final FocusNode _commentFocus = FocusNode();
  bool _sendingComment = false;

  /// 回复目标（null=发表一级评论，否则为根评论 rpid + 被回复用户名）。
  int? _replyRoot;
  String? _replyHint;

  bool _fullscreen = false;
  bool _inAppFullscreen = false;

  /// 播放器面板跨布局分支的稳定身份。
  ///
  /// 全屏/最大化与普通布局是两棵不同的 body 子树，若每次切换都重建
  /// [PlayerPanel]，其内部的弹幕引擎（DanmakuScreen）会被销毁重建，画面上
  /// 已飞行的弹幕随之清空并从右侧重新排队。用 GlobalKey 让同一 Element/State
  /// 在两个分支间搬移，弹幕轨道、速度与 ticker 得以保持连续。
  final GlobalKey _playerPanelKey = GlobalKey(debugLabel: 'video_player_panel');

  @override
  int? get interactionAid => _detailState.dataOrNull?.aid;

  @override
  String get interactionBvid => widget.bvid;

  @override
  int? get interactionOwnerMid => _detailState.dataOrNull?.owner?.mid;

  @override
  Future<bool> requireLoginAndSync() => _requireLoginAndSync();

  @override
  void adjustStat(void Function(VideoStat stat) fn) => _adjustStat(fn);

  @override
  void showToast(String msg) => _toast(msg);

  /// 折叠自动暂停：本次是否由折叠触发暂停（展开时仅恢复该情形，不覆盖手动暂停）。
  bool _autoPausedByCollapse = false;

  /// 页面被新路由覆盖前的播放状态，用于返回时决定是否自动播放。
  bool _wasPlaying = false;

  /// 页面被覆盖前记录的播放位置，用于返回时恢复进度。
  Duration _savedPosition = Duration.zero;

  /// 稿件标签（对标 BiliPai videoTags，`/x/tag/archive/tags`）。
  List<VideoTag> _tags = const [];

  /// 打开到首帧的计时（排查「点击卡片进入播放页慢」）。
  final Stopwatch _openSw = Stopwatch()..start();

  @override
  void initState() {
    super.initState();
    _rightTabCtrl = AppTabController(length: 2);
    windowManager.addListener(this);
    initInteractionEventBus();
    AppLogger.w('DetailPage', 'open bvid=${widget.bvid}');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        AppLogger.w('DetailPage', 'first frame ${_openSw.elapsedMilliseconds}ms');
      }
    });
    _loadDetail();
    _loadRelated();
    _loadTags();
    // 演示模式切换时重建（播放器遮罩与分区骨架即时生效）。
    Pref.demoModeNotifier.addListener(_onDemoChanged);
  }

  void _onDemoChanged() {
    if (!mounted) return;
    if (Pref.demoMode) {
      // 进入演示：暂停播放（与正常模式数据隔离）。
      playerController?.pause();
    } else if (_detailState is Loading) {
      // 退出演示且尚未加载：恢复正常模式的云端加载。
      _loadDetail();
      _loadRelated();
      _loadTags();
    }
    setState(() {});
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic>) {
      routeObserver.subscribe(this, route);
    }
  }

  @override
  void dispose() {
    Pref.demoModeNotifier.removeListener(_onDemoChanged);
    SyncTrace.log('DetailPage', 'dispose enter');
    routeObserver.unsubscribe(this);
    // 沉浸标题条：回收本页推送的背景覆写（覆盖 pushReplacement 等未走 didPop 的路径）。
    WidgetsBinding.instance.addPostFrameCallback(
      (_) => clearTitleBarBackdrop(this),
    );
    windowManager.removeListener(this);
    _rightTabCtrl.dispose();
    // 退出时如果处于 PiP 模式，恢复窗口。
    DesktopPipController.instance.exitPip();
    if (_fullscreen) {
      DesktopFullscreen.exit();
    }
    SyncTrace.log('DetailPage', 'dispose before playerController.dispose');
    playerController?.completed.removeListener(_onPlaybackCompleted);
    playerController?.dispose();
    SyncTrace.log('DetailPage', 'dispose after playerController.dispose');
    scrollController.dispose();
    _pageScrollController.dispose();
    _commentScrollController.dispose();
    _relatedScrollController.dispose();
    _commentCtrl.dispose();
    _commentFocus.dispose();
    disposeInteractionEventBus();
    super.dispose();
    SyncTrace.log('DetailPage', 'dispose done');
  }

  /// 播放器折叠自动暂停（对标 BiliPai PlayerCollapseAutoPausePolicy）。
  ///
  /// 折叠到 pin 态（ratio≈1）且正在播放时自动暂停并置位 [_autoPausedByCollapse]；
  /// 展开回落（ratio<0.5）且本次确系折叠自动暂停时恢复播放并复位。
  /// 全屏态与手动暂停均不触发，避免覆盖用户意图。
  void _handleCollapseAutoPause(double r) {
    if (_fullscreen || _inAppFullscreen) return;
    if (Pref.demoMode) return;
    final ctrl = playerController;
    if (ctrl == null || !Pref.collapseAutoPause) return;
    if (r >= 0.98) {
      if (ctrl.playing.value) {
        ctrl.pause();
        _autoPausedByCollapse = true;
      }
    } else if (r < 0.5 && _autoPausedByCollapse) {
      ctrl.play();
      _autoPausedByCollapse = false;
    }
  }

  /// 「显示在线人数」：拉取实时在看人数（失败/为空则不显示）。
  Future<void> _loadOnlineTotal(int? aid, int? cid) async {
    if (aid == null || cid == null || cid <= 0) return;
    final res = await VideoHttp.onlineTotal(
      aid: aid,
      cid: cid,
      bvid: widget.bvid,
    );
    if (!mounted) return;
    if (res case Success(:final response)) {
      if (response != null) setState(() => _onlineTotal = response);
    }
  }

  // ─────────────────────────── RouteAware ───────────────────────────

  /// 新页面 push 到本页之上时：暂停共享播放器并移除本页的事件监听
  /// （参照 PiliPlus didPushNext: pause + removeStatusLister +
  /// removePositionListener）。这样新页面在共享 player 上切换 media 时，
  /// 旧 media 卸载产生的事件不会污染本页 controller 的状态。
  @override
  void didPushNext() {
    clearTitleBarBackdrop(this);
    final ctrl = playerController;
    if (ctrl != null) {
      _wasPlaying = ctrl.playing.value;
      _savedPosition = ctrl.position.value;
      // Phase 4.2：页面被覆盖时上报最终进度（best-effort，不阻塞）。
      ctrl.reportCurrentProgress();
      ctrl.pause();
      ctrl.detachListeners();
    }
  }

  @override
  void didPop() {
    clearTitleBarBackdrop(this);
  }

  /// 上一个页面 pop 回到本页时：重新挂载事件监听。
  /// 若播放器仍保持就绪态（未被其他页面释放或换源），直接复用现有已缓冲媒体与解码器，
  /// 彻底杜绝从作者空间等页面返回时的重新拉流与重复加载（对标 PiliPlus didPopNext）。
  @override
  void didPopNext() {
    _syncTitleBarBackdrop();
    final ctrl = playerController;
    if (ctrl != null) {
      ctrl.attachListeners();
      if (!ctrl.ready.value) {
        AppLogger.i(
          'VideoDetailPage',
          'didPopNext: re-init player from ${_savedPosition.inSeconds}s, autoplay=$_wasPlaying',
        );
        ctrl.load(start: _savedPosition, autoplay: _wasPlaying);
      } else {
        AppLogger.i(
          'VideoDetailPage',
          'didPopNext: resume existing player session, wasPlaying=$_wasPlaying, completed=${ctrl.completed.value}',
        );
        if (_wasPlaying && !ctrl.completed.value && !Pref.demoMode) {
          ctrl.play();
        }
      }
      // 重建弹幕：PlayerPanel 始终挂载，WinWinDanmaku 不会随路由重建，
      // 需显式触发 dm 重建 + 引擎 clear（参照 PiliPlus didPopNext 重建 PlDanmaku）。
      ctrl.reloadDanmaku();
      _wasPlaying = false;
      _savedPosition = Duration.zero;
    }
  }

  // ─────────────────────────── 沉浸标题条配色 ───────────────────────────

  /// 全屏/网页全屏时标题条转纯黑（与播放器底色一致）；其余沿用主题背景。
  void _syncTitleBarBackdrop() {
    if (_fullscreen || _inAppFullscreen) {
      pushTitleBarBackdrop(this, AppColors.black);
    } else {
      clearTitleBarBackdrop(this);
    }
  }

  // ─────────────────────────── WindowListener（Phase 4.6 自动 PiP）──

  /// 窗口失焦时，如果启用了 autoPiP 且正在播放，自动进入画中画。
  @override
  void onWindowBlur() {
    if (!autoPipEnabled) return;
    final ctrl = playerController;
    if (ctrl == null || !ctrl.playing.value) return;
    DesktopPipController.instance.enterPip();
  }

  @override
  void onWindowEnterFullScreen() {
    if (mounted && !_fullscreen) {
      setState(() => _fullscreen = true);
    }
  }

  @override
  void onWindowLeaveFullScreen() {
    if (mounted && _fullscreen) {
      setState(() => _fullscreen = false);
    }
  }

  /// 窗口最小化：按设置决定是否暂停。
  /// 「暂停时最小化」开启、「后台播放」关闭时暂停；否则保持播放（后台继续）。
  @override
  void onWindowMinimize() {
    final ctrl = playerController;
    if (ctrl == null) return;
    if (Pref.pauseOnMinimize || !Pref.enableBackgroundPlay) {
      ctrl.pause();
    }
  }

  /// 播放结束：若开启「自动退出全屏」且当前处于全屏，则退出全屏。
  void _onPlaybackCompleted() {
    if (!mounted) return;
    if (_fullscreen && Pref.autoExitFullscreen) {
      unawaited(_toggleFullscreen());
    }
  }

  // ─────────────────────────── 数据加载 ───────────────────────────

  Future<void> _loadDetail() async {
    // 演示模式：不拉取云端数据（与正常模式完全隔离）。
    if (Pref.demoMode) return;
    setState(() => _detailState = LoadingState.loading());
    final sw = Stopwatch()..start();
    final res = await VideoHttp.videoIntro(bvid: widget.bvid);
    AppLogger.w(
      'DetailPage',
      'videoIntro ${res is Success ? 'ok' : 'fail'} in ${sw.elapsedMilliseconds}ms',
    );
    if (!mounted) return;
    switch (res) {
      case Success(:final response):
        final pages = response.pages ?? const <VideoPage>[];
        final int? defaultCid = pages.isNotEmpty && pages.first.cid != null
            ? pages.first.cid
            : response.cid;
        // 分P 记忆（云端）：多P 稿件先查上次观看分P（last_play_cid），
        // 命中则直接从该分P起播，避免默认 P1 的进度上报覆盖云端记忆。
        PlayInfoModel? prefetched;
        var cid = defaultCid;
        if (cid != null && pages.length > 1 && Accounts.main.isLogin) {
          final resolved = await _resolveResumePage(cid, pages, response.aid);
          cid = resolved.cid;
          prefetched = resolved.info;
          if (!mounted) return;
        }
        if (cid != null) {
          final aid = response.aid;
          // 当前分P时长（秒），用于判定上次进度是否已接近播完。
          final detailDurSec =
              _pageDurationSec(pages, cid) ?? response.duration ?? 0;
          final ctrl = WinWinPlayerController(bvid: widget.bvid, cid: cid);
          ctrl.aid = aid;
          playerController = ctrl;
          // Phase 4.2 优化：playInfo（续播进度/字幕/章节）与播放器加载并行，
          // 不再串行等待 —— 首帧关键路径少一次 HTTP 往返。
          // 预检响应属于同分P时直接复用，省一次请求。
          unawaited(
            _applyPlayInfo(
              ctrl,
              cid,
              detailDurSec,
              aid: aid,
              prefetched: prefetched,
              pageCount: pages.length,
            ),
          );
          // 「视频结束自动退出全屏」监听（仅详情页单集；番剧连播不接）。
          ctrl.completed.addListener(_onPlaybackCompleted);
          // 挂「启动闸门」：续播点（playInfo）返回前不起播，杜绝先闪 0 位画面/声音。
          // 「自动播放」设置决定进入详情页是否自动起播（默认关）。
          ctrl.load(gateForResume: true, autoplay: Pref.autoPlayEnable);
          // 「自动进入全屏」：进入详情页后自动全屏播放（默认关）。
          if (Pref.autoEnterFullScreen && !_fullscreen) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              if (mounted && !_fullscreen) unawaited(_toggleFullscreen());
            });
          }
        }
        // 互动初始态（来自 req_user 或并发拉取云端 videoRelation 真实姿态）。
        hasLike = response.reqUser?.like ?? false;
        coinNum = response.reqUser?.coin ?? 0;
        hasFav = response.reqUser?.favorite ?? false;
        hasDislike = false;
        isFollowed = response.reqUser?.follow == 1;
        _loadWatchLaterStatus(response.aid);
        if (Accounts.main.isLogin) {
          unawaited(_syncVideoRelation(aid: response.aid));
        }
        if (response.owner?.mid != null) {
          unawaited(_checkFollowStatus(response.owner!.mid!));
        }
        setState(() => _detailState = Success(response));
        // 「显示在线人数」：开启时并发拉取实时在看人数。
        if (Pref.enableOnlineTotal) {
          unawaited(_loadOnlineTotal(response.aid, cid));
        }
        if (response.aid != null) {
          _loadReplies(oid: response.aid!);
        }
      case Error():
        setState(() => _detailState = res);
      case Loading():
        break;
    }
  }

  /// 当前分P时长（秒）；未匹配返回 null。
  static int? _pageDurationSec(List<VideoPage> pages, int cid) {
    for (final page in pages) {
      if (page.cid == cid) return page.duration;
    }
    return null;
  }

  /// 分P 记忆：查询云端上次观看分P（`/x/player/wbi/v2` 的 `last_play_cid`）。
  ///
  /// 命中其它分P时返回该分P 的 cid（其字幕/章节需按新 cid 另行拉取）；
  /// 与默认分P一致时直接复用本次 playInfo 响应，省一次请求。
  /// 预检最多等待 2 秒，失败/超时回退默认分P，避免弱网下卡住整页加载。
  Future<({int cid, PlayInfoModel? info})> _resolveResumePage(
    int defaultCid,
    List<VideoPage> pages,
    int? aid,
  ) async {
    try {
      final res = await VideoHttp.playInfo(
        aid: aid,
        bvid: widget.bvid,
        cid: defaultCid,
      ).timeout(const Duration(seconds: 2));
      if (res case Success(:final response)) {
        final lastCid = response.lastPlayCid;
        if (lastCid != null &&
            lastCid != defaultCid &&
            pages.any((p) => p.cid == lastCid)) {
          AppLogger.w(
            'DetailPage',
            'resume part from cloud: last_play_cid=$lastCid default=$defaultCid',
          );
          return (cid: lastCid, info: null);
        }
        return (cid: defaultCid, info: response);
      }
    } catch (e) {
      AppLogger.w('DetailPage', 'resolve resume part failed: $e');
    }
    return (cid: defaultCid, info: null);
  }

  /// 拉取 playInfo 并应用到控制器（与 ctrl.load 并行执行，Phase 4.2/4.4/4.5）。
  ///
  /// 提供：上次播放进度（last_play_time，经 [WinWinPlayerController.resumeTo]
  /// 恢复）、字幕列表、章节标记。失败静默，不阻断播放。
  ///
  /// [prefetched] 为调用方已取得的同分P 响应（分P 预检），避免重复请求。
  /// [pageCount] 用于判定 `last_play_time` 的归属：该字段绑定 `last_play_cid`，
  /// 多P 下只有在两者一致时才可把进度套到当前分P（单P 允许字段缺省的老口径）。
  Future<void> _applyPlayInfo(
    WinWinPlayerController ctrl,
    int cid,
    int detailDurSec, {
    int? aid,
    PlayInfoModel? prefetched,
    int pageCount = 1,
  }) async {
    try {
      final LoadingState<PlayInfoModel> infoRes;
      if (prefetched != null) {
        infoRes = Success(prefetched);
      } else {
        infoRes = await VideoHttp.playInfo(
          aid: aid,
          bvid: widget.bvid,
          cid: cid,
        );
      }
      if (!mounted || ctrl.disposed) return;
      if (infoRes case Success(:final response)) {
        // Phase 4.4：传入可用字幕列表，SubtitleController 自动按 AI 偏好选择。
        final subtitles = response.subtitle?.subtitles ?? const [];
        if (subtitles.isNotEmpty) {
          ctrl.setSubtitleList(subtitles);
        }
        // Phase 4.5：传入章节标记（view_points），供进度条渲染章节标记。
        final viewPoints = response.viewPoints;
        if (viewPoints.isNotEmpty) {
          ctrl.setViewPoints(viewPoints);
        }
        // `last_play_time` 绑定 `last_play_cid`：多P 下进度属于其它分P 时
        // 不得套用到当前 cid（否则 P1 会被定位到别的分P进度）；
        // 单P 不存在归属歧义，沿用原口径直接恢复。
        final lastCid = response.lastPlayCid;
        final progressBelongsToCid = pageCount <= 1 || lastCid == cid;
        // last_play_time 单位为毫秒（参照 PiliPlus
        // Duration(milliseconds: data.lastPlayTime)）；
        // 已接近播完（距结尾 ≤10s）时不续播，从头开始。
        if (!progressBelongsToCid) {
          ctrl.releaseStartupGate(reason: 'other-part-progress');
        } else if (response.lastPlayTime > 0) {
          final lastSec = response.lastPlayTime ~/ 1000;
          if (detailDurSec <= 0 || lastSec < detailDurSec - 10) {
            ctrl.resumeTo(Duration(milliseconds: response.lastPlayTime));
          } else {
            // 已接近播完：不续播——放闸从 0 起播（与既有行为一致）。
            ctrl.releaseStartupGate(reason: 'near-end');
          }
        } else {
          // 无续播点：放闸从 0 起播。
          ctrl.releaseStartupGate(reason: 'no-history');
        }
      } else if (infoRes case Error(:final errMsg)) {
        ctrl.releaseStartupGate(reason: 'info-error');
        AppLogger.w(
          'VideoDetailPage',
          '_applyPlayInfo failed: $errMsg (bvid=${widget.bvid}, cid=$cid)',
        );
      }
    } catch (e, s) {
      ctrl.releaseStartupGate(reason: 'info-exception');
      AppLogger.e(
        'VideoDetailPage',
        '_applyPlayInfo exception: $e (bvid=${widget.bvid}, cid=$cid)',
        error: e,
        stackTrace: s,
      );
    }
  }

  /// 切换分P（多分P稿件）。
  ///
  /// 采用「新建 controller → 释放旧 controller」的成熟换源路径：共享
  /// mdk.Player 单例按引用计数复用，不重建播放器；旧 controller 在
  /// dispose 内上报当前分P进度。新分P的续播点/字幕/章节按新 cid 走
  /// 与首次进入相同的 playInfo 流程。
  Future<void> _switchPage(int index) async {
    if (_pageSwitching) return;
    final data = _detailState.dataOrNull;
    final pages = data?.pages;
    if (data == null || pages == null || index < 0 || index >= pages.length) {
      return;
    }
    final page = pages[index];
    final newCid = page.cid;
    final old = playerController;
    if (newCid == null || newCid <= 0 || newCid == old?.cid) return;

    _pageSwitching = true;
    final aid = data.aid;
    try {
      // 新 controller 先构造：引用计数保持 ≥1，共享 player 不触发延迟销毁。
      final ctrl = WinWinPlayerController(bvid: widget.bvid, cid: newCid);
      ctrl.aid = aid;
      ctrl.completed.addListener(_onPlaybackCompleted);
      // 点选分P 属明确播放意图：解除「自动播放关闭」的封面兜底。
      ctrl.userPlayRequested.value = true;
      old?.completed.removeListener(_onPlaybackCompleted);
      old?.dispose();
      if (!mounted) {
        ctrl.dispose();
        return;
      }
      setState(() {
        playerController = ctrl;
        _onlineTotal = null;
      });
      unawaited(
        _applyPlayInfo(
          ctrl,
          newCid,
          page.duration ?? 0,
          aid: aid,
          pageCount: pages.length,
        ),
      );
      await ctrl.load(gateForResume: true, autoplay: true);
      if (!mounted) return;
      AppLogger.w(
        'DetailPage',
        'switch part p=${page.page ?? index + 1} cid=$newCid '
            'ready=${ctrl.ready.value}',
      );
      if (Pref.enableOnlineTotal) {
        unawaited(_loadOnlineTotal(aid, newCid));
      }
    } finally {
      _pageSwitching = false;
    }
  }

  Future<void> _loadRelated() async {
    if (Pref.demoMode) return;
    setState(() => _relatedState = LoadingState.loading());
    final res = await VideoHttp.relatedVideoList(bvid: widget.bvid);
    if (!mounted) return;
    switch (res) {
      case Success(:final response):
        setState(() => _relatedState = Success(response));
      case Error():
        setState(() => _relatedState = res);
      case Loading():
        break;
    }
  }

  /// 拉取稿件标签（对标 BiliPai loadVideoTags，失败静默降级不展示）。
  Future<void> _loadTags() async {
    if (Pref.demoMode) return;
    final res = await VideoHttp.videoTags(bvid: widget.bvid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      if (response.isNotEmpty) setState(() => _tags = response);
    }
  }

  Future<void> _loadReplies({
    required int oid,
    String? nextOffset,
    bool refresh = false,
  }) async {
    if (Pref.demoMode) return;
    if (_loadingReplies) return;
    if (refresh) {
      // B7 反馈轮#2：刷新期间保留现有评论（不再清空 —— 消除与 Miuix 下拉
      // 指示器同屏的居中加载环）；成功路径整体替换列表。
      _nextOffset = null;
      _replyEnd = false;
      _replyFailed = false;
    }
    _loadingReplies = true;
    if (mounted) setState(() {});
    try {
      // 评论为变高列表，按约 96 的行高估算：冷启动/刷新最多 2 屏，
      // 滚动补批最多 1 屏（只收紧请求条数，不改变游标语义）。
      final pageSize = ViewportLoadBudget.pageSizeFor(
        fallback: 20,
        rowExtent: 96,
        controller: scrollController,
        reservedHeight: 200,
        firstPage: refresh || nextOffset == null,
      );
      final res = await VideoHttp.replyMain(
        oid: oid,
        nextOffset: nextOffset,
        mode: _replyMode,
        ps: pageSize,
      );
      if (!mounted) return;
      switch (res) {
        case Success(:final response):
          final cursor = response.cursor;
          _nextOffset = cursor?.nextOffset;
          // 服务端评论总数（cursor.all_count），仅用于展示总量。
          final total = response.totalCount;
          if (total != null) _replyTotal = total;
          _replyEnd =
              (cursor?.isEnd == true) ||
              response.replies.isEmpty ||
              (_nextOffset == null || _nextOffset!.isEmpty);
          _replyFailed = false;
          if (refresh) {
            _replies.clear();
            _subReplies.clear();
          }
          _replies.addAll(response.replies);
        case Error():
          _replyFailed = true;
        case Loading():
          break;
      }
    } catch (e) {
      AppLogger.w('Detail', '_loadReplies error: $e');
      _replyFailed = true;
    } finally {
      _loadingReplies = false;
      if (mounted) setState(() {});
    }
  }

  /// 滚动到列表尾部时触发（通过 addPostFrameCallback 避免 build 阶段重入）。
  void _maybeLoadMoreReplies() {
    final aid = _detailState.dataOrNull?.aid;
    if (aid == null || _loadingReplies || _replyEnd || _replyFailed) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loadingReplies || _replyEnd || _replyFailed) return;
      _loadReplies(oid: aid, nextOffset: _nextOffset);
    });
  }

  void _retryReplies() {
    final aid = _detailState.dataOrNull?.aid;
    if (aid == null) return;
    setState(() => _replyFailed = false);
    _loadReplies(oid: aid, nextOffset: _nextOffset);
  }

  /// 切换评论排序（最热/最新，对标 BiliPai setSortMode）：
  /// 清空已加载列表与分页状态后重新拉取首页。
  void _switchReplyMode(int mode) {
    if (mode == _replyMode || _loadingReplies) return;
    final aid = _detailState.dataOrNull?.aid;
    if (aid == null) return;
    setState(() {
      _replyMode = mode;
      _replies.clear();
      _nextOffset = null;
      _replyEnd = false;
      _replyFailed = false;
    });
    _loadReplies(oid: aid);
  }

  // ─────────────────── 稿件互动（委托至 VideoInteractionMixin）───

  /// 查询当前稿件是否在稍后再看列表。
  Future<void> _loadWatchLaterStatus(int? aid) => loadWatchLaterStatus(aid);

  /// 云端同步稿件互动状态（点赞/投币/收藏/点踩/关注，/x/web-interface/archive/relation）。
  Future<void> _syncVideoRelation({int? aid}) => syncVideoRelation(aid: aid);

  /// 校验登录态并在发生新登录时立即全量拉取云端互动与刷新评论。
  Future<bool> _requireLoginAndSync() async {
    final wasLogin = Accounts.main.isLogin;
    if (!await LoginGuard.requireLogin(context)) return false;
    if (!wasLogin && mounted) {
      final aid = _detailState.dataOrNull?.aid;
      unawaited(_syncVideoRelation(aid: aid));
      _loadWatchLaterStatus(aid);
      if (aid != null) _loadReplies(oid: aid, refresh: true);
    }
    return true;
  }

  /// 更新稿件 stat 计数（乐观更新/回滚共用，[fn] 内直接改写字段）。
  void _adjustStat(void Function(VideoStat stat) fn) {
    final stat = _detailState.dataOrNull?.stat;
    if (stat == null) return;
    setState(() => fn(stat));
  }

  /// （取消）点赞；点赞与点踩互斥，点赞时自动清除点踩态。
  Future<void> _actionLike() => actionLikeVideo();

  /// 长按点赞一键三连：点赞 + 投币×2 + 收藏默认收藏夹。
  Future<void> _actionTriple() => actionTripleVideo();

  /// 投币入口：弹出锚定"投币"按钮的浮层选择数量与是否同时点赞。
  Future<void> _actionCoin(BuildContext anchorContext) =>
      actionCoinVideo(anchorContext);

  /// （取消）点踩；点踩时自动取消点赞（B 站语义二者互斥）。
  Future<void> _actionDislike() => actionDislikeVideo();

  /// 收藏：弹出收藏夹选择面板。
  Future<void> _actionFav() => actionFavVideo();

  /// 分享：复制视频链接到剪贴板 + 尽力而为上报分享计数。
  Future<void> _actionShare() => actionShareVideo();

  /// 切换稍后再看（对标 BiliPai toggleWatchLater）。
  Future<void> _actionWatchLater() => actionWatchLaterVideo();

  // ─────────────────────────── 作者关注 ───────────────────────────

  /// 查询与稿件作者的关系（/x/relation）。
  Future<void> _checkFollowStatus(int mid) async {
    if (!Accounts.main.isLogin) return;
    final res = await FollowHttp.relation(fid: mid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      final attr = (response['attribute'] as num?)?.toInt() ?? 0;
      // 0: 未关注, 1: 悄悄关注, 2: 已关注, 6: 互相关注
      final followed = attr == 1 || attr == 2 || attr == 6;
      if (isFollowed != followed) {
        setState(() => isFollowed = followed);
      }
    }
  }

  /// 切换作者关注状态。
  Future<void> _toggleFollow() => toggleFollowOwner();

  // ─────────────────────────── 评论点赞与点踩 ───────────────────────────

  /// 统一在主评论与楼中楼缓存中按 rpid 更新评论条目。
  void _updateReplyInState(
    int rpid,
    ReplyItemModel Function(ReplyItemModel) updater,
  ) {
    setState(() {
      final idx = _replies.indexWhere((r) => r.rpid == rpid);
      if (idx >= 0) {
        _replies[idx] = updater(_replies[idx]);
      }
      for (final entry in _subReplies.entries) {
        final subIdx = entry.value.indexWhere((r) => r.rpid == rpid);
        if (subIdx >= 0) {
          entry.value[subIdx] = updater(entry.value[subIdx]);
        }
      }
    });
  }

  /// 切换评论点赞状态（点赞与点踩互斥）。
  Future<void> _toggleLikeReply(ReplyItemModel reply) async {
    final aid = _detailState.dataOrNull?.aid;
    final rpid = reply.rpid;
    if (aid == null || rpid == null) return;
    if (!await _requireLoginAndSync()) return;
    if (!mounted) return;

    final wasLiked = reply.isLiked;
    final wasDisliked = reply.isDisliked;

    // 乐观更新：若已赞则取消（action=0, like-1）；若未赞则点赞（action=1, like+1）。
    _updateReplyInState(
      rpid,
      (r) => r.copyWith(
        like: (r.like ?? 0) + (wasLiked ? -1 : 1),
        action: wasLiked ? 0 : 1,
      ),
    );

    final res = await VideoHttp.likeReply(
      oid: aid,
      rpid: rpid,
      action: wasLiked ? 0 : 1,
    );
    if (!mounted) return;
    if (res case Error(:final errMsg)) {
      // 回滚乐观更新。
      _updateReplyInState(
        rpid,
        (r) => r.copyWith(
          like: (r.like ?? 0) + (wasLiked ? 1 : -1),
          action: wasLiked ? 1 : (wasDisliked ? 2 : 0),
        ),
      );
      _toast(errMsg ?? '操作失败');
    }
  }

  /// 切换评论点踩状态（点踩与点赞互斥）。
  Future<void> _toggleDislikeReply(ReplyItemModel reply) async {
    final aid = _detailState.dataOrNull?.aid;
    final rpid = reply.rpid;
    if (aid == null || rpid == null) return;
    if (!await _requireLoginAndSync()) return;
    if (!mounted) return;

    final wasDisliked = reply.isDisliked;
    final wasLiked = reply.isLiked;

    // 乐观更新：若已踩则取消踩（action=0）；若未踩则点踩（action=2），若之前点赞过则赞数-1。
    _updateReplyInState(
      rpid,
      (r) => r.copyWith(
        like: (r.like ?? 0) - (wasLiked ? 1 : 0),
        action: wasDisliked ? 0 : 2,
      ),
    );

    final res = await ReplyHttp.hateReply(
      type: 1,
      action: wasDisliked ? 0 : 1,
      oid: aid,
      rpid: rpid,
    );
    if (!mounted) return;
    if (res case Error(:final errMsg)) {
      // 回滚乐观更新。
      _updateReplyInState(
        rpid,
        (r) => r.copyWith(
          like: (r.like ?? 0) + (wasLiked ? 1 : 0),
          action: wasDisliked ? 2 : (wasLiked ? 1 : 0),
        ),
      );
      _toast(errMsg ?? '操作失败');
    }
  }

  // ─────────────────────────── 楼中楼 ───────────────────────────

  /// 展开/收起楼中楼回复。
  Future<void> _toggleSubReplies(ReplyItemModel reply) async {
    final rpid = reply.rpid;
    if (rpid == null) return;
    if (_subReplies.containsKey(rpid)) {
      // 已展开 → 收起。
      setState(() {
        _subReplies.remove(rpid);
        _subPage.remove(rpid);
        _subEnd.remove(rpid);
        _subLoading.remove(rpid);
      });
      return;
    }
    // 未展开 → 加载。
    setState(() {
      _subReplies[rpid] = <ReplyItemModel>[];
      _subLoading[rpid] = true;
    });
    await _loadSubReplies(reply);
  }

  /// 一次性收起当前根评论下已展开的全部楼中楼（不清除一级评论）。
  void _collapseSubReplies(ReplyItemModel reply) {
    final rpid = reply.rpid;
    if (rpid == null || !_subReplies.containsKey(rpid)) return;
    setState(() {
      _subReplies.remove(rpid);
      _subPage.remove(rpid);
      _subEnd.remove(rpid);
      _subLoading.remove(rpid);
    });
  }

  Future<void> _loadSubReplies(ReplyItemModel reply) async {
    final aid = _detailState.dataOrNull?.aid;
    final rpid = reply.rpid;
    if (aid == null || rpid == null) return;
    final pageNo = _subPage[rpid] ?? 1;
    final res = await VideoHttp.replyReplyList(
      oid: aid,
      root: rpid,
      pn: pageNo,
      ps: ViewportLoadBudget.pageSizeFor(
        fallback: 20,
        rowExtent: 90,
        reservedHeight: 220,
        firstPage: pageNo <= 1,
      ),
    );
    if (!mounted) return;
    // 加载期间已「收起回复」（整串移除）时丢弃本次响应，避免收起后又被回复数据撑开。
    if (!_subReplies.containsKey(rpid)) return;
    switch (res) {
      case Success(:final response):
        // 楼中楼为页码分页：请求成功后页码 +1，由 page.num/size/count 判定末页。
        _subPage[rpid] = pageNo + 1;
        _subEnd[rpid] =
            response.page?.isEnd(response.replies.length) ??
                response.replies.isEmpty;
        _subLoading[rpid] = false;
        setState(() {
          final list = _subReplies.putIfAbsent(rpid, () => <ReplyItemModel>[]);
          final existing = list.map((e) => e.rpid).toSet();
          list.addAll(response.replies.where((e) => !existing.contains(e.rpid)));
        });
      case Error():
        _subLoading[rpid] = false;
        _toast('加载回复失败');
      case Loading():
        break;
    }
  }

  // ─────────────────────────── 评论发送 ───────────────────────────

  /// 设置回复目标（点击评论的"回复"按钮时调用）。
  void _setReplyTarget(ReplyItemModel reply, {String? targetName}) async {
    if (!await LoginGuard.requireLogin(context)) return;
    if (!mounted) return;
    final name = targetName ?? reply.member?.uname ?? '';
    setState(() {
      _replyRoot = reply.rpid;
      _replyHint = name.isNotEmpty ? '回复 @$name' : null;
    });
    _commentCtrl.clear();
  }

  /// 清除回复目标（点击输入框旁的取消按钮）。
  void _clearReplyTarget() {
    setState(() {
      _replyRoot = null;
      _replyHint = null;
    });
    _commentCtrl.clear();
  }

  /// 发送评论。
  Future<void> _sendComment() async {
    final message = _commentCtrl.text.trim();
    if (message.isEmpty) return;
    final aid = _detailState.dataOrNull?.aid;
    if (aid == null) return;
    if (!await LoginGuard.requireLogin(context)) return;
    if (!mounted) return;

    setState(() => _sendingComment = true);
    final res = await VideoHttp.replyAdd(
      oid: aid,
      message: message,
      root: _replyRoot,
      parent: _replyRoot,
    );
    if (!mounted) return;
    setState(() => _sendingComment = false);
    switch (res) {
      case Success(:final response):
        if (_replyRoot != null) {
          // 二级回复：插入到楼中楼列表。
          setState(() {
            _subReplies[_replyRoot!]?.add(response);
          });
        } else {
          // 一级评论：插入到列表顶部。
          setState(() {
            _replies.insert(0, response);
          });
        }
        _clearReplyTarget();
        _toast('发送成功');
      case Error(:final errMsg):
        _toast(errMsg ?? '发送失败');
      case Loading():
        break;
    }
  }

  void _toast(String msg) {
    if (!mounted) return;
    // 注意：本类另有实例方法 showToast(String)（VideoInteractionMixin 接口），
    // 类内非限定调用会被实例成员遮蔽，故此处必须用库前缀调用顶层 showToast。
    app_messenger.showToast(context, msg, duration: const Duration(seconds: 2));
  }

  // ─────────────────────────── 用户空间跳转 ───────────────────────────

  void _gotoMemberSpace(int? mid) {
    if (mid == null || mid <= 0) return;
    Navigator.push(
      context,
      AppRoute(builder: (_) => MemberSpacePage(mid: mid)),
    );
  }

  Future<void> _toggleFullscreen() async {
    if (playerController == null) return;
    final next = !_fullscreen;
    setState(() => _fullscreen = next);
    _syncTitleBarBackdrop();
    if (next) {
      await DesktopFullscreen.enter();
    } else {
      await DesktopFullscreen.exit();
    }
  }

  void _toggleInAppFullscreen() {
    if (playerController == null) return;
    setState(() => _inAppFullscreen = !_inAppFullscreen);
    _syncTitleBarBackdrop();
  }

  /// Esc 键固定语义：返回上一级。
  /// 优先退出显示器全屏；其次退出网页全屏；默认布局退出详情页。
  void _handleEscape() {
    SyncTrace.log(
      'DetailPage',
      'escape pressed, fullscreen=$_fullscreen, inAppFullscreen=$_inAppFullscreen',
    );
    if (_fullscreen) {
      setState(() => _fullscreen = false);
      _syncTitleBarBackdrop();
      DesktopFullscreen.exit();
    } else if (_inAppFullscreen) {
      setState(() => _inAppFullscreen = false);
      _syncTitleBarBackdrop();
    } else {
      playerController?.pause();
      playerController?.detachListeners();
      Navigator.pop(context);
    }
  }

  // ─────────────────────────── 布局 ───────────────────────────

  @override
  Widget build(BuildContext context) {
    final isFillWindow = _fullscreen || _inAppFullscreen;
    final scaffold = AppScaffold(
      backgroundColor: isFillWindow ? AppColors.black : null,
      // 2026-10-21 R3：播放页顶栏（含 UP 名文本）已整体移除，只保留该位置的
      // **全局返回按钮**（壳层单实例，见 global_back_button.dart）；
      // AppScaffold 不再预留顶部安全行，播放区域真正贴顶。
      reserveTopStrip: false,
      body: isFillWindow
          ? Stack(
              children: [
                Positioned.fill(
                  child: PlayerPanel(
                    key: _playerPanelKey,
                    controller: playerController!,
                    fullscreen: _fullscreen,
                    inAppFullscreen: _inAppFullscreen,
                    onToggleFullscreen: _toggleFullscreen,
                    onToggleInAppFullscreen: _toggleInAppFullscreen,
                    onEscape: _handleEscape,
                    onPopupOpenChanged: _onPlayerPopupOpenChanged,
                  ),
                ),
              ],
            )
          : LayoutBuilder(
              builder: (context, constraints) {
                // 窄屏断点适配：窄于 [kDetailNarrowBreakpoint] 时单列布局，
                // 相关推荐追加到左栏滚动视图尾部（复用 _relatedState）。
                if (constraints.maxWidth < kDetailNarrowBreakpoint) {
                  return _buildLeftColumn(appendRelated: true);
                }
                return Row(
                  children: [
                    Expanded(flex: 65, child: _buildLeftColumn()),
                    // 左右两栏隔离带：左栏滚动条独占自身通道后，再留一段
                    // 空白，避免滚动条视觉上贴住右栏内容。
                    const SizedBox(width: kDetailColumnGutter),
                    Expanded(flex: 35, child: _buildRightColumn()),
                  ],
                );
              },
            ),
    );
    return BackButtonOwner(
      controller: appBackButtonController,
      // 2026-10-21 R4：按钮规格已恒定（外观全交壳层默认），无需再随滚动进度重算。
      specBuilder: _backButtonSpec,
      child: scaffold,
    );
  }

  /// 全局返回按钮规格（2026-10-21 R4：**外观统一交回壳层默认**）。
  ///
  /// 既往实现把本页按钮覆盖成「透明底 + 白字」，并随左侧栏滚动进度在白色 ↔ 主题可读色
  /// 之间翻色——那是顶栏时代（顶栏滚动后转不透明毛玻璃、按钮随之翻色）的遗留。
  /// 顶栏已在 R3 移除，且 CVO 指出「滚动时按钮不应变暗、应像首页顶栏那样有可见的模糊
  /// 背景」，故此处**不再声明 color/background/shadows/iconSize**：全程使用壳层默认
  /// （首页顶栏同源毛玻璃圆底 + 主题可读字形 + 伪粗体叠绘加粗），滚动/全屏切换外观恒定。
  ///
  /// 本页只声明**语义**：返回前暂停并解绑播放器（保留原 `SyncTrace` 日志）；
  /// 全屏 / 应用内全屏时点击 = 退出全屏（原播放器浮层返回键已收口到本全局按钮）。
  BackButtonSpec _backButtonSpec() {
    if (_fullscreen || _inAppFullscreen) {
      return BackButtonSpec(
        tooltip: _fullscreen ? '退出全屏（Esc）' : '退出最大化（Esc）',
        onPressed: _handleEscape,
      );
    }
    return BackButtonSpec(
      tooltip: '返回',
      onBeforePop: () {
        SyncTrace.log('DetailPage', 'back button pressed');
        playerController?.pause();
        playerController?.detachListeners();
      },
    );
  }

  // ─────────────────────────── 左栏 ───────────────────────────

  /// 播放器任一二级弹层打开/全部关闭 → 锁定/解锁左栏滚动。
  void _onPlayerPopupOpenChanged(bool open) {
    if (!mounted || _playerPopupLocked == open) return;
    setState(() => _playerPopupLocked = open);
  }

  /// 左栏：CustomScrollView + VideoHeader(pin 播放器) + slivers(信息/简介/评论)。
  /// 2026-10-21 R3：原「顶部叠加渐变工具栏（含 UP 名文本）」已移除，该位置只保留
  /// 壳层全局返回按钮（见 global_back_button.dart）。
  /// [appendRelated] 为 true（窄屏单列布局）时尾部追加相关推荐 slivers。
  ///
  /// 静态与动态分层控制（DeepSeek 规范）：
  /// 播放器外壳（优先承接封面转场）、弹幕输入条、点赞/投币操作行及 Tab 导航结构
  /// 均为编译期静态控件，始终以最终样式常驻渲染；
  /// 仅在未就绪时对标题行、UP主资料及未到达的评论数据展示局部 Shimmer 骨架占位。
  Widget _buildLeftColumn({bool appendRelated = false}) {
    if (_detailState case Error(:final errMsg, :final code)) {
      return _buildErrorLayout(code, errMsg, narrow: appendRelated);
    }

    final response = _detailState.dataOrNull;
    // 演示模式：分区一律以骨架（加载态）显示。
    final isLoading = _detailState is Loading || Pref.demoMode;

    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  // 播放器宽度 = 左栏宽度 - 内容水平内边距（右侧含滚动条通道）。
                  final playerWidth =
                      constraints.maxWidth - kDetailContentPadding.horizontal;
                  final maxExtent = playerWidth > 0
                      ? playerWidth * 9 / 16
                      : 0.0;
                  final minExtent = (maxExtent * 0.56).clamp(180.0, 240.0);
                  return CustomScrollView(
                    controller: scrollController,
                    // 播放器任一二级弹层打开时锁定左栏：禁止滚轮/拖动把
                    // 弹层背后的信息流带走（弹层自身列表不受影响）。
                    physics: _playerPopupLocked
                        ? const NeverScrollableScrollPhysics()
                        : null,
                    slivers: [
                      // 视频与弹幕条共用同一水平内边距，右侧留出滚动条通道，
                      // 不再贴左栏/窗口边缘，也不被滚动条覆盖。
                      SliverPadding(
                        padding: kDetailContentPadding,
                        sliver: VideoHeader(
                          maxExtent: maxExtent,
                          minExtent: minExtent,
                          onScrollRatioChange: _handleCollapseAutoPause,
                          child: _buildPlayerContent(response),
                        ),
                      ),
                      if (playerController != null)
                        SliverPadding(
                          padding: kDetailContentPadding,
                          sliver: SliverToBoxAdapter(
                            child: SendDanmakuPanel(
                              controller: playerController!,
                              inline: true,
                            ),
                          ),
                        ),
                      // 分P 切换条：紧贴弹幕发送栏下方，仅多分P稿件展示。
                      if ((response?.pages?.length ?? 0) > 1)
                        SliverPadding(
                          padding: kDetailContentPadding,
                          sliver: SliverToBoxAdapter(
                            child: _buildPageSelector(
                              response!.pages!,
                            ),
                          ),
                        ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          Style.safeSpace,
                          Style.sm,
                          kDetailScrollBarLane,
                          Style.xxl * 2,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildBuilderDelegate(
                            (context, index) {
                              // 演示模式：本地演示分区（灰条占位 + 随机互动数据）。
                              if (Pref.demoMode) {
                                if (index == 0) return _buildInfoSectionDemo();
                                if (index == 1) return _buildDescSectionDemo();
                                if (index == 2) return _buildTagsSectionDemo();
                                return _DemoReplyTile(
                                  bvid: widget.bvid,
                                  seed: index - 3,
                                );
                              }
                              if (isLoading) {
                                if (index == 0) {
                                  return _buildInfoSectionSkeleton();
                                }
                                if (index == 1) {
                                  return _buildDescSectionSkeleton();
                                }
                                if (!appendRelated) {
                                  return const SizedBox.shrink();
                                }
                                if (index == 2) {
                                  return _buildReplyHeaderSkeleton();
                                }
                                return _buildReplyTileSkeleton();
                              }
                              // 0: 信息, 1: 简介, 2: 标签(可选)。
                              // 宽屏（对标 BiliPai TabletVideoLayout）评论区
                              // 迁入右栏 Tab，仅窄屏单列布局在左栏内联：
                              // 其后追加 评论头 + 评论列表 + 尾部。
                              final hasTags = _tags.isNotEmpty;
                              final baseCount = hasTags ? 3 : 2;
                              if (index == 0) {
                                return _buildInfoSection(response!);
                              }
                              if (index == 1) {
                                return _buildDescSection(response!);
                              }
                              if (hasTags && index == 2) {
                                return _buildTagsSection();
                              }
                              if (!appendRelated) {
                                return const SizedBox.shrink();
                              }
                              final replyHeaderIndex = baseCount;
                              if (index == replyHeaderIndex) {
                                return _buildReplyHeader(response!);
                              }
                              final replyIndex = index - replyHeaderIndex - 1;
                              if (replyIndex < _replies.length) {
                                if (replyIndex == _replies.length - 1) {
                                  _maybeLoadMoreReplies();
                                }
                                return _buildReplyTile(_replies[replyIndex]);
                              }
                              return _buildReplyTrailer();
                            },
                            childCount: Pref.demoMode
                                ? (appendRelated ? 11 : 3)
                                : isLoading
                                ? (appendRelated ? 6 : 2)
                                : (appendRelated
                                      ? (_tags.isNotEmpty ? 3 : 2) +
                                            _replies.length +
                                            1
                                      : (_tags.isNotEmpty ? 3 : 2)),
                          ),
                        ),
                      ),
                      // 窄屏单列布局：相关推荐追加在尾部。
                      if (appendRelated) ..._buildRelatedSlivers(),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        // 评论输入栏：窄屏单列布局固定在左栏底部；
        // 宽屏布局评论区在右栏 Tab，输入栏随之迁入右栏
        //（见 _buildRightColumn）。
        if (appendRelated)
          _buildCommentInputBar(
            enabled: !isLoading,
            disabledHint: isLoading
                ? (Pref.demoMode ? '演示模式' : '正在加载视频...')
                : null,
            padding: const EdgeInsets.fromLTRB(
              Style.safeSpace,
              0,
              kDetailScrollBarLane,
              0,
            ),
          ),
      ],
    );
  }

  /// 稿件信息错误态的左栏布局（参照 BiliPai VideoDetailScreenStateHolder：
  /// 错误仅占据播放区域，下方保留简介占位卡片，全局返回与右栏推荐不受影响）。
  Widget _buildErrorLayout(
    int? code,
    String? errMsg, {
    bool narrow = false,
  }) {
    return Column(
      children: [
        Expanded(
          child: Stack(
            children: [
              LayoutBuilder(
                builder: (context, constraints) {
                  final playerWidth =
                      constraints.maxWidth - kDetailContentPadding.horizontal;
                  final maxExtent = playerWidth > 0
                      ? playerWidth * 9 / 16
                      : 0.0;
                  final minExtent = (maxExtent * 0.56).clamp(180.0, 240.0);
                  return CustomScrollView(
                    controller: scrollController,
                    slivers: [
                      SliverPadding(
                        padding: kDetailContentPadding,
                        sliver: VideoHeader(
                          maxExtent: maxExtent,
                          minExtent: minExtent,
                          onScrollRatioChange: _handleCollapseAutoPause,
                          child: _buildPlayerError(code, errMsg),
                        ),
                      ),
                      SliverPadding(
                        padding: const EdgeInsets.fromLTRB(
                          Style.safeSpace,
                          Style.sm,
                          kDetailScrollBarLane,
                          Style.xxl * 2,
                        ),
                        sliver: SliverList(
                          delegate: SliverChildListDelegate([
                            _buildDetailErrorCard(code, errMsg),
                          ]),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
        // 错误态无 aid：评论发送不可用，输入栏置灰展示。
        // 宽屏布局评论区在右栏，错误态右栏不展示输入栏（见 _buildRightColumn）。
        if (narrow)
          _buildCommentInputBar(
            enabled: false,
            padding: const EdgeInsets.fromLTRB(
              Style.safeSpace,
              0,
              kDetailScrollBarLane,
              0,
            ),
          ),
      ],
    );
  }

  /// 播放区域错误 UI（参照 BiliPai `VideoPlaybackUiState.Error` 的播放器内
  /// 错误展示：图标 + 友好文案 + 重试按钮，仅占据视频区域）。
  Widget _buildPlayerError(int? code, String? errMsg) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Style.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            AppIcon(
              AppIcons.videoOff(),
              size: 44,
              color: AppColors.white54,
            ),
            const SizedBox(height: Style.md),
            Text(
              _friendlyVideoError(code, errMsg),
              textAlign: TextAlign.center,
              style: const TextStyle(fontSize: AppFontSizes.bodyLarge, color: AppColors.white70),
            ),
            const SizedBox(height: Style.lg),
            MiuixButton(onPressed: _loadDetail, child: const Text('点击重试')),
          ],
        ),
      ),
    );
  }

  /// 错误态的简介占位卡片：展示 bvid 与错误原因，说明评论区不可用。
  Widget _buildDetailErrorCard(int? code, String? errMsg) {
    final tokens = AppThemeHost.of(context);
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSelectableText(
            widget.bvid,
            maxLines: 2,
            style: tokens.text.headlineSmall,
          ),
          const SizedBox(height: Style.sm),
          AppSelectableText(
            _friendlyVideoError(code, errMsg),
            style: TextStyle(
              fontSize: AppFontSizes.bodyMedium,
              color: tokens.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Style.sm),
          AppSelectableText(
            '稿件信息加载失败，评论与互动暂不可用',
            style: TextStyle(
              fontSize: AppFontSizes.bodySmall,
              color: tokens.colors.onSurfaceVariant.withValues(alpha: 0.7),
            ),
          ),
        ],
      ),
    );
  }

  /// 参照 BiliPai 的视频错误分类（VideoLoadError.fromApiCode / classifyPlayUrlError）：
  /// 已知错误码映射为用户友好文案，其余展示接口原始 message。
  static String _friendlyVideoError(int? code, String? errMsg) {
    return switch (code) {
      -404 => '视频不存在或已被删除',
      62002 => '稿件不可见',
      62004 => '稿件审核中，暂不可播放',
      62012 => '该稿件仅UP主自己可见',
      _ => errMsg ?? '视频信息加载失败',
    };
  }

  /// 播放器内容（Phase 7.6.4：封面加 Hero 共享元素转场）。
  /// VideoHeader 负责裁切/圆角/尺寸，此处只返回原始内容。
  Widget _buildPlayerContent(VideoDetailData? data) {
    return _buildPlayerContentInner(data);
  }

  Widget _buildPlayerContentInner(VideoDetailData? data) {
    // 演示模式：本地演示播放器（灰画面 + 全要素控制栏 + 本地播放状态；不加载媒体）。
    if (Pref.demoMode) {
      return DemoPlayerChrome(seed: widget.bvid.hashCode);
    }
    final controller = playerController;
    if (controller == null) {
      final coverWidget = NetworkImgLayer(
        src: widget.cover ?? data?.pic,
        width: double.infinity,
        height: double.infinity,
        borderRadius: BorderRadius.zero,
      );
      if (widget.heroTag != null) {
        return Hero(tag: widget.heroTag!, child: coverWidget);
      }
      return coverWidget;
    }
    return PlayerPanel(
      key: _playerPanelKey,
      controller: controller,
      cover: widget.cover ?? data?.pic,
      fullscreen: _fullscreen,
      inAppFullscreen: _inAppFullscreen,
      onToggleFullscreen: _toggleFullscreen,
      onToggleInAppFullscreen: _toggleInAppFullscreen,
      onEscape: _handleEscape,
      onPopupOpenChanged: _onPlayerPopupOpenChanged,
    );
  }

  /// 分P 切换条（多分P稿件专用）：弹幕发送栏下方一行横向胶囊，
  /// 当前播放分P 高亮并以播放图标标识；点选即换源播放。
  Widget _buildPageSelector(List<VideoPage> pages) {
    final cs = AppThemeHost.of(context).colors;
    final currentCid = playerController?.cid;
    return Padding(
      padding: const EdgeInsets.only(top: Style.sm),
      child: Row(
        children: [
          Padding(
            padding: const EdgeInsets.only(right: Style.sm),
            child: Text(
              '分P',
              style: TextStyle(
                fontSize: AppFontSizes.bodySmall,
                fontWeight: FontWeight.w600,
                color: cs.onSurfaceVariant,
              ),
            ),
          ),
          Expanded(
            child: SizedBox(
              height: 30,
              child: ListView.separated(
                controller: _pageScrollController,
                scrollDirection: Axis.horizontal,
                itemCount: pages.length,
                separatorBuilder: (_, _) => const SizedBox(width: Style.sm),
                itemBuilder: (context, index) {
                  final page = pages[index];
                  final part = (page.part ?? '').trim();
                  final label = 'P${page.page ?? index + 1}';
                  final title = part.isEmpty ? label : '$label $part';
                  final selected = page.cid == currentCid;
                  return AppTooltip(
                    message: title,
                    child: MiuixPressable(
                      onPressed: selected ? null : () => _switchPage(index),
                      feedbackType: MiuixPressFeedbackType.sink,
                      sinkAmount: 0.98,
                      borderRadius: BorderRadius.circular(AppShapes.miuix.pill.x),
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 150),
                        padding: const EdgeInsets.symmetric(horizontal: 10),
                        decoration: BoxDecoration(
                          color: selected
                              ? cs.primaryContainer
                              : cs.surfaceContainerHighest.withValues(
                                  alpha: 0.8,
                                ),
                          borderRadius: BorderRadius.circular(AppShapes.miuix.pill.x),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            if (selected) ...[
                              AppIcon(
                                AppIcons.play(active: true),
                                size: 10,
                                color: cs.primary,
                              ),
                              const SizedBox(width: Style.xs),
                            ],
                            ConstrainedBox(
                              constraints: const BoxConstraints(maxWidth: 200),
                              child: Text(
                                title,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: AppFontSizes.bodySmall,
                                  fontWeight: selected
                                      ? FontWeight.w600
                                      : FontWeight.normal,
                                  color: selected
                                      ? cs.onPrimaryContainer
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                            ),
                            if ((page.duration ?? 0) > 0) ...[
                              const SizedBox(width: 6),
                              Text(
                                DurationUtils.formatDuration(page.duration),
                                style: TextStyle(
                                  fontSize: AppFontSizes.labelMedium,
                                  color: selected
                                      ? cs.onPrimaryContainer.withValues(
                                          alpha: 0.7,
                                        )
                                      : cs.onSurfaceVariant,
                                ),
                              ),
                            ],
                          ],
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
          ),
          // 固定的「选集」展开按钮：位于横向胶囊组末尾，不随列表横向滚动。
          const SizedBox(width: Style.xs),
          _buildPageExpandButton(pages),
        ],
      ),
    );
  }

  /// 分P 胶囊组末尾的固定展开按钮（不跟随横向滚动）：打开「选集」弹层。
  Widget _buildPageExpandButton(List<VideoPage> pages) {
    final cs = AppThemeHost.of(context).colors;
    return AppTooltip(
      message: '展开选集',
      child: MiuixPressable(
        onPressed: () => _showPageSelectorSheet(pages),
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        borderRadius: BorderRadius.circular(AppShapes.miuix.pill.x),
        child: Container(
          height: 30,
          padding: const EdgeInsets.symmetric(horizontal: 10),
          decoration: BoxDecoration(
            color: cs.surfaceContainerHighest.withValues(alpha: 0.8),
            borderRadius: BorderRadius.circular(AppShapes.miuix.pill.x),
          ),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                '选集',
                style: TextStyle(
                  fontSize: AppFontSizes.bodySmall,
                  fontWeight: FontWeight.w600,
                  color: cs.onSurfaceVariant,
                ),
              ),
              const SizedBox(width: 2),
              AppIcon(
                AppIcons.expandMore(),
                size: appRowIconSize(context, 12),
                color: cs.onSurfaceVariant,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 打开「选集」弹层（交互对齐「添加到收藏夹」弹层）。
  ///
  /// 分P 列表来自稿件详情响应（view API 一次返回全量 pages），
  /// 因此搜索完全在本地按标题索引过滤，无需额外的云端搜索接口。
  void _showPageSelectorSheet(List<VideoPage> pages) {
    showAppSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppThemeHost.of(context).colors.surfaceContainer,
      builder: (_) => _PageSelectorSheet(
        pages: pages,
        currentCid: playerController?.cid,
        onSelect: _switchPage,
      ),
    );
  }

  /// 标题 + 数据行 + UP 行。
  Widget _buildInfoSection(VideoDetailData data) {
    final tokens = AppThemeHost.of(context);
    final stat = data.stat;
    final owner = data.owner;
    final grayStyle = TextStyle(
      fontSize: AppFontSizes.bodySmall,
      color: tokens.colors.onSurfaceVariant,
    );
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppSelectableText(
            data.title ?? widget.bvid,
            maxLines: 2,
            style: tokens.text.titleMedium?.copyWith(
              fontSize: AppFontSizes.titleLarge,
              fontWeight: FontWeight.w600,
              height: 1.35,
            ),
          ),
          const SizedBox(height: Style.sm),
          Row(
            spacing: Style.md,
            children: [
              AppIcon(
                AppIcons.viewCount(),
                size: appRowIconSize(context, 12),
                color: tokens.colors.onSurfaceVariant,
              ),
              Text(NumUtils.formatNum(stat?.view), style: grayStyle),
              AppIcon(
                AppIcons.danmakuCount(),
                size: appRowIconSize(context, 12),
                color: tokens.colors.onSurfaceVariant,
              ),
              Text(NumUtils.formatNum(stat?.danmaku), style: grayStyle),
              AppIcon(
                AppIcons.duration(),
                size: appRowIconSize(context, 12),
                color: tokens.colors.onSurfaceVariant,
              ),
              Text(
                DurationUtils.formatDuration(data.duration),
                style: grayStyle,
              ),
              if (data.pubdate != null)
                Text(_formatDate(data.pubdate), style: grayStyle),
              // 「显示在线人数」：开启且有数据时展示实时在看人数。
              if (Pref.enableOnlineTotal && _onlineTotal != null)
                Text('$_onlineTotal 人在看', style: grayStyle),
            ],
          ),
          const SizedBox(height: Style.md),
          Row(
            children: [
              GestureDetector(
                onTap: () => _gotoMemberSpace(owner?.mid),
                child: ClipOval(
                  child: NetworkImgLayer(
                    src: owner?.face,
                    width: 40,
                    height: 40,
                    type: 'avatar',
                  ),
                ),
              ),
              const SizedBox(width: Style.md),
              Expanded(
                child: GestureDetector(
                  onTap: () => _gotoMemberSpace(owner?.mid),
                  child: Text(
                    owner?.name ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.text.titleSmall?.copyWith(
                      fontSize: AppFontSizes.titleSmall,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ),
              // 关注按钮：未登录/未关注/已关注，支持 Hover 状态切换与取关
              if (owner?.mid != null &&
                  !(Accounts.main.isLogin && Accounts.main.mid == owner!.mid))
                _AuthorFollowButton(
                  isFollowed: isFollowed,
                  isLoading: isFollowUpdating,
                  onPressed: _toggleFollow,
                ),
            ],
          ),
          const SizedBox(
            height: Style.xl,
            child: Center(child: MiuixHorizontalDivider()),
          ),
          // 互动行：点赞/投币/收藏/点踩/分享/稍后再看
          //（对标 BiliPai ActionButtonsRow）。
          VideoActionRow(
            stat: stat,
            hasLike: hasLike,
            hasDislike: hasDislike,
            coinNum: coinNum,
            hasFav: hasFav,
            inWatchLater: inWatchLater,
            onLike: _actionLike,
            onTriple: _actionTriple,
            onCoin: _actionCoin,
            onDislike: _actionDislike,
            onFav: (_) => _actionFav(),
            onShare: _actionShare,
            onWatchLater: _actionWatchLater,
          ),
        ],
      ),
    );
  }

  /// 简介卡片：完整展开显示（已禁用点击展开/收起，也不再提供展开按钮）。
  Widget _buildDescSection(VideoDetailData data) {
    final tokens = AppThemeHost.of(context);
    final desc = (data.desc ?? '').trim();
    return _card(
      margin: const EdgeInsets.only(top: Style.md),
      child: AppSelectableText(
        desc.isEmpty ? '简介为空' : desc,
        style: TextStyle(
          fontSize: AppFontSizes.bodyMedium,
          height: 1.5,
          color: tokens.colors.onSurfaceVariant,
        ),
      ),
    );
  }

  /// 稿件标签行（对标 BiliPai VideoTagsRow：最多取 10 个，
  /// 14dp 圆角 chip + surfaceVariant 底色，点击按标签名搜索）。
  Widget _buildTagsSection() {
    final tokens = AppThemeHost.of(context);
    return Padding(
      padding: const EdgeInsets.only(top: Style.md),
      child: Wrap(
        spacing: Style.sm,
        runSpacing: Style.sm,
        children: [
          for (final tag in _tags.take(10))
            Container(
              decoration: BoxDecoration(
                color: tokens.colors.surfaceContainerHighest.withValues(
                  alpha: 0.8,
                ),
                borderRadius: BorderRadius.circular(AppShapes.miuix.medium.x),
              ),
              child: MiuixPressable(
                feedbackType: MiuixPressFeedbackType.sink,
                sinkAmount: 0.98,
                onPressed: () => Navigator.of(context).push(
                  AppRoute<void>(
                    builder: (_) =>
                        SearchResultPage(keyword: tag.tagName ?? ''),
                  ),
                ),
                borderRadius: BorderRadius.circular(AppShapes.miuix.medium.x),
                child: Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 12,
                    vertical: 6,
                  ),
                  child: Text(
                    tag.tagName ?? '',
                    style: TextStyle(
                      fontSize: AppFontSizes.bodySmall,
                      color: tokens.colors.onSurfaceVariant,
                    ),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildReplyHeader(VideoDetailData data) {
    final count = _replyTotal ?? data.stat?.reply;
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Style.xs,
        Style.lg,
        Style.xs,
        Style.sm,
      ),
      child: Row(
        children: [
          Text(
            count != null ? '评论 ${NumUtils.formatNum(count)}' : '评论',
            style: AppThemeHost.of(
              context,
            ).text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          // 窄屏内联评论区同样支持 最热/最新排序切换。
          _buildCommentSortRow(),
        ],
      ),
    );
  }

  Widget _buildReplyTile(ReplyItemModel reply) {
    final tokens = AppThemeHost.of(context);
    final member = reply.member;
    final upMid = _detailState.dataOrNull?.owner?.mid;
    final isUp = upMid != null && (reply.mid == upMid || member?.mid == upMid);
    final grayStyle = TextStyle(
      fontSize: AppFontSizes.bodySmall,
      color: tokens.colors.onSurfaceVariant,
    );
    final rpid = reply.rpid;
    final subReplies = rpid != null ? _subReplies[rpid] : null;
    final subLoading = rpid != null && (_subLoading[rpid] ?? false);
    final subEnd = rpid != null && (_subEnd[rpid] ?? false);
    return _card(
      margin: const EdgeInsets.only(top: Style.sm),
      padding: const EdgeInsets.all(Style.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 评论用户头像（点击跳转空间）
              GestureDetector(
                onTap: () => _gotoMemberSpace(reply.mid ?? member?.mid),
                child: ClipOval(
                  child: NetworkImgLayer(
                    src: member?.avatar,
                    width: 38,
                    height: 38,
                    type: 'avatar',
                  ),
                ),
              ),
              const SizedBox(width: Style.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: GestureDetector(
                            onTap: () =>
                                _gotoMemberSpace(reply.mid ?? member?.mid),
                            child: Text(
                              member?.uname ?? '',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                fontSize: AppFontSizes.bodyLarge,
                                fontWeight: FontWeight.w600,
                                color: isUp
                                    ? biliPink
                                    : tokens.colors.onSurface,
                              ),
                            ),
                          ),
                        ),
                        if (isUp)
                          Container(
                            margin: const EdgeInsets.only(left: 6),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: biliPink.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(4),
                              border: Border.all(
                                color: biliPink.withValues(alpha: 0.35),
                                width: 0.6,
                              ),
                            ),
                            child: const Text(
                              'UP',
                              style: TextStyle(
                                fontSize: AppFontSizes.caption,
                                fontWeight: FontWeight.w600,
                                color: biliPink,
                                height: 1.1,
                              ),
                            ),
                          ),
                        if (member?.level case final lvl? when lvl > 0)
                          Container(
                            margin: const EdgeInsets.only(left: 4),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: tokens.colors.surfaceContainerHighest,
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: Text(
                              'LV$lvl',
                              style: TextStyle(
                                fontSize: AppFontSizes.caption,
                                fontWeight: FontWeight.bold,
                                color: tokens.colors.onSurfaceVariant,
                                height: 1.1,
                              ),
                            ),
                          ),
                        const Spacer(),
                        Text(_formatDate(reply.ctime), style: grayStyle),
                      ],
                    ),
                    const SizedBox(height: Style.xs),
                    ReplyContentView(
                      content: reply.content,
                      textStyle: tokens.text.bodyMedium?.copyWith(
                        fontSize: AppFontSizes.titleSmall,
                        height: 1.55,
                        color: tokens.colors.onSurface,
                      ),
                    ),
                    const SizedBox(height: Style.sm),
                    // 操作行：点赞 + 点踩 + UP主赞 + 回复 + 展开折叠。
                    // 互动入口统一套 Miuix 胶囊容器（整块可点击），图标/文本
                    // 字号 = 评论正文行高的 70%（14.5 × 1.55 × 0.7 ≈ 15.7）。
                    Wrap(
                      spacing: Style.sm,
                      runSpacing: Style.xs,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        CommentActionPill(
                          icon: AppIcons.like(active: reply.isLiked),
                          label: NumUtils.formatNum(reply.like),
                          fontSize: _kReplyActionFontSize,
                          color: reply.isLiked
                              ? biliPink
                              : tokens.colors.onSurfaceVariant,
                          onPressed: () => _toggleLikeReply(reply),
                        ),
                        CommentActionPill(
                          icon: AppIcons.dislike(active: reply.isDisliked),
                          fontSize: _kReplyActionFontSize,
                          color: reply.isDisliked
                              ? biliPink
                              : tokens.colors.onSurfaceVariant,
                          onPressed: () => _toggleDislikeReply(reply),
                        ),
                        if (reply.upAction?.like == true)
                          Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 4,
                              vertical: 1,
                            ),
                            decoration: BoxDecoration(
                              color: biliPink.withValues(alpha: 0.12),
                              borderRadius: BorderRadius.circular(3),
                            ),
                            child: const Text(
                              'UP主觉得很赞',
                              style: TextStyle(
                                fontSize: AppFontSizes.labelSmall,
                                color: biliPink,
                                fontWeight: FontWeight.w500,
                                height: 1.1,
                              ),
                            ),
                          ),
                        CommentActionPill(
                          icon: AppIcons.reply(),
                          label: '回复',
                          fontSize: _kReplyActionFontSize,
                          color: tokens.colors.onSurfaceVariant,
                          onPressed: () => _setReplyTarget(reply),
                        ),
                        if ((reply.rcount ?? 0) > 0)
                          CommentActionPill(
                            label: subReplies != null
                                ? '收起 ${reply.rcount}条回复'
                                : '展开 ${reply.rcount}条回复',
                            trailingIcon: subReplies != null
                                ? AppIcons.chevronUp()
                                : AppIcons.expandMore(),
                            fontSize: _kReplyActionFontSize,
                            color: tokens.colors.primary,
                            fontWeight: FontWeight.w500,
                            onPressed: () => _toggleSubReplies(reply),
                          ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
          // 楼中楼回复列表（独立背景圆角容器包覆）
          if (subReplies != null && subReplies.isNotEmpty) ...[
            const SizedBox(height: Style.sm),
            Container(
              margin: const EdgeInsets.only(left: 46),
              padding: const EdgeInsets.symmetric(
                horizontal: Style.md,
                vertical: Style.sm,
              ),
              decoration: BoxDecoration(
                color: tokens.colors.surfaceContainerHighest.withValues(
                  alpha: 0.45,
                ),
                borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (int i = 0; i < subReplies.length; i++) ...[
                    if (i > 0) ...[
                      const SizedBox(height: Style.xs),
                      MiuixHorizontalDivider(
                        thickness: 0.5,
                        color: tokens.colors.outlineVariant.withValues(
                          alpha: 0.2,
                        ),
                      ),
                      const SizedBox(height: Style.xs),
                    ],
                    _buildSubReplyTile(
                      subReplies[i],
                      reply,
                      upMid: upMid,
                      isLast: i == subReplies.length - 1,
                    ),
                  ],
                  if (subLoading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: Style.sm),
                      child: Center(
                        child: SizedBox(
                          width: 18,
                          height: 18,
                          child: AppProgressIndicator(strokeWidth: 2),
                        ),
                      ),
                    ),
                  if (!subEnd && !subLoading && subReplies.length >= 3)
                    Padding(
                      padding: const EdgeInsets.only(top: Style.xs),
                      child: MiuixButton(onPressed: () => _loadSubReplies(reply), child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon(AppIcons.expandMore(), size: appRowIconSize(context, 12)), const SizedBox(width: 6), Text(
                          '查看更多回复 ${reply.rcount != null ? "(${subReplies.length}/${reply.rcount})" : ""}',
                          style: const TextStyle(fontSize: AppFontSizes.bodySmall),
                        )])),
                    ),
                ],
              ),
            ),
          ],
        ],
      ),
    );
  }

  /// 楼中楼单条回复（两行独立展示：第1行头像/名称/身份/时间，第2行独立正文，第3行操作）。
  Widget _buildSubReplyTile(
    ReplyItemModel sub,
    ReplyItemModel root, {
    int? upMid,
    bool isLast = false,
  }) {
    final tokens = AppThemeHost.of(context);
    final isSubUp =
        upMid != null && (sub.mid == upMid || sub.member?.mid == upMid);
    final subMember = sub.member;
    final rootRpid = root.rpid;
    final subEnd = rootRpid != null && (_subEnd[rootRpid] ?? false);
    final subLoading = rootRpid != null && (_subLoading[rootRpid] ?? false);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // 第 1 行：头像 + 用户名 + 徽章 + 发布时间
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _gotoMemberSpace(sub.mid ?? subMember?.mid),
                child: ClipOval(
                  child: NetworkImgLayer(
                    src: subMember?.avatar,
                    width: 28,
                    height: 28,
                    type: 'avatar',
                  ),
                ),
              ),
              const SizedBox(width: Style.sm),
              Expanded(
                child: Row(
                  children: [
                    Flexible(
                      child: GestureDetector(
                        onTap: () =>
                            _gotoMemberSpace(sub.mid ?? subMember?.mid),
                        child: Text(
                          subMember?.uname ?? '',
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: TextStyle(
                            fontSize: AppFontSizes.bodyMedium,
                            fontWeight: FontWeight.w600,
                            color: isSubUp ? biliPink : tokens.colors.primary,
                          ),
                        ),
                      ),
                    ),
                    if (isSubUp)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: biliPink.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(3),
                          border: Border.all(
                            color: biliPink.withValues(alpha: 0.4),
                            width: 0.5,
                          ),
                        ),
                        child: const Text(
                          'UP',
                          style: TextStyle(
                            fontSize: AppFontSizes.caption,
                            fontWeight: FontWeight.w600,
                            color: biliPink,
                            height: 1.1,
                          ),
                        ),
                      ),
                    if (subMember?.level case final lvl? when lvl > 0)
                      Container(
                        margin: const EdgeInsets.only(left: 4),
                        padding: const EdgeInsets.symmetric(
                          horizontal: 3,
                          vertical: 1,
                        ),
                        decoration: BoxDecoration(
                          color: tokens.colors.surfaceContainerHighest,
                          borderRadius: BorderRadius.circular(3),
                        ),
                        child: Text(
                          'LV$lvl',
                          style: TextStyle(
                            fontSize: AppFontSizes.caption,
                            fontWeight: FontWeight.bold,
                            color: tokens.colors.onSurfaceVariant,
                            height: 1.1,
                          ),
                        ),
                      ),
                  ],
                ),
              ),
              Text(
                _formatDate(sub.ctime),
                style: TextStyle(
                  fontSize: AppFontSizes.labelMedium,
                  color: tokens.colors.onSurfaceVariant,
                ),
              ),
            ],
          ),
          // 第 2 行：回复正文（独立行展示，字体加大更清晰，行高宽松舒适）
          Padding(
            padding: const EdgeInsets.only(left: 36, top: 4, bottom: 4),
            child: ReplyContentView(
              content: sub.content,
              textStyle: tokens.text.bodyMedium?.copyWith(
                fontSize: AppFontSizes.bodyLarge,
                height: 1.5,
                color: tokens.colors.onSurface,
              ),
            ),
          ),
          // 第 3 行：操作栏（点赞 + 点踩 + UP主赞 + 回复 + 展开/收起回复）。
          // 末条回复在「回复」右侧补「展开回复 / 收起回复」：未加载完时两者并存，
          // 收起一次性折叠整串楼中楼；展开沿用现有分批加载能力。
          Padding(
            padding: const EdgeInsets.only(left: 36, bottom: 2),
            child: Wrap(
              spacing: Style.sm,
              runSpacing: Style.xs,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                CommentActionPill(
                  icon: AppIcons.like(active: sub.isLiked),
                  label: NumUtils.formatNum(sub.like),
                  fontSize: _kSubReplyActionFontSize,
                  color: sub.isLiked
                      ? biliPink
                      : tokens.colors.onSurfaceVariant,
                  onPressed: () => _toggleLikeReply(sub),
                ),
                CommentActionPill(
                  icon: AppIcons.dislike(active: sub.isDisliked),
                  fontSize: _kSubReplyActionFontSize,
                  color: sub.isDisliked
                      ? biliPink
                      : tokens.colors.onSurfaceVariant,
                  onPressed: () => _toggleDislikeReply(sub),
                ),
                if (sub.upAction?.like == true)
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 3,
                      vertical: 0.5,
                    ),
                    decoration: BoxDecoration(
                      color: biliPink.withValues(alpha: 0.12),
                      borderRadius: BorderRadius.circular(2),
                    ),
                    child: const Text(
                      'UP主觉得很赞',
                      style: TextStyle(
                        fontSize: AppFontSizes.labelSmall,
                        color: biliPink,
                        fontWeight: FontWeight.w500,
                        height: 1.1,
                      ),
                    ),
                  ),
                CommentActionPill(
                  icon: AppIcons.reply(),
                  label: '回复',
                  fontSize: _kSubReplyActionFontSize,
                  color: tokens.colors.onSurfaceVariant,
                  onPressed: () =>
                      _setReplyTarget(root, targetName: subMember?.uname),
                ),
                if (isLast && !subEnd)
                  CommentActionPill(
                    label: '展开回复',
                    trailingIcon: AppIcons.expandMore(),
                    fontSize: _kSubReplyActionFontSize,
                    color: tokens.colors.primary,
                    fontWeight: FontWeight.w500,
                    loading: subLoading,
                    onPressed: subLoading ? null : () => _loadSubReplies(root),
                  ),
                if (isLast)
                  CommentActionPill(
                    label: '收起回复',
                    trailingIcon: AppIcons.chevronUp(),
                    fontSize: _kSubReplyActionFontSize,
                    color: tokens.colors.primary,
                    fontWeight: FontWeight.w500,
                    onPressed: () => _collapseSubReplies(root),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 评论输入栏（默认给当前稿件发布一级评论）。
  /// [padding] 与所在列表的左右内边距一致，使输入栏宽度与评论卡片对齐；
  /// 顶部两角随卡片口径圆角化。
  /// [enabled]=false 时置灰（稿件信息加载中或失败态，无 aid 不可发评论）。
  Widget _buildCommentInputBar({
    bool enabled = true,
    String? disabledHint,
    EdgeInsetsGeometry padding = EdgeInsets.zero,
  }) {
    // B7 输入统一批：容器与骨架收敛到共享 CommentInputBar，此处仅做本页参数适配。
    return Padding(
      padding: padding,
      child: CommentInputBar(
        controller: _commentCtrl,
        focusNode: _commentFocus,
        sending: _sendingComment,
        enabled: enabled,
        borderRadius: BorderRadius.vertical(
          top: Radius.circular(AppShapes.miuix.small.x),
        ),
        onPressed: () async {
          // 点击输入框时检查登录态。
          if (!await LoginGuard.requireLogin(context)) return;
        },
        hintText: enabled
            ? (_replyHint ?? '发一条友善的评论吧~')
            : (disabledHint ?? '稿件不可用，暂无法评论'),
        suffix: _replyRoot != null
            ? MiuixIconButton(
                onPressed: _clearReplyTarget,
                child: AppIcon(AppIcons.clear(), size: 16),
              )
            : null,
        onSend: () => _sendComment(),
      ),
    );
  }

  /// 评论列表尾部：加载中 spinner / 失败重试 / 没有更多。
  Widget _buildReplyTrailer() {
    if (_loadingReplies) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: Style.lg),
        child: Center(
          child: SizedBox(
            width: 24,
            height: 24,
            child: AppProgressIndicator(strokeWidth: 2),
          ),
        ),
      );
    }
    if (_replyFailed) {
      return Center(
        child: MiuixTextButton('评论加载失败，点击重试', onPressed: _retryReplies),
      );
    }
    if (_replies.isEmpty) {
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Style.lg),
        child: Center(
          child: Text(
            '还没有评论',
            style: TextStyle(
              color: AppThemeHost.of(context).colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }
    if (_replyEnd) {
      final tokens = AppThemeHost.of(context);
      return Padding(
        padding: const EdgeInsets.symmetric(vertical: Style.lg),
        child: Center(
          child: Text(
            '没有更多评论',
            style: TextStyle(fontSize: AppFontSizes.bodySmall, color: tokens.colors.onSurfaceVariant),
          ),
        ),
      );
    }
    _maybeLoadMoreReplies();
    return const SizedBox.shrink();
  }

  // ─────────────────────────── 右栏（相关视频） ───────────────────────────

  /// 右栏（对标 BiliPai TabletSecondaryContent）：评论 (N) / 相关推荐双 Tab。
  /// 评论 Tab 含 最热/最新排序行 + 评论列表 + 底部输入栏；
  /// 稿件信息未就绪（Loading/Error）时评论 Tab 展示占位/不可用提示。
  Widget _buildRightColumn() {
    final replyCount =
        _replyTotal ?? _detailState.dataOrNull?.stat?.reply;
    // Tab 头/体改用 Miuix 轨道替身（AppTabBar + AppTabBody）。
    return Column(
      children: [
        AppTabBar(
          controller: _rightTabCtrl,
          tabs: [
            (Pref.demoMode || replyCount == null)
                ? '评论'
                : '评论 ${NumUtils.formatNum(replyCount)}',
            '相关推荐',
          ],
        ),
        Expanded(
          child: AppTabBody(
            controller: _rightTabCtrl,
            children: [_buildCommentTab(), _buildRelatedTab()],
          ),
        ),
      ],
    );
  }

  /// 评论 Tab（对标 BiliPai 平板评论页）：
  /// 最热/最新排序行 + 评论列表 + 底部输入栏。
  /// 稿件信息未就绪（无 aid）时评论不可用，展示占位提示。
  Widget _buildCommentTab() {
    if (_detailState.dataOrNull == null || Pref.demoMode) {
      if (Pref.demoMode || _detailState is Loading) {
        return Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(
                Style.sm,
                Style.xs,
                Style.sm,
                0,
              ),
              child: _buildCommentSortRow(),
            ),
            Expanded(
              child: Pref.demoMode
                  // 演示模式：本地演示评论（与正常模式一致的交互按钮，不发请求）。
                  ? ListView.builder(
                      controller: _commentScrollController,
                      padding: const EdgeInsets.fromLTRB(
                        Style.cardSpace,
                        Style.xs,
                        Style.safeSpace,
                        Style.md,
                      ),
                      itemCount: 8,
                      itemBuilder: (_, i) =>
                          _DemoReplyTile(bvid: widget.bvid, seed: i),
                    )
                  : ListView.builder(
                      controller: _commentScrollController,
                      padding: const EdgeInsets.fromLTRB(
                        Style.cardSpace,
                        Style.xs,
                        Style.safeSpace,
                        Style.md,
                      ),
                      itemCount: 4,
                      itemBuilder: (_, _) => _buildReplyTileSkeleton(),
                    ),
            ),
            _buildCommentInputBar(
              enabled: false,
              disabledHint: Pref.demoMode ? '演示模式' : '正在加载评论...',
              padding: const EdgeInsets.fromLTRB(
                Style.cardSpace,
                0,
                Style.safeSpace,
                0,
              ),
            ),
          ],
        );
      }
      return const AppEmptyState(title: '评论区不可用', subtitle: '稿件信息加载失败');
    }
    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(Style.sm, Style.xs, Style.sm, 0),
          child: _buildCommentSortRow(),
        ),
        Expanded(
          // B7-c5 反馈轮：观感统一（与其它页面同款自绘紧凑环）+ 回拉不滚内容，
          // 换回 AppRefreshIndicator；处理器仍保持「不清列表」，故反馈轮#2
          // 的「居中加载环与下拉指示器叠加」不会回退。
          child: AppRefreshIndicator(
            onRefresh: () async {
              final aid = _detailState.dataOrNull?.aid;
              if (aid == null) return;
              await _loadReplies(oid: aid, refresh: true);
            },
            child: _buildReplyListView(),
          ),
        ),
        _buildCommentInputBar(
          padding: const EdgeInsets.fromLTRB(
            Style.cardSpace,
            0,
            Style.safeSpace,
            0,
          ),
        ),
      ],
    );
  }

  /// 评论排序行（对标 BiliPai CommentSortHeader）：
  /// 最热(3) / 最新(2) 文本切换，选中项加粗强调。
  Widget _buildCommentSortRow() {
    final tokens = AppThemeHost.of(context);
    Widget sortBtn(String label, int mode) {
      final selected = _replyMode == mode;
      return MiuixPressable(
        onPressed: () => _switchReplyMode(mode),
        borderRadius: BorderRadius.circular(8),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
          child: Text(
            label,
            style: TextStyle(
              fontSize: AppFontSizes.bodyMedium,
              fontWeight: selected ? FontWeight.w600 : FontWeight.normal,
              color: selected
                  ? tokens.colors.onSurface
                  : tokens.colors.onSurfaceVariant,
            ),
          ),
        ),
      );
    }

    return Row(children: [sortBtn('最热', 3), sortBtn('最新', 2)]);
  }

  /// 评论列表（宽屏右栏 Tab 用；窄屏单列布局用 sliver 版）。
  /// 尾部统一交给 [_buildReplyTrailer]（spinner/重试/空态/到底）。
  Widget _buildReplyListView() {
    return ListView.builder(
      controller: _commentScrollController,
      // Clamping + AlwaysScrollable：短内容在顶端也能产生过卷通知，
      // 驱动 AppRefreshIndicator 的下拉位移（自绘环仍靠过卷/滚动通知驱动）。
      physics: const ClampingScrollPhysics(
        parent: AlwaysScrollableScrollPhysics(),
      ),
      padding: const EdgeInsets.fromLTRB(
        Style.cardSpace,
        Style.xs,
        Style.safeSpace,
        Style.md,
      ),
      itemCount: _replies.length + 1,
      itemBuilder: (context, index) {
        if (index == _replies.length) return _buildReplyTrailer();
        if (index == _replies.length - 1) _maybeLoadMoreReplies();
        return _buildReplyTile(_replies[index]);
      },
    );
  }

  /// 相关推荐 Tab（原右栏列表，Phase 7.6.5 的 [VideoCardH] 卡片不变）。
  Widget _buildRelatedTab() {
    return Padding(
      padding: const EdgeInsets.only(top: Style.sm),
      child: _buildRelatedBody(),
    );
  }

  /// 相关推荐列表主体（宽栏 Tab 与降级右栏共用）。
  Widget _buildRelatedBody() {
    // 演示模式：本地生成的横版占位卡片（可点击进入演示详情）。
    if (Pref.demoMode) {
      return ListView.separated(
        controller: _relatedScrollController,
        padding: const EdgeInsets.fromLTRB(
          Style.cardSpace,
          0,
          Style.safeSpace,
          Style.xxl * 2,
        ),
        itemCount: 6,
        separatorBuilder: (_, _) => const SizedBox(height: Style.sm),
        itemBuilder: (context, index) => DemoVideoCardH(
          seed: index,
          onTap: () => _openDemoVideo(context, index),
        ),
      );
    }
    return switch (_relatedState) {
      Loading() => _buildRightSkeleton(),
      Error(:final errMsg) => _buildError(errMsg, _loadRelated),
      Success(:final response) =>
        response.isEmpty
            ? const AppEmptyState(title: '暂无相关推荐', subtitle: '换个视频看看吧')
            : ListView.separated(
                controller: _relatedScrollController,
                padding: const EdgeInsets.fromLTRB(
                  Style.cardSpace,
                  0,
                  Style.safeSpace,
                  Style.xxl * 2,
                ),
                itemCount: response.length,
                separatorBuilder: (_, _) => const SizedBox(height: Style.sm),
                itemBuilder: (context, index) =>
                    _buildRelatedTile(response[index]),
              ),
    };
  }

  /// 相关推荐卡片（宽栏列表与窄屏 sliver 段落共用）。
  Widget _buildRelatedTile(RelatedVideoItem item) {
    final bvid = item.bvid;
    final heroTag = bvid != null ? 'related_$bvid' : null;
    return VideoCardH(
      videoItem: item,
      heroTag: heroTag,
      coverWidth: 150,
      showStat: false,
      onTap: bvid == null
          ? null
          : () {
              Navigator.push(
                context,
                AppRoute(
                  builder: (_) => VideoDetailPage(
                    bvid: bvid,
                    cover: item.pic,
                    heroTag: heroTag,
                  ),
                ),
              );
            },
    );
  }

  /// 相关推荐 sliver 段落（窄屏单列布局追加在左栏滚动视图尾部，
  /// 数据复用 [_relatedState]，不重新请求）。
  List<Widget> _buildRelatedSlivers() {
    final tokens = AppThemeHost.of(context);
    return [
      SliverPadding(
        padding: const EdgeInsets.fromLTRB(
          Style.safeSpace,
          Style.lg,
          Style.safeSpace,
          Style.sm,
        ),
        sliver: SliverToBoxAdapter(
          child: Text(
            '相关推荐',
            style: tokens.text.titleMedium?.copyWith(
              fontWeight: FontWeight.w600,
            ),
          ),
        ),
      ),
      switch (_relatedState) {
        Loading() => SliverPadding(
          padding: const EdgeInsets.symmetric(horizontal: Style.safeSpace),
          sliver: SliverList.separated(
            itemCount: 6,
            separatorBuilder: (_, _) => const SizedBox(height: Style.sm),
            itemBuilder: (context, index) => _buildRelatedSkeletonItem(),
          ),
        ),
        Error(:final errMsg) => SliverToBoxAdapter(
          child: SizedBox(
            height: 240,
            child: _buildError(errMsg, _loadRelated),
          ),
        ),
        Success(:final response) =>
          response.isEmpty
              ? const SliverToBoxAdapter(
                  child: AppEmptyState(title: '暂无相关推荐', subtitle: '换个视频看看吧'),
                )
              : SliverPadding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: Style.safeSpace,
                  ),
                  sliver: SliverList.separated(
                    itemCount: response.length,
                    separatorBuilder: (_, _) =>
                        const SizedBox(height: Style.sm),
                    itemBuilder: (context, index) =>
                        _buildRelatedTile(response[index]),
                  ),
                ),
      },
      // 尾部留白，与左栏原有底部间距对齐。
      const SliverToBoxAdapter(child: SizedBox(height: Style.xxl * 2)),
    ];
  }

  /// 相关推荐骨架单项（宽栏 [_buildRightSkeleton] 与窄屏 sliver 共用）。
  Widget _buildRelatedSkeletonItem() {
    return const VideoCardHSkeleton(coverWidth: 150, inCard: true);
  }

  // ─────────────────────────── 局部骨架屏 / 错误态 ───────────────────────────

  /// 演示模式：打开本地演示视频详情（不拉取云端数据）。
  void _openDemoVideo(BuildContext context, int index) {
    Navigator.push(
      context,
      AppRoute(builder: (_) => VideoDetailPage(bvid: 'BV1demo$index')),
    );
  }

  /// 演示模式：信息区 —— 标题/UP 灰色占位，互动行使用随机数据（可双击编辑）。
  Widget _buildInfoSectionDemo() {
    final bvid = widget.bvid;
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const SkeletonLine(width: double.infinity, height: 18),
          const SizedBox(height: 6),
          const SkeletonLine(width: 220, height: 18),
          const SizedBox(height: Style.sm),
          Row(
            children: [
              const SkeletonCircle(size: 40),
              const SizedBox(width: Style.md),
              Expanded(
                child: Row(
                  children: [
                    AppIcon(
                      AppIcons.profile(),
                      size: appRowIconSize(context, 13),
                      color: AppThemeHost.of(context).colors.onSurfaceVariant,
                    ),
                    const SizedBox(width: 6),
                    Text(
                      kDemoDisplayName,
                      style: TextStyle(
                        fontSize: AppFontSizes.bodyMedium,
                        color: AppThemeHost.of(context).colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              MiuixButton(onPressed: () {}, child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon(AppIcons.add(), size: appRowIconSize(context, 13)), const SizedBox(width: 6), Text(
                  DemoOverrides.count('demo.followbtn.$bvid', min: 0, max: 1) ==
                          1
                      ? '已关注'
                      : '关注',
                  style: const TextStyle(fontSize: AppFontSizes.bodyMedium),
                )])),
            ],
          ),
          const SizedBox(
            height: Style.xl,
            child: Center(child: MiuixHorizontalDivider()),
          ),
          VideoActionRow(
            stat: null,
            hasLike:
                DemoOverrides.count('demo.like.$bvid', min: 0, max: 1) == 1,
            hasDislike: false,
            coinNum: DemoOverrides.count('demo.coin.$bvid', min: 0, max: 3),
            hasFav: DemoOverrides.count('demo.fav.$bvid', min: 0, max: 1) == 1,
            inWatchLater: false,
            onLike: () {},
            onTriple: () {},
            onCoin: (_) {},
            onDislike: () {},
            onFav: (_) {},
            onShare: () {},
            onWatchLater: () {},
          ),
        ],
      ),
    );
  }

  /// 演示模式：简介区 —— 灰色静态占位。
  Widget _buildDescSectionDemo() {
    return _card(
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SkeletonLine(width: 80, height: 14),
          SizedBox(height: Style.sm),
          SkeletonLine(width: double.infinity, height: 12),
          SizedBox(height: 6),
          SkeletonLine(width: double.infinity, height: 12),
          SizedBox(height: 6),
          SkeletonLine(width: 240, height: 12),
        ],
      ),
    );
  }

  /// 演示模式：标签区 —— 灰色胶囊占位。
  Widget _buildTagsSectionDemo() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Style.sm),
      child: Wrap(
        spacing: Style.sm,
        runSpacing: Style.sm,
        children: List.generate(
          4,
          (i) => const SkeletonBox(
            width: 64,
            height: 24,
            borderRadius: BorderRadius.all(Radius.circular(100)),
          ),
        ),
      ),
    );
  }

  /// 视频信息区局部骨架：卡片外壳、关注按钮与六键互动行以最终静态样式常驻，
  /// 仅标题文本、数据行与 UP 资料展示 Shimmer 占位。
  Widget _buildInfoSectionSkeleton() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Skeleton(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                SkeletonLine(width: double.infinity, height: 18),
                SizedBox(height: 6),
                SkeletonLine(width: 220, height: 18),
              ],
            ),
          ),
          const SizedBox(height: Style.sm),
          const Skeleton(
            child: Row(
              children: [
                SkeletonLine(width: 44, height: 12),
                SizedBox(width: Style.md),
                SkeletonLine(width: 44, height: 12),
                SizedBox(width: Style.md),
                SkeletonLine(width: 44, height: 12),
              ],
            ),
          ),
          const SizedBox(height: Style.md),
          Row(
            children: [
              const Skeleton(child: SkeletonCircle(size: 40)),
              const SizedBox(width: Style.md),
              const Expanded(
                child: Skeleton(child: SkeletonLine(width: 100, height: 14)),
              ),
              MiuixButton(onPressed: null, child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon(AppIcons.add(), size: appRowIconSize(context, 13)), const SizedBox(width: 6), const Text('关注', style: TextStyle(fontSize: AppFontSizes.bodyMedium))])),
            ],
          ),
          const SizedBox(
            height: Style.xl,
            child: Center(child: MiuixHorizontalDivider()),
          ),
          VideoActionRow(
            stat: null,
            hasLike: false,
            hasDislike: false,
            coinNum: 0,
            hasFav: false,
            inWatchLater: null,
            onLike: () {},
            onTriple: () {},
            onCoin: (_) {},
            onDislike: () {},
            onFav: (_) {},
            onShare: () {},
            onWatchLater: () {},
          ),
        ],
      ),
    );
  }

  /// 简介区局部骨架：卡片容器常驻，仅内部文本呈现 3 行骨架占位。
  Widget _buildDescSectionSkeleton() {
    return _card(
      margin: const EdgeInsets.only(top: Style.md),
      child: const Skeleton(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonLine(width: double.infinity, height: 13),
            SizedBox(height: 6),
            SkeletonLine(width: 260, height: 13),
            SizedBox(height: 6),
            SkeletonLine(width: 180, height: 13),
          ],
        ),
      ),
    );
  }

  /// 评论区分组标题骨架：常驻评论标题与最热/最新排序切换按钮。
  Widget _buildReplyHeaderSkeleton() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(
        Style.xs,
        Style.lg,
        Style.xs,
        Style.sm,
      ),
      child: Row(
        children: [
          Text(
            '评论',
            style: AppThemeHost.of(
              context,
            ).text.titleMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          const Spacer(),
          _buildCommentSortRow(),
        ],
      ),
    );
  }

  /// 单项评论局部骨架：卡片容器常驻，仅头像与评论文本行显示 Shimmer 动画。
  Widget _buildReplyTileSkeleton() {
    return _card(
      margin: const EdgeInsets.only(top: Style.sm),
      padding: const EdgeInsets.all(Style.md),
      child: const Skeleton(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SkeletonCircle(size: 38),
            SizedBox(width: Style.md),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonLine(width: 90, height: 14),
                  SizedBox(height: 8),
                  SkeletonLine(width: double.infinity, height: 13),
                  SizedBox(height: 6),
                  SkeletonLine(width: 180, height: 13),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildRightSkeleton() {
    return ListView.separated(
      controller: _relatedScrollController,
      padding: const EdgeInsets.fromLTRB(
        Style.cardSpace,
        0,
        Style.safeSpace,
        Style.xxl * 2,
      ),
      itemCount: 6,
      separatorBuilder: (_, _) => const SizedBox(height: Style.sm),
      itemBuilder: (context, index) => _buildRelatedSkeletonItem(),
    );
  }

  Widget _buildError(String? errMsg, VoidCallback onRetry) {
    final tokens = AppThemeHost.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(
            AppIcons.loadFailed(),
            size: 48,
            color: tokens.colors.onSurfaceVariant,
          ),
          const SizedBox(height: Style.lg),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: Style.xl),
            child: Text(
              errMsg ?? '加载失败',
              textAlign: TextAlign.center,
              style: TextStyle(color: tokens.colors.onSurfaceVariant),
            ),
          ),
          const SizedBox(height: Style.xl),
          MiuixButton(onPressed: onRetry, child: const Text('点击重试')),
        ],
      ),
    );
  }

  // ─────────────────────────── 工具 ───────────────────────────

  /// BiliPai 风格圆角卡片容器（扁平、无阴影）。
  Widget _card({
    required Widget child,
    EdgeInsetsGeometry padding = const EdgeInsets.all(Style.lg),
    EdgeInsetsGeometry margin = EdgeInsets.zero,
  }) {
    return Container(
      margin: margin,
      padding: padding,
      decoration: BoxDecoration(
        color: AppThemeHost.of(context).colors.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
      ),
      child: child,
    );
  }

  /// unix 秒 → 'YYYY-MM-DD HH:mm'。
  static String _formatDate(int? seconds) {
    if (seconds == null || seconds <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(seconds * 1000);
    String pad(int v) => v.toString().padLeft(2, '0');
    return '${dt.year}-${pad(dt.month)}-${pad(dt.day)} '
        '${pad(dt.hour)}:${pad(dt.minute)}';
  }
}

/// 稿件作者关注按钮：
/// - 未关注状态：默认显示“关注”，鼠标悬浮显示“开始关注”。
/// - 已关注状态：默认显示“已关注”，鼠标悬浮显示“取消关注”，点击取消关注。
class _AuthorFollowButton extends StatefulWidget {
  final bool isFollowed;
  final bool isLoading;
  final VoidCallback onPressed;

  const _AuthorFollowButton({
    required this.isFollowed,
    required this.isLoading,
    required this.onPressed,
  });

  @override
  State<_AuthorFollowButton> createState() => _AuthorFollowButtonState();
}

class _AuthorFollowButtonState extends State<_AuthorFollowButton> {
  bool _isHovered = false;

  @override
  Widget build(BuildContext context) {
    final cs = AppThemeHost.of(context).colors;

    final String label;
    final IconData icon;
    final Color? color;

    if (!widget.isFollowed) {
      label = _isHovered ? '开始关注' : '关注';
      icon = AppIcons.add();
      color = _isHovered ? cs.primary : null;
    } else {
      if (_isHovered) {
        label = '取消关注';
        icon = AppIcons.clear();
        color = AppColors.red;
      } else {
        label = '已关注';
        icon = AppIcons.check();
        color = cs.onSurfaceVariant;
      }
    }

    return MouseRegion(
      onEnter: (_) => setState(() => _isHovered = true),
      onExit: (_) => setState(() => _isHovered = false),
      child: AppTooltip(
        message: widget.isFollowed ? '点击取消关注' : '点击关注',
        child: MiuixButton(
          onPressed: widget.isLoading ? null : _handleTap,
          child: Row(mainAxisSize: MainAxisSize.min, children: [widget.isLoading
              ? SizedBox(
                  width: 14,
                  height: 14,
                  child: AppProgressIndicator(
                    strokeWidth: 2,
                    color: color ?? cs.primary,
                  ),
                )
              : AppIcon(icon, size: appRowIconSize(context, 13), color: color), const SizedBox(width: 6), Text(
            label,
            style: TextStyle(
              fontSize: AppFontSizes.bodyMedium,
              color: color,
              fontWeight: widget.isFollowed
                  ? FontWeight.w600
                  : FontWeight.normal,
            ),
          )]),
        ),
      ),
    );
  }

  /// 点击入口：未关注直接关注；已关注先弹取消确认 droplist（防误触）。
  void _handleTap() {
    if (widget.isFollowed) {
      showFollowCancelMenu(
        triggerContext: context,
        cancelLabel: '取消关注',
        onConfirm: widget.onPressed,
      );
    } else {
      widget.onPressed();
    }
  }
}

/// 「选集」弹层（交互对齐「添加到收藏夹」弹层）：
/// 顶部搜索框 + 宫格（行列）展示全部分P，点击即切换到对应分P。
///
/// 分P 标题来自稿件详情（view API 全量返回），搜索为**本地标题索引过滤**，
/// 不依赖云端搜索接口。
class _PageSelectorSheet extends StatefulWidget {
  const _PageSelectorSheet({
    required this.pages,
    required this.currentCid,
    required this.onSelect,
  });

  final List<VideoPage> pages;
  final int? currentCid;
  final ValueChanged<int> onSelect;

  @override
  State<_PageSelectorSheet> createState() => _PageSelectorSheetState();
}

class _PageSelectorSheetState extends State<_PageSelectorSheet> {
  final TextEditingController _searchController = TextEditingController();
  final ScrollController _scrollController = AppScrollController();
  String _query = '';

  /// 首次布局后定位当前分P 只做一次（搜索过滤不触发定位）。
  bool _didInitialScroll = false;

  @override
  void dispose() {
    _searchController.dispose();
    _scrollController.dispose();
    super.dispose();
  }

  /// 本地标题索引：按 `P序号 + 分P标题` 进行大小写不敏感匹配。
  List<({int index, VideoPage page})> get _filtered {
    final q = _query.toLowerCase();
    final result = <({int index, VideoPage page})>[];
    for (var i = 0; i < widget.pages.length; i++) {
      final page = widget.pages[i];
      final title =
          'p${page.page ?? i + 1} ${(page.part ?? '').trim()}'.toLowerCase();
      if (q.isEmpty || title.contains(q)) {
        result.add((index: i, page: page));
      }
    }
    return result;
  }

  void _select(int index) {
    Navigator.of(context).pop();
    widget.onSelect(index);
  }

  /// 首次布局后把当前分P 滚到可视区。
  ///
  /// 宫格懒构建（GridView.builder），远处项的 GlobalKey 尚未建立，
  /// 故按列数/行高估算目标行偏移，直接跳转。
  void _scheduleInitialScroll(
    double maxWidth,
    List<({int index, VideoPage page})> filtered,
  ) {
    if (_didInitialScroll) return;
    _didInitialScroll = true;
    final selectedIndex = filtered.indexWhere(
      (e) => e.page.cid == widget.currentCid,
    );
    if (selectedIndex <= 0) return;
    final usable = maxWidth - Style.md * 2;
    if (usable <= 0) return;
    // 与 SliverGridDelegateWithMaxCrossAxisExtent 相同的列数算法。
    final columns = (usable / (240 + Style.sm))
        .ceil()
        .clamp(1, filtered.length)
        .toInt();
    final row = selectedIndex ~/ columns;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scrollController.hasClients) return;
      final position = _scrollController.position;
      final target =
          (row * (52 + Style.sm) + 26 - position.viewportDimension * 0.35)
              .clamp(0.0, position.maxScrollExtent);
      _scrollController.jumpTo(target);
    });
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final filtered = _filtered;
    return Container(
      constraints: const BoxConstraints(maxHeight: 500),
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          MiuixSmallTopAppBar(title: '选集'),
          // 搜索框：与「添加到收藏夹」弹层同款，仅做本地分P 标题过滤。
          Padding(
            padding: const EdgeInsets.fromLTRB(
              Style.md,
              Style.sm,
              Style.md,
              Style.xs,
            ),
            child: AppCapsuleTextField(
              controller: _searchController,
              hint: '搜索分P',
              prefix: AppIcon(AppIcons.search(), size: 20),
              fillColor: cs.surfaceContainerHighest.withValues(alpha: 0.5),
              onChanged: (v) => setState(() => _query = v.trim()),
            ),
          ),
          Expanded(
            child: filtered.isEmpty
                ? Center(
                    child: Text(
                      _query.isEmpty ? '暂无分P' : '未找到分P',
                      style: TextStyle(color: cs.onSurfaceVariant),
                    ),
                  )
                : LayoutBuilder(
                    builder: (context, constraints) {
                      _scheduleInitialScroll(constraints.maxWidth, filtered);
                      return AppScrollBar(
                        controller: _scrollController,
                        forceLane: true,
                        child: GridView.builder(
                          controller: _scrollController,
                          padding: const EdgeInsets.fromLTRB(
                            Style.md,
                            Style.xs,
                            Style.md,
                            Style.md,
                          ),
                          gridDelegate:
                              const SliverGridDelegateWithMaxCrossAxisExtent(
                                maxCrossAxisExtent: 240,
                                mainAxisExtent: 52,
                                crossAxisSpacing: Style.sm,
                                mainAxisSpacing: Style.sm,
                              ),
                          itemCount: filtered.length,
                          itemBuilder: (context, i) {
                            final entry = filtered[i];
                            final page = entry.page;
                            final index = entry.index;
                            final selected = page.cid == widget.currentCid;
                            final part = (page.part ?? '').trim();
                            return MiuixPressable(
                              onPressed: () => _select(index),
                              feedbackType: MiuixPressFeedbackType.sink,
                              sinkAmount: 0.98,
                              borderRadius: BorderRadius.circular(
                                AppShapes.miuix.small.x,
                              ),
                              child: Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: Style.md,
                                  vertical: Style.sm,
                                ),
                                decoration: BoxDecoration(
                                  color: selected
                                      ? cs.primaryContainer
                                      : cs.surfaceContainerHighest.withValues(
                                          alpha: 0.45,
                                        ),
                                  borderRadius: BorderRadius.circular(
                                    AppShapes.miuix.small.x,
                                  ),
                                ),
                                child: Row(
                                  children: [
                                    Text(
                                      'P${page.page ?? index + 1}',
                                      style: TextStyle(
                                        fontSize: AppFontSizes.bodySmall,
                                        fontWeight: FontWeight.w600,
                                        color: selected
                                            ? cs.primary
                                            : cs.onSurfaceVariant,
                                      ),
                                    ),
                                    const SizedBox(width: Style.sm),
                                    Expanded(
                                      child: Text(
                                        part.isEmpty
                                            ? '第 ${index + 1} P'
                                            : part,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: TextStyle(
                                          fontSize: AppFontSizes.bodyMedium,
                                          fontWeight: selected
                                              ? FontWeight.w600
                                              : FontWeight.normal,
                                          color: selected
                                              ? cs.onPrimaryContainer
                                              : cs.onSurface,
                                        ),
                                      ),
                                    ),
                                    const SizedBox(width: Style.sm),
                                    Text(
                                      DurationUtils.formatDuration(
                                        page.duration,
                                      ),
                                      style: TextStyle(
                                        fontSize: AppFontSizes.labelMedium,
                                        color: selected
                                            ? cs.onPrimaryContainer.withValues(
                                                alpha: 0.7,
                                              )
                                            : cs.onSurfaceVariant,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            );
                          },
                        ),
                      );
                    },
                  ),
          ),
          Container(
            height: 0.5,
            color: cs.outlineVariant.withValues(alpha: 0.3),
          ),
          Padding(
            padding: const EdgeInsets.all(Style.md),
            child: Row(
              children: [
                Expanded(
                  child: MiuixButton(
                    onPressed: () => Navigator.of(context).pop(),
                    child: const Text('关闭'),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
