import 'dart:convert';
import 'dart:async';
import 'dart:math' as math;

import 'package:flutter_miuix/miuix.dart' show MiuixIconButton, MiuixPressFeedbackType, MiuixPressable;
import 'package:flutter/rendering.dart' show ScrollCacheExtent;
import 'package:flutter/widgets.dart';

import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/app_top_bar_surface.dart';
import 'package:winwin/common/widgets/miuix_frosted_surface.dart';
import 'package:winwin/common/widgets/comment/comment_input_bar.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/video_card/video_card_adapter.dart';
import 'package:winwin/common/widgets/video_card/video_card_v.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/storage/storage.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/msg.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/pages/whisper/msg_feed/msg_feed_page.dart' show MsgFeedAvatar;
import 'package:winwin/pages/whisper/session/message_preview_parser.dart';
import 'package:winwin/pages/whisper/session/session_account_resolver.dart';
import 'package:winwin/pages/whisper/session/session_read_state.dart';
import 'package:winwin/services/video_card_meta_service.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/id_utils.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/global_back_button.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/ui/components/app_selectable_text.dart';
import 'package:winwin/ui/components/hover_container.dart';

/// 聊天详情入口（阶段 D）。
///
/// 蓝本：BiliPai `ChatScreen` + `ChatViewModel`。
/// sessionMsg 历史（API 返回 newest-first，reversed 为 oldest-first 存储）；
/// ListView reverse:true 渲染，向最旧端滚动分页补历史。
///
/// 未读浏览（2026-12-08）：
/// - 进入带未读的会话时，以会话的 `ack_seqno` 为已读水位，定位到**首条未读**
///   消息（即“上次浏览位置”），而不是直接跳最新；
/// - 消息卡片**完整进入可读视口**（顶部避开浮动顶栏、底部避开列表内距）即
///   视为已读：首屏默认展示的整卡同样计入，不必等用户先滚动；只露出上/下
///   一角的卡片不计，避免“边缘擦过”消耗未读；
/// - 已读进度经 [SessionReadState] 广播给会话列表，气泡按“剩余未读数”实时递减；
/// - 服务端 ack 做 500ms 防抖，退出页面时补发，保证下次进入（含重启后
///   get_sessions 返回的 ack_seqno）能继续从上次位置浏览。
/// sendTextMsg 发送后刷新并整体标记已读。
void showChatDetailPage(
  BuildContext context, {
  required int talkerId,
  int sessionType = 1,
  String? peerName,
  String? peerAvatar,
  int unreadCount = 0,
  int ackSeqno = 0,
  int maxSeqno = 0,
}) {
  Navigator.of(context).push(
    AppRoute<void>(
      builder: (_) => ChatDetailPage(
        talkerId: talkerId,
        sessionType: sessionType,
        peerName: peerName,
        peerAvatar: peerAvatar,
        unreadCount: unreadCount,
        ackSeqno: ackSeqno,
        maxSeqno: maxSeqno,
      ),
    ),
  );
}

class ChatDetailPage extends StatefulWidget {
  const ChatDetailPage({
    super.key,
    required this.talkerId,
    this.sessionType = 1,
    this.peerName,
    this.peerAvatar,
    this.unreadCount = 0,
    this.ackSeqno = 0,
    this.maxSeqno = 0,
  });

  final int talkerId;
  final int sessionType;

  /// 对方昵称 / 头像（会话列表行透传，供页内顶栏复用）。
  ///
  /// 为空时回退到 [SessionAccountResolver] 的进程内缓存（同一份解析结果）。
  final String? peerName;
  final String? peerAvatar;

  /// 进入时的未读上下文（会话列表行透传）：剩余未读数、已读水位、最新 seqno。
  final int unreadCount;
  final int ackSeqno;
  final int maxSeqno;

  @override
  State<ChatDetailPage> createState() => _ChatDetailPageState();
}

class _ChatDetailPageState extends State<ChatDetailPage> {
  final List<Map<String, dynamic>> _messages = []; // oldest-first
  final ScrollController _scrollCtrl = AppScrollController();
  final TextEditingController _inputCtrl = TextEditingController();
  int? _minSeqno;
  bool _hasMore = true;
  bool _loading = true;
  bool _loadingMore = false;
  bool _sending = false;
  String? _error;

  // ── 未读浏览（增量已读，2026-12-08） ─────────────────────────────────
  /// 包裹消息列表的 Key（可见性探测时取视口矩形）。
  final GlobalKey _listKey = GlobalKey();

  /// 定位锚点的 Key：挂载在“未读块之上的最后一条消息”（没有则退化为首条未读）。
  final GlobalKey _anchorKey = GlobalKey();

  /// 其余未读消息（peer、非系统提示）的 Key：按 seqno 索引，滚动时探测可见性。
  final Map<int, GlobalKey> _unreadKeys = {};

  /// 进入时的未读上下文（会话列表下传）。
  late final int _initialUnread;
  late int _readFloor;

  /// 已读进度（服务端 ack_seqno 口径）与当前会话已知最新 seqno。
  late int _readProgress;
  late int _sessionMaxSeqno;

  /// 是否启用增量已读：进入时有未读且能确定已读水位。
  /// 全部未读浏览完 / 走整体已读兜底后置 false，避免旧未读上下文继续干扰。
  late bool _incrementalRead;

  /// 本次进入的首条未读 seqno（用于可见性探测的门槛）。
  int? _firstUnreadSeqno;

  /// 定位锚点 seqno：滚动到它，未读消息紧随其下（= 上次浏览位置）。
  int? _positionAnchorSeqno;

  /// 初次定位时最多自动补拉的历史页数（防止超大未读会话无限翻页）。
  static const int _maxInitialBoundaryPages = 20;

  /// 是否正在为首次进入补拉历史以寻找未读边界。
  bool _resolvingInitialPosition = false;

  /// 定位期间放大 cacheExtent，确保目标项已构建；定位完成后恢复默认。
  bool _positioningUnread = false;
  int _positionRetries = 0;
  bool _oldestJumpTried = false;
  bool _approxJumpTried = false;

  /// 首条未读定位是否已完成。完成前不做可见性探测——否则按默认 pixels=0
  /// 的“最新消息”视口会先把最新未读记成已读。
  bool _readPositionReady = false;

  /// 已加载的未读候选（seqno → 消息；仅对端、非系统提示，用于计算剩余未读）。
  final Map<int, Map<String, dynamic>> _unreadBySeqno = {};

  bool _readSyncScheduled = false;
  bool _initialLoadHandled = false;
  bool _loggedFirstProgress = false;
  Timer? _ackDebounce;
  int _ackedSeqno = 0;

  /// 顶栏左缘 = 壳层返回按钮右缘（[GlobalBackButton.defaultLeft] +
  /// [GlobalBackButton.boxSize]）+ [Style.sm] 安全间隙（= 58）。
  ///
  /// 与按钮**并列**而非压在其上：二者同一高度带、同一毛玻璃材质、同一圆角半径。
  static const double _headerLeft =
      GlobalBackButton.defaultLeft + GlobalBackButton.boxSize + Style.sm;

  /// 顶栏下沿（= 返回按钮同带：`defaultTop` + `boxSize` = 46），作消息列表的
  /// 顶部避让基准（顶栏高度恒为 [GlobalBackButton.boxSize]，无需实测）。
  static const double _headerBottom =
      GlobalBackButton.defaultTop + GlobalBackButton.boxSize;

  /// 已读判定的顶部阈值：可读视口从浮动顶栏下沿 + 列表内距开始。
  ///
  /// 消息卡片从顶栏**后方**穿过时会被毛玻璃遮住，被遮住的部分不算“看到”；
  /// 卡片顶边必须完整越过该阈值才计入已读。
  static const double _readableTopInset = _headerBottom + Style.sm;

  /// 已读判定的底部阈值：可读视口在列表底部内距之上结束。
  ///
  /// 卡片底边必须完整落在输入条之上（不被视口下沿裁切）才计入已读。
  static const double _readableBottomInset = Style.sm;

  /// 已读边距判定的像素取整容差。
  static const double _readEdgeTolerance = 1;

  /// 顶栏兜底解析用的最小会话 Map（命中 [SessionAccountResolver] 进程内缓存）。
  Map<String, dynamic> get _peerSession => {
        'talker_id': widget.talkerId,
        'session_type': widget.sessionType,
      };

  String get _peerName {
    final name = widget.peerName?.trim() ?? '';
    if (name.isNotEmpty) return name;
    return SessionAccountResolver.displayName(_peerSession);
  }

  String get _peerAvatar {
    final avatar = widget.peerAvatar ?? '';
    if (avatar.isNotEmpty) return avatar;
    return SessionAccountResolver.displayAvatar(_peerSession);
  }

  /// 顶栏身份簇（头像 + 昵称）是否可点击进入对方用户空间。
  ///
  /// 仅用户会话（session_type=1）且 talkerId 有效：粉丝团 / 系统会话的
  /// `talker_id` 是群或系统 id 而非用户 mid；演示态会话 `talker_id=0`。
  bool get _canOpenPeerSpace =>
      widget.sessionType == 1 && widget.talkerId > 0;

  /// 打开对方用户空间（对齐上游 BiliPai `ChatScreen`：标题与头像均可点）。
  void _openPeerSpace() {
    if (!_canOpenPeerSpace) return;
    Navigator.of(context).push(
      AppRoute(builder: (_) => MemberSpacePage(mid: widget.talkerId)),
    );
  }

  @override
  void initState() {
    super.initState();
    _initialUnread = widget.unreadCount;
    _sessionMaxSeqno = widget.maxSeqno;
    _readFloor = widget.ackSeqno > 0 ? widget.ackSeqno : 0;
    // 本地兜底：云端 ack_seqno 未及时返回（弱网/写失败）时，仍能记住
    // 本机上次浏览到哪条；取本地与服务端的较大值作为已读水位。
    final localRead = _readLocalReadSeqno();
    if (localRead > _readFloor) _readFloor = localRead;
    if (_readFloor > _sessionMaxSeqno) _sessionMaxSeqno = _readFloor;
    _readProgress = _readFloor;
    // acked 记录“服务端已确认”的水位（不含本地缓存）；本地领先时进页后会补一次 ack。
    _ackedSeqno = widget.ackSeqno > 0 ? widget.ackSeqno : 0;
    _incrementalRead =
        !Pref.demoMode && _initialUnread > 0 && _readFloor > 0;
    _scrollCtrl.addListener(_onScroll);
    _load(refresh: true);
  }

  @override
  void dispose() {
    _ackDebounce?.cancel();
    _saveLocalReadSeqno(_readProgress);
    if (_readProgress > _ackedSeqno) {
      AppLogger.w(
        'ChatDetailPage',
        'exit talker=${widget.talkerId} progress=$_readProgress '
            'acked=$_ackedSeqno pendingFlush=true',
      );
      unawaited(_flushServerAck());
    }
    _scrollCtrl.dispose();
    _inputCtrl.dispose();
    super.dispose();
  }

  /// 本地已读位置存储 key（按账号 + 会话隔离）。
  static String _localReadKey(int mid, int sessionType, int talkerId) =>
      'chatReadSeqno:$mid:$sessionType:$talkerId';

  int _readLocalReadSeqno() {
    try {
      final value = GStorage.localCache.get(
        _localReadKey(Accounts.main.mid, widget.sessionType, widget.talkerId),
      );
      final seq = value is num
          ? value.toInt()
          : int.tryParse('${value ?? ''}') ?? 0;
      if (seq <= 0) return 0;
      // 本地水位超过会话最新 seqno（消息被删/换号脏数据）时夹回。
      if (_sessionMaxSeqno > 0 && seq > _sessionMaxSeqno) {
        return _sessionMaxSeqno;
      }
      return seq;
    } catch (_) {
      return 0;
    }
  }

  void _saveLocalReadSeqno(int seqno) {
    if (seqno <= 0) return;
    try {
      final key = _localReadKey(
        Accounts.main.mid,
        widget.sessionType,
        widget.talkerId,
      );
      final prev = GStorage.localCache.get(key);
      final prevSeq = prev is num
          ? prev.toInt()
          : int.tryParse('${prev ?? ''}') ?? 0;
      if (seqno > prevSeq) GStorage.localCache.put(key, seqno);
    } catch (_) {}
  }

  Future<void> _load({bool refresh = false}) async {
    // 项目约定：触碰网络前等待 bootstrap（幂等），防 dio 未初始化。
    await ensureBootstrap();
    if (refresh) {
      _hasMore = true;
      _messages.clear();
      // 首次加载之后再次刷新（发送消息等）代表用户已回到最新消息处：
      // 结束增量浏览，避免旧未读上下文继续参与可见性探测。
      if (_initialLoadHandled) _incrementalRead = false;
      setState(() => _loading = true);
    }
    if (!_hasMore || _loadingMore) return;
    _loadingMore = true;
    // 视口预算：聊天记录行高约 64，冷启动首批最多 2 屏、向上翻历史每次最多 1 屏。
    final visibleRows = ViewportLoadBudget.visibleRows(
      viewportExtent: ViewportLoadBudget.viewportExtentOf(
        _scrollCtrl,
        reservedHeight: 140,
      ),
      rowExtent: 64,
    );
    final pageSize = ViewportLoadBudget.capRequestItems(
      fallback: 20,
      visibleItems: visibleRows,
      firstPage: refresh || _minSeqno == null,
    );
    final res = await MsgHttp.sessionMsg(
      talkerId: widget.talkerId,
      sessionType: widget.sessionType,
      size: pageSize,
      endSeqno: refresh ? null : _minSeqno,
    );
    _loadingMore = false;
    if (!mounted) return;
    switch (res) {
      case Success(:final response):
        final raw = (response['messages'] as List?)
                ?.map((e) => (e as Map).cast<String, dynamic>())
                .toList() ??
            const [];
        // 翻历史时服务端游标可能重叠：按 msg_seqno 去重，避免重复气泡与
        // GlobalKey 冲突（对齐 BiliPai `mergeChatMessages` 的去重口径）。
        final seenSeqnos = refresh
            ? <int>{}
            : _messages
                .map((m) => _readSeqno(m['msg_seqno']) ?? 0)
                .where((s) => s > 0)
                .toSet();
        // API 返回 newest-first，反转为 oldest-first 后前置更早的历史。
        final older = raw.reversed
            .where((m) {
              final seq = _readSeqno(m['msg_seqno']) ?? 0;
              return seq <= 0 || seenSeqnos.add(seq);
            })
            .toList();
        final minSeqno = _readSeqno(response['min_seqno']);
        final maxSeqno = _readSeqno(response['max_seqno']);
        if (maxSeqno != null && maxSeqno > _sessionMaxSeqno) {
          _sessionMaxSeqno = maxSeqno;
        }
        setState(() {
          _loading = false;
          _error = null;
          _messages.insertAll(0, older);
          _minSeqno = minSeqno ?? _minSeqno;
          _hasMore = (response['has_more'] == 1) && older.isNotEmpty;
        });
        if (_incrementalRead) _collectUnreadCandidates(older);
        if (refresh) {
          if (!_initialLoadHandled) {
            _initialLoadHandled = true;
            _handleInitialReadPosition();
          } else {
            // 发送后刷新等：用户已在最新消息处，整体标记已读。
            _scrollToBottom();
            unawaited(_ackRead(_resolveReadSeqno(raw, maxSeqno)));
          }
        }
        _scheduleReadSync();
        // 非 refresh 时无需滚动回补：reverse 列表的 pixels 从最新端计量，
        // 旧消息插在远端（maxScrollExtent 增大），视口自然保持在原消息上。
        // 内容不满一屏时继续补旧消息，直到填满视口或到底。
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted ||
              _resolvingInitialPosition ||
              !_hasMore ||
              _loadingMore) {
            return;
          }
          if (_scrollCtrl.hasClients &&
              _scrollCtrl.position.hasContentDimensions &&
              _scrollCtrl.position.maxScrollExtent <= 0) {
            _load();
          }
        });
      case Error(:final errMsg):
        setState(() {
          _loading = false;
          _error = errMsg ?? '加载失败';
        });
      case Loading():
        break;
    }
  }

  /// 读取 seqno 字段（服务端通常为 num；个别网关会序列化成 str）。
  static int? _readSeqno(Object? value) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '');
  }

  /// 已加载消息中 seqno 对应的 oldest-first 下标（定位粗跳用）。
  int? _indexOfSeqno(int seqno) {
    for (var i = 0; i < _messages.length; i++) {
      if ((_readSeqno(_messages[i]['msg_seqno']) ?? 0) == seqno) return i;
    }
    return null;
  }

  /// 已读进度 = **实际消息**的最大 seqno。
  ///
  /// 排除新会话系统提示（msg_type=18 且 msg_source=18，如「对方主动回复或
  /// 关注你前，最多发送 1 条消息」）——它不是可确认的消息，用它 ack 会被
  /// 服务端拒绝或把后续真实未读一并清掉（对齐 BiliPai
  /// `resolveChatReadSeqno`）。消息为空时回退接口 max_seqno。
  int _resolveReadSeqno(
    List<Map<String, dynamic>> messages,
    int? maxSeqno,
  ) {
    var seqno = 0;
    for (final msg in messages) {
      final type = _readSeqno(msg['msg_type']);
      final source = _readSeqno(msg['msg_source']);
      if (type == 18 && source == 18) continue;
      final seq = _readSeqno(msg['msg_seqno']) ?? 0;
      if (seq > seqno) seqno = seq;
    }
    return seqno > 0 ? seqno : (maxSeqno ?? 0);
  }

  /// 上报已读并把结果广播给所有会话列表（整体已读场景）。
  ///
  /// 失败保留未读气泡（下次进入会重试），只留 W 级日志便于线上定位；
  /// 不阻塞/打断聊天界面。
  Future<void> _ackRead(int ackSeqno) async {
    if (ackSeqno <= 0) return;
    final res = await MsgHttp.ackSessionMsg(
      talkerId: widget.talkerId,
      sessionType: widget.sessionType,
      ackSeqno: ackSeqno,
    );
    if (res.isSuccess) {
      if (ackSeqno > _ackedSeqno) _ackedSeqno = ackSeqno;
      if (ackSeqno > _readProgress) _readProgress = ackSeqno;
      _saveLocalReadSeqno(ackSeqno);
      // 整体已读后不再做增量可见性探测。
      _incrementalRead = false;
      SessionReadState.instance.markRead(
        talkerId: widget.talkerId,
        sessionType: widget.sessionType,
        ackSeqno: ackSeqno,
        maxSeqno: math.max(_sessionMaxSeqno, ackSeqno),
      );
    } else {
      final reason = res is Error ? (res.errMsg ?? '未知错误') : '未知错误';
      AppLogger.w(
        'ChatDetailPage',
        'ack failed talker=${widget.talkerId} '
            'type=${widget.sessionType} seq=$ackSeqno reason=$reason',
      );
    }
  }

  /// 首次加载完成后的未读处理入口。
  void _handleInitialReadPosition() {
    if (_initialUnread <= 0) {
      // 无未读：对齐最新，并同步一次已读水位（防其它端已读但本地未刷新）。
      _scrollToBottom();
      unawaited(_ackRead(_resolveReadSeqno(_messages, _sessionMaxSeqno)));
      return;
    }
    AppLogger.w(
      'ChatDetailPage',
      'enter talker=${widget.talkerId} type=${widget.sessionType} '
          'unread=$_initialUnread floor=$_readFloor '
          'max=$_sessionMaxSeqno acked=$_ackedSeqno',
    );
    unawaited(_resolveInitialReadPosition());
  }

  /// 解析首次进入的定位锚点：必要时自动补拉历史，绝不回退到“最新”。
  ///
  /// 锚点 = 未读块之上的最后一条消息（“最后可能已读”的位置），
  /// 定位后未读消息紧随其下，实现“上次浏览位置”的记忆。
  Future<void> _resolveInitialReadPosition() async {
    if (_resolvingInitialPosition) return;
    _resolvingInitialPosition = true;
    var pages = 0;
    while (mounted) {
      final exact = _firstUnreadIndexByFloor();
      final counted = exact == null ? _firstUnreadIndexByCount() : null;
      final firstUnreadIndex = exact ?? counted;
      if (firstUnreadIndex != null) {
        _applyAnchor(firstUnreadIndex, countBased: exact == null);
        AppLogger.w(
          'ChatDetailPage',
          'anchor talker=${widget.talkerId} exact=${exact != null} '
              'floor=$_readFloor firstUnread=$_firstUnreadSeqno '
              'anchor=$_positionAnchorSeqno loaded=${_messages.length}',
        );
        _resolvingInitialPosition = false;
        _positioningUnread = true;
        setState(() {});
        _schedulePositionToAnchor();
        return;
      }
      if (!_hasMore || pages >= _maxInitialBoundaryPages) break;
      pages++;
      final before = _messages.length;
      await _load();
      if (!mounted) return;
      if (_messages.length == before) break; // 没有新增，防死循环
    }
    if (!mounted) return;
    _resolvingInitialPosition = false;
    _applyFallbackAnchor();
  }

  /// 精确模式：服务端 ack_seqno 的已读/未读边界是否落在已加载消息中。
  int? _firstUnreadIndexByFloor() {
    if (_readFloor <= 0) return null;
    var sawRead = false;
    for (var i = 0; i < _messages.length; i++) {
      final seq = _readSeqno(_messages[i]['msg_seqno']) ?? 0;
      if (seq <= 0) continue;
      if (seq <= _readFloor) {
        sawRead = true;
        continue;
      }
      return sawRead ? i : null; // 前面没有已读消息 → 边界在更早的历史里
    }
    return null;
  }

  /// 计数模式（兜底）：按进入前未读数从最新往回数，数出未读块最旧的一条。
  ///
  /// 返回 null 表示已加载消息不足以覆盖未读块（需要继续补拉历史）。
  int? _firstUnreadIndexByCount() {
    if (_initialUnread <= 0) return null;
    var remaining = _initialUnread;
    for (var i = _messages.length - 1; i >= 0; i--) {
      final msg = _messages[i];
      final seq = _readSeqno(msg['msg_seqno']) ?? 0;
      if (seq <= 0) continue;
      if (_isSystemHint(msg) || _isMe(msg)) continue;
      remaining--;
      if (remaining == 0) {
        // 至少要有一条更早的消息作为“最后可能已读”的锚点。
        return i > 0 ? i : null;
      }
    }
    return null;
  }

  /// 应用锚点：未读块 index 之上的一条消息即“最后可能已读”的位置。
  ///
  /// [countBased] 表示 ack_seqno 边界未命中、按未读计数推算的锚点——此时
  /// 以锚点 seqno 作为有效已读水位（可能低于本地/服务端的脏水位，需纠正）。
  void _applyAnchor(int firstUnreadIndex, {required bool countBased}) {
    if (firstUnreadIndex <= 0 || firstUnreadIndex >= _messages.length) {
      return;
    }
    final firstUnread = _messages[firstUnreadIndex];
    final firstUnreadSeq = _readSeqno(firstUnread['msg_seqno']) ?? 0;
    if (firstUnreadSeq <= 0) return;
    final anchorSeq =
        _readSeqno(_messages[firstUnreadIndex - 1]['msg_seqno']) ?? 0;
    _firstUnreadSeqno = firstUnreadSeq;
    _positionAnchorSeqno = anchorSeq > 0 ? anchorSeq : firstUnreadSeq;
    if (anchorSeq > 0) {
      if (_readFloor <= 0 || countBased) {
        _readFloor = anchorSeq;
      }
    }
    _readProgress = _readFloor;
    _incrementalRead = true;
    _unreadBySeqno.clear();
    // 只收集未读块（首条未读及其之后的消息）：更早的已读消息不能计入
    // “已浏览未读条数”，否则剩余气泡会在真正读完前提前归零。
    _collectUnreadCandidates(_messages.sublist(firstUnreadIndex));
    _saveLocalReadSeqno(_readFloor);
    // 本地缓存的阅读位置领先服务端（上次 ack 未落地）时，进页后补交一次。
    _scheduleServerAck();
  }

  /// 补拉上限内仍找不到边界：锚定到已加载的最旧一条（绝不跳最新），
  /// 并继续按未读计数启用增量已读（向上滚动可补拉更早未读）。
  void _applyFallbackAnchor() {
    if (_messages.isEmpty) {
      setState(() {
        _positioningUnread = false;
        _readPositionReady = true;
      });
      _scrollToBottom();
      return;
    }
    final oldestSeq = _readSeqno(_messages.first['msg_seqno']) ?? 0;
    _positionAnchorSeqno = oldestSeq > 0 ? oldestSeq : null;
    _firstUnreadSeqno = oldestSeq > 0 ? oldestSeq : null;
    _incrementalRead = oldestSeq > 0 && _initialUnread > 0;
    _unreadBySeqno.clear();
    _collectUnreadCandidates(_messages);
    _readProgress = _readFloor;
    _saveLocalReadSeqno(_readFloor);
    _scheduleServerAck();
    AppLogger.w(
      'ChatDetailPage',
      'anchor fallback talker=${widget.talkerId} '
          'floor=$_readFloor anchor=$_positionAnchorSeqno '
          'loaded=${_messages.length}',
    );
    _positioningUnread = true;
    setState(() {});
    _schedulePositionToAnchor();
  }

  /// 收集本次进入时的未读候选（对端、非系统提示），用于计算剩余未读数。
  void _collectUnreadCandidates(List<Map<String, dynamic>> messages) {
    for (final msg in messages) {
      final seq = _readSeqno(msg['msg_seqno']) ?? 0;
      if (seq <= _readFloor) continue;
      if (_isSystemHint(msg) || _isMe(msg)) continue;
      _unreadBySeqno[seq] = msg;
    }
  }

  /// 把“最后可能已读”的锚点滚动到视口顶部附近（浮动顶栏下方）。
  void _schedulePositionToAnchor() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (_positionAnchorSeqno == null) {
        // 无法定位（无可用 seqno）：直接揭示，避免遮罩常驻。
        setState(() {
          _positioningUnread = false;
          _readPositionReady = true;
        });
        return;
      }
      final ctx = _anchorKey.currentContext;
      final viewportBox =
          _listKey.currentContext?.findRenderObject() as RenderBox?;
      final itemBox = ctx?.findRenderObject() as RenderBox?;
      if (ctx == null ||
          viewportBox == null ||
          itemBox == null ||
          !viewportBox.hasSize ||
          !itemBox.hasSize ||
          !_scrollCtrl.hasClients) {
        if (++_positionRetries <= 8) {
          _schedulePositionToAnchor();
          return;
        }
        // 锚点仍未构建：按索引比例做一次粗略跳转，把目标带进
        // cacheExtent 后再精确修正；仍不行再退到已加载的最旧端。
        if (!_approxJumpTried && _scrollCtrl.hasClients) {
          _approxJumpTried = true;
          _positionRetries = 0;
          final anchorIndex = _indexOfSeqno(_positionAnchorSeqno!);
          final lastIndex = _messages.length - 1;
          final position = _scrollCtrl.position;
          if (anchorIndex != null &&
              lastIndex > 0 &&
              position.hasContentDimensions) {
            final listIndex = lastIndex - anchorIndex;
            final ratio = listIndex / lastIndex;
            _scrollCtrl.jumpTo(
              (position.maxScrollExtent * ratio).clamp(
                0.0,
                position.maxScrollExtent,
              ),
            );
            _schedulePositionToAnchor();
            return;
          }
        }
        // 绝不回退到“最新消息 + 整体已读”。
        if (!_oldestJumpTried && _scrollCtrl.hasClients) {
          _oldestJumpTried = true;
          _positionRetries = 0;
          _scrollCtrl.jumpTo(_scrollCtrl.position.maxScrollExtent);
          _schedulePositionToAnchor();
          return;
        }
        _positionRetries = 0;
        setState(() {
          _positioningUnread = false;
          _readPositionReady = true;
        });
        _scheduleReadSync();
        return;
      }
      _positionRetries = 0;
      // 手算目标偏移：reverse 列表中 pixels 增大 = 内容下移。
      final itemTop =
          itemBox.localToGlobal(Offset.zero, ancestor: viewportBox).dy;
      final targetTop = _headerBottom + Style.sm;
      final position = _scrollCtrl.position;
      final target = (position.pixels + targetTop - itemTop).clamp(
        0.0,
        position.maxScrollExtent,
      );
      _scrollCtrl.jumpTo(target);
      AppLogger.w(
        'ChatDetailPage',
        'positioned talker=${widget.talkerId} '
            'anchor=$_positionAnchorSeqno target=${target.toStringAsFixed(1)} '
            'max=${position.maxScrollExtent.toStringAsFixed(1)}',
      );
      // 等定位后的布局真正生效，再缩回默认缓存并一次性揭示列表
      //（遮罩在 _readPositionReady 之前覆盖消息区）。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        final vpBox =
            _listKey.currentContext?.findRenderObject() as RenderBox?;
        final anchorBox =
            _anchorKey.currentContext?.findRenderObject() as RenderBox?;
        if (vpBox != null &&
            anchorBox != null &&
            vpBox.hasSize &&
            anchorBox.hasSize &&
            _scrollCtrl.hasClients) {
          final top =
              anchorBox.localToGlobal(Offset.zero, ancestor: vpBox).dy;
          AppLogger.w(
            'ChatDetailPage',
            'position check talker=${widget.talkerId} '
                'anchorTop=${top.toStringAsFixed(1)} '
                'viewportH=${vpBox.size.height.toStringAsFixed(1)} '
                'pixels=${_scrollCtrl.position.pixels.toStringAsFixed(1)}',
          );
        }
        setState(() {
          _positioningUnread = false;
          _readPositionReady = true;
        });
        _scheduleReadSync();
      });
    });
  }

  /// 下一帧做一次可见性探测（合并同一帧内的多次滚动回调）。
  void _scheduleReadSync() {
    if (!_incrementalRead || _readSyncScheduled) return;
    _readSyncScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _readSyncScheduled = false;
      _syncReadProgressFromViewport();
    });
  }

  /// 按“消息卡片完整进入可读视口”推进已读进度，并实时广播剩余未读数。
  ///
  /// 首屏（定位完成后的默认视口）同样参与判定：默认就完整展示的卡片
  /// 直接计入已读，不再要求用户先滚动一次。
  void _syncReadProgressFromViewport() {
    if (!mounted || !_incrementalRead || !_readPositionReady) {
      return;
    }
    if (_firstUnreadSeqno == null) return;
    if (_unreadBySeqno.isEmpty) return;
    final viewportBox =
        _listKey.currentContext?.findRenderObject() as RenderBox?;
    if (viewportBox == null || !viewportBox.hasSize) return;
    final viewportRect =
        viewportBox.localToGlobal(Offset.zero) & viewportBox.size;
    // 可读视口：顶部扣掉浮动顶栏（内容从其后方穿过、被毛玻璃遮住），
    // 底部扣掉列表内距；卡片必须整体落入该区域才算“看到”。
    final readableRect = Rect.fromLTRB(
      viewportRect.left,
      viewportRect.top + _readableTopInset,
      viewportRect.right,
      viewportRect.bottom - _readableBottomInset,
    );
    var maxVisibleSeqno = 0;
    for (final seqno in _unreadBySeqno.keys) {
      if (seqno <= _readProgress) continue;
      final ctx = _unreadKeys[seqno]?.currentContext;
      if (ctx == null) continue;
      final box = ctx.findRenderObject() as RenderBox?;
      if (box == null || !box.attached || !box.hasSize) continue;
      final rect = box.localToGlobal(Offset.zero) & box.size;
      if (!_isCardRead(rect, readableRect)) continue;
      if (seqno > maxVisibleSeqno) maxVisibleSeqno = seqno;
    }
    if (maxVisibleSeqno <= _readProgress) return;
    _readProgress = maxVisibleSeqno;
    final remaining = _computeRemainingUnread();
    if (remaining == 0 && _readProgress < _sessionMaxSeqno) {
      // 未读已全部浏览（或仅剩自己的消息）：直接推进到会话最新。
      _readProgress = _sessionMaxSeqno;
    }
    _saveLocalReadSeqno(_readProgress);
    SessionReadState.instance.markProgress(
      talkerId: widget.talkerId,
      sessionType: widget.sessionType,
      ackSeqno: _readProgress,
      maxSeqno: _sessionMaxSeqno,
      unreadRemaining: remaining,
    );
    if (!_loggedFirstProgress) {
      _loggedFirstProgress = true;
      AppLogger.w(
        'ChatDetailPage',
        'read start talker=${widget.talkerId} '
            'progress=$_readProgress remaining=$remaining '
            'viewportH=${readableRect.height.toStringAsFixed(1)}',
      );
    }
    _scheduleServerAck();
    if (remaining == 0) {
      // 未读已全部浏览完：结束增量探测，后续只按整体已读处理。
      _incrementalRead = false;
    }
  }

  /// 卡片是否完整进入可读视口（计入已读）。
  ///
  /// 阈值口径：
  /// - 顶部：卡片顶边必须完整越过浮动顶栏下沿（不被顶栏/视口上沿裁切）；
  /// - 底部：卡片底边必须完整落在视口下沿之上（不被底部裁切）；
  /// - 卡片高度超过可读视口时无法上下同时纳入：底边进入可读视口
  ///   （说明已从头滚到尾）即视为已读。
  static bool _isCardRead(Rect card, Rect readable) {
    if (card.height <= 0 || readable.height <= 0) return false;
    if (card.intersect(readable).isEmpty) return false;
    final topInside = card.top >= readable.top - _readEdgeTolerance;
    final bottomInside = card.bottom <= readable.bottom + _readEdgeTolerance;
    if (topInside && bottomInside) return true;
    final tallerThanReadable =
        card.height > readable.height + _readEdgeTolerance * 2;
    return tallerThanReadable && bottomInside;
  }

  /// 剩余未读 = 进入时未读数 − 已浏览过的对端未读条数（按已读水位统计）。
  int _computeRemainingUnread() {
    if (_initialUnread <= 0) return 0;
    if (_sessionMaxSeqno > 0 && _readProgress >= _sessionMaxSeqno) return 0;
    var seen = 0;
    for (final seqno in _unreadBySeqno.keys) {
      if (seqno <= _readProgress) seen++;
    }
    return math.max(0, _initialUnread - seen);
  }

  /// 服务端 ack 防抖：滚动过程中只在停下后提交一次，避免高频请求触发风控。
  void _scheduleServerAck() {
    if (_readProgress <= _ackedSeqno) return;
    _ackDebounce?.cancel();
    _ackDebounce = Timer(const Duration(milliseconds: 500), () {
      unawaited(_flushServerAck());
    });
  }

  Future<void> _flushServerAck() async {
    final seqno = _readProgress;
    if (seqno <= _ackedSeqno) return;
    final res = await MsgHttp.ackSessionMsg(
      talkerId: widget.talkerId,
      sessionType: widget.sessionType,
      ackSeqno: seqno,
    );
    if (res.isSuccess) {
      if (seqno > _ackedSeqno) _ackedSeqno = seqno;
      _saveLocalReadSeqno(seqno);
    } else {
      final reason = res is Error ? (res.errMsg ?? '未知错误') : '未知错误';
      AppLogger.w(
        'ChatDetailPage',
        'ack failed talker=${widget.talkerId} '
            'type=${widget.sessionType} seq=$seqno reason=$reason',
      );
    }
  }

  /// 会话内系统提示（非可确认消息）判定。
  static bool _isSystemHint(Map<String, dynamic> msg) {
    return _readSeqno(msg['msg_type']) == 18 &&
        _readSeqno(msg['msg_source']) == 18;
  }

  /// 滚动接近最旧端（reverse 列表的 maxScrollExtent）时加载更早的历史。
  void _onScroll() {
    _scheduleReadSync();
    if (_resolvingInitialPosition) return;
    if (!_scrollCtrl.hasClients ||
        !_scrollCtrl.position.hasContentDimensions) {
      return;
    }
    if (_loading || _loadingMore || !_hasMore) return;
    final pos = _scrollCtrl.position;
    if (pos.pixels >= pos.maxScrollExtent - 120) {
      _load();
    }
  }

  Future<void> _send() async {
    final text = _inputCtrl.text.trim();
    if (text.isEmpty || _sending) return;
    setState(() => _sending = true);
    final res = await MsgHttp.sendTextMsg(
      receiverId: widget.talkerId,
      text: text,
      receiverType: widget.sessionType,
    );
    if (!mounted) return;
    if (res.isSuccess) {
      _inputCtrl.clear();
      await _load(refresh: true);
    } else {
      final msg = res is Error ? (res.errMsg ?? '发送失败') : '发送失败';
      showToast(context, msg);
    }
    if (mounted) setState(() => _sending = false);
  }

  void _scrollToBottom() {
    // reverse 列表中 pixels=0 即最新消息。回调可能在 ListView 挂载前
    // 的帧执行（此时 hasClients=false），重试到挂载成功为止。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      if (!_scrollCtrl.hasClients) {
        _scrollToBottom();
        return;
      }
      _scrollCtrl.jumpTo(0);
    });
  }

  bool _isMe(Map<String, dynamic> msg) {
    final sender = (msg['sender_uid'] as num?)?.toInt();
    return sender != null && sender == Accounts.main.mid;
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    return AppScaffold(
      // 顶栏自绘（浮动毛玻璃，消息可从顶栏**后方**穿过 → 模糊透出对话内容）；
      // 返回键由壳层单实例承担（固定位），故不预留顶部安全行。
      reserveTopStrip: false,
      body: Stack(
        children: [
          Positioned.fill(
            child: Column(
              children: [
                Expanded(
                  // 视频卡封面/UP 统计等元数据异步补全后卡片高度会变化；
                  // 滚动指标每次变化都重算一次可见性，避免首屏整卡漏计。
                  child: NotificationListener<ScrollMetricsNotification>(
                    onNotification: (_) {
                      _scheduleReadSync();
                      return false;
                    },
                    child: _buildMessages(tokens),
                  ),
                ),
                _buildInputBar(tokens),
              ],
            ),
          ),
          _buildFrostedHeader(tokens),
        ],
      ),
    );
  }

  /// 消息区（占满顶栏之后到输入条之前的全部空间）。
  Widget _buildMessages(AppTokens tokens) {
    if (_loading && _messages.isEmpty) {
      return const Center(child: AppProgressIndicator(color: biliPink));
    }
    if (_error != null && _messages.isEmpty) {
      return Center(
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Text(_error!),
            const SizedBox(height: Style.md),
            AppPrimaryButton(
              onPressed: () => _load(refresh: true),
              child: const Text('重试'),
            ),
          ],
        ),
      );
    }
    final list = _buildMessageList();
    // 方案 A：带未读进入时，定位完成前用不透明加载层遮住列表。
    // 列表仍需正常布局（Opacity 0）供测量锚点；定位完成后一次性揭示，
    // 避免「先按最新渲染 → 再跳到未读位置」的视图抖动。
    if (_initialUnread <= 0 || _readPositionReady) return list;
    return Stack(
      children: [
        Positioned.fill(
          child: IgnorePointer(child: Opacity(opacity: 0, child: list)),
        ),
        Positioned.fill(
          child: AbsorbPointer(
            child: ColoredBox(
              color: tokens.colors.background,
              child: const Center(
                child: AppProgressIndicator(color: biliPink),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildMessageList() {
    return ListView.builder(
      key: _listKey,
      controller: _scrollCtrl,
      // reverse：最新在底部（pixels=0）。带未读进入时不做 jumpTo(0)，
      // 而是定位到“最后可能已读”的锚点（见 _schedulePositionToAnchor）。
      reverse: true,
      // 定位锚点时放大 cacheExtent，确保目标项已构建（默认 250 只覆盖
      // 视口附近，目标可能在中段）；定位完成后恢复默认。
      scrollCacheExtent:
          _positioningUnread ? const ScrollCacheExtent.pixels(12000) : null,
      // reverse 列表里 `top` 仍是**视觉顶部**（RenderSliverPadding 把 top
      // 记为 afterPadding）：内容从顶栏后方穿过（毛玻璃因此可见），
      // 滚到最旧端时首条消息停在顶栏下沿。
      padding: EdgeInsets.fromLTRB(
        Style.safeSpace,
        _headerBottom + Style.sm,
        Style.safeSpace,
        Style.sm,
      ),
      itemCount: _messages.length + (_hasMore ? 1 : 0),
      itemBuilder: (context, index) {
        // reverse 列表：index 0 = 最新消息；
        // 最末项（最旧端）为加载指示器。
        if (_hasMore && index == _messages.length) {
          return const Padding(
            padding: EdgeInsets.all(Style.sm),
            child: Center(
              child: SizedBox(
                width: 18,
                height: 18,
                child: AppProgressIndicator(strokeWidth: 2, color: biliPink),
              ),
            ),
          );
        }
        final msgIndex = _messages.length - 1 - index;
        if (msgIndex < 0 || msgIndex >= _messages.length) {
          return const SizedBox.shrink();
        }
        final msg = _messages[msgIndex];
        final seqno = _readSeqno(msg['msg_seqno']) ?? 0;
        final isUnreadPeer = _incrementalRead &&
            seqno > _readFloor &&
            !_isSystemHint(msg) &&
            !_isMe(msg);
        Key? readKey;
        if (isUnreadPeer) {
          if (seqno == _positionAnchorSeqno) {
            // 锚点本身可能就是首条未读（上方没有更早已读消息）：
            // 同一个 GlobalKey 同时承担定位与可见性探测。
            _unreadKeys[seqno] = _anchorKey;
            readKey = _anchorKey;
          } else {
            readKey = _unreadKeys.putIfAbsent(seqno, () => GlobalKey());
          }
        } else if (seqno == _positionAnchorSeqno) {
          readKey = _anchorKey;
        }
        return KeyedSubtree(
          key: readKey,
          child: _ChatBubble(msg: msg, isMe: _isMe(msg)),
        );
      },
    );
  }

  /// 页内浮动毛玻璃顶栏：复用会话行的头像 + 对方昵称。
  ///
  /// 与壳层返回按钮**并列的同一行**（非叠加）：左缘落在按钮右缘 + [Style.sm]
  /// （[GlobalBackButton.boxSize] 42，即与按钮同高同圆角），右缘随窗口宽度伸缩
  /// （[Positioned] 只给 left/right ⇒ 窄屏自动收窄，昵称单行省略）。
  ///
  /// 材质与壳层返回按钮**逐项同源**（[MiuixFrostedSurface] 即 `FrostedCircleIconButton`
  /// 内部所用组件：同底色 [AppTopBarSurface.barColor]、同 [AppTopBarSurface.blurSigma]
  /// 模糊、无描边），二者观感同一层级；消息从其后穿过时可见模糊透出。
  ///
  /// 「整体悬浮」投影与消息页合并栏同档（[AppTopBarSurface.floatingShadow]，含深色
  /// 分档）：画在毛玻璃**裁剪层之外**的 `DecoratedBox` 上（与 [AppTopBarSurface]
  /// 同一构造），沿胶囊轮廓四向辐射，不会被栏体自身半透明底吃掉。
  Widget _buildFrostedHeader(AppTokens tokens) {
    final radius = GlobalBackButton.boxSize / 2;
    return Positioned(
      top: GlobalBackButton.defaultTop,
      left: _headerLeft,
      right: Style.lg,
      height: GlobalBackButton.boxSize,
      child: RepaintBoundary(
        child: DecoratedBox(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(radius),
            boxShadow: [AppTopBarSurface.floatingShadow(isDark: tokens.isDark)],
          ),
          child: MiuixFrostedSurface(
            color: AppTopBarSurface.barColor(tokens.colors.surfaceContainer),
            blurSigma: AppTopBarSurface.blurSigma,
            borderRadius: radius,
            outline: false,
            shadow: false,
            child: SizedBox.expand(
              child: Padding(
                // 内距 8 + 身份簇自身 4 = 原 12：头像左缘位置保持不变。
                padding: const EdgeInsets.symmetric(horizontal: Style.sm),
                child: Align(
                  alignment: Alignment.centerLeft,
                  // 仅「头像 + 昵称」身份簇可点（胶囊右侧空白不响应）：
                  // 手型光标 + 悬停浅透遮罩，点击进入对方用户空间。
                  child: HoverContainer(
                    enabled: _canOpenPeerSpace,
                    onTap: _openPeerSpace,
                    borderRadius: radius,
                    padding: const EdgeInsets.symmetric(horizontal: Style.xs),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        MsgFeedAvatar(src: _peerAvatar, size: 32),
                        const SizedBox(width: Style.sm),
                        Flexible(
                          child: Pref.demoMode
                              ? const SkeletonLine(width: 120, height: 14)
                              : Text(
                                  _peerName,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: tokens.text.titleMedium?.copyWith(
                                    fontWeight: FontWeight.w600,
                                    color: tokens.colors.onSurface,
                                  ),
                                ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildInputBar(AppTokens tokens) {
    // B7-c4 输入条统一批：会话输入条收敛到共享 CommentInputBar
    // （容器/字段口径一致，仅保留聊天多行 + 图标发送键）。
    return CommentInputBar(
      controller: _inputCtrl,
      sending: _sending,
      enabled: !_sending,
      onSend: _send,
      showEmote: false,
      minLines: 1,
      maxLines: 4,
      hintText: '发送消息',
      fillColor: tokens.colors.surfaceContainerHighest,
      sendButton: MiuixIconButton(
        backgroundColor: tokens.colors.primary,
        onPressed: _sending ? null : _send,
        child: _sending
            ? const SizedBox(
                width: 18,
                height: 18,
                child: AppProgressIndicator(strokeWidth: 2, color: AppColors.white),
              )
            : AppIcon(
                AppIcons.send(),
                size: 20,
                color: tokens.colors.onPrimary,
              ),
      ),
    );
  }
}

class _ChatBubble extends StatelessWidget {
  const _ChatBubble({required this.msg, required this.isMe});

  final Map<String, dynamic> msg;
  final bool isMe;

  int get _msgType => (msg['msg_type'] as num?)?.toInt() ?? 1;

  String get _text {
    final msgType = _msgType;
    final content = msg['content']?.toString();
    if ((msg['msg_status'] as num?)?.toInt() == 1) return '消息已撤回';
    if (msgType == 1) {
      // 文本：content 可能是裸文本或 {"content":"..."} JSON。
      if (content == null || content.isEmpty) return '';
      final trimmed = content.trim();
      if (!trimmed.startsWith('{')) return content;
      try {
        final j = jsonDecode(trimmed);
        if (j is Map) return j['content']?.toString() ?? content;
      } catch (_) {}
      return content;
    }
    return MessagePreviewParser.parseSessionPreview(content, msgType);
  }

  Map<String, dynamic>? get _contentJson {
    final raw = msg['content']?.toString();
    if (raw == null || raw.isEmpty) return null;
    try {
      final decoded = jsonDecode(raw);
      return decoded is Map ? decoded.cast<String, dynamic>() : null;
    } catch (_) {
      return null;
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final msgType = _msgType;
    final isRevoked = (msg['msg_status'] as num?)?.toInt() == 1;
    final align = isMe ? CrossAxisAlignment.end : CrossAxisAlignment.start;

    // 演示模式：消息内容不展示云端数据（视频卡片消息渲染为竖卡演示占位）。
    if (Pref.demoMode) {
      return _wrap(
        msgType == 11
            ? _buildDemoVideoCard(context)
            : _buildDemoTextBubble(tokens),
      );
    }

    // 富媒体消息：图片 / 分享卡片 / 视频稿件 / 专栏，按卡片形式渲染。
    if (!isRevoked) {
      switch (msgType) {
        case 2:
          return _wrap(_buildImage(context, tokens));
        case 7 || 14:
          return _wrap(_buildShareCard(context, tokens));
        case 11:
          return _wrap(_buildVideoCard(context, tokens));
        case 12:
          return _wrap(_buildArticleCard(tokens));
      }
    }

    final text = _text;
    final bubbleColor = isMe
        ? tokens.colors.primary
        : tokens.colors.surfaceContainerHighest;
    final textColor = isMe ? tokens.colors.onPrimary : tokens.colors.onSurface;
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        crossAxisAlignment: align,
        children: [
          Flexible(
            child: Container(
              constraints: BoxConstraints(
                maxWidth: MediaQuery.sizeOf(context).width * 0.72,
              ),
              padding: const EdgeInsets.symmetric(
                  horizontal: Style.md, vertical: Style.sm),
              decoration: BoxDecoration(
                color: bubbleColor,
                borderRadius: BorderRadius.only(
                  topLeft: const Radius.circular(16),
                  topRight: const Radius.circular(16),
                  bottomLeft: Radius.circular(isMe ? 16 : 4),
                  bottomRight: Radius.circular(isMe ? 4 : 16),
                ),
              ),
              child: AppSelectableText(
                text.isEmpty ? '[消息]' : text,
                style: tokens.text.bodyMedium?.copyWith(color: textColor),
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 演示模式：视频卡片消息复用首页竖卡的演示态（骨架标题 + 演示角标 + WinWin 胶囊）。
  Widget _buildDemoVideoCard(BuildContext context) {
    return VideoCardV(
      videoItem: const VideoCardData(bvid: 'BV1demo-chat'),
      shrinkWrap: true,
      showMenu: false,
      enableContextMenu: false,
      onTap: () => _openVideo(context, 'BV1demo-chat', null),
    );
  }

  /// 演示模式：文本消息的静态占位气泡。
  Widget _buildDemoTextBubble(AppTokens tokens) {
    return Container(
      width: 200,
      padding: const EdgeInsets.symmetric(
        horizontal: Style.md,
        vertical: Style.sm,
      ),
      decoration: BoxDecoration(
        color: tokens.colors.surfaceContainerHighest,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          SkeletonLine(width: double.infinity, height: 12),
          SizedBox(height: 6),
          SkeletonLine(width: 100, height: 12),
        ],
      ),
    );
  }

  /// 卡片/图片消息外层：对齐方向 + 宽度约束，样式对齐普通气泡圆角。
  Widget _wrap(Widget child) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: isMe ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          Flexible(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 320),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: child,
              ),
            ),
          ),
        ],
      ),
    );
  }

  /// 图片消息（msg_type=2）：content = {url, width, height}。
  Widget _buildImage(BuildContext context, AppTokens tokens) {
    final json = _contentJson ?? const <String, dynamic>{};
    final url = SessionAccountResolver.normalizeAvatarUrl(json['url']?.toString());
    final imgWidth = (json['width'] as num?)?.toDouble() ?? 0;
    final imgHeight = (json['height'] as num?)?.toDouble() ?? 0;
    final width = imgWidth > 0 ? math.min(220.0, imgWidth) : 220.0;
    final ratio = imgWidth > 0 && imgHeight > 0 ? imgHeight / imgWidth : 0.75;
    return GestureDetector(
      onTap: url.isEmpty ? null : () => _previewImage(context, url),
      child: NetworkImgLayer(width: width, height: width * ratio, src: url),
    );
  }

  void _previewImage(BuildContext context, String url) {
    showAppDialog<void>(
      context: context,
      builder: (ctx) {
        final size = MediaQuery.sizeOf(ctx);
        return AppDialogShell(
          backgroundColor: AppColors.transparent,
          child: InteractiveViewer(
            child: Image.network(
              url,
              cacheWidth: ImageUtils.decodeClamp(size.width, ctx, max: 2048),
              cacheHeight: ImageUtils.decodeClamp(size.height, ctx, max: 2048),
            ),
          ),
        );
      },
    );
  }

  /// 分享卡片（msg_type=7/14）：source 区分视频/专栏/动态/番剧/直播。
  /// 视频稿件（source=5）点击跳播放；其余类型仅展示封面与标题。
  Widget _buildShareCard(BuildContext context, AppTokens tokens) {
    final json = _contentJson;
    if (json == null) return _fallbackText(tokens);
    final source = json['source'];
    final sourceInt = source is int
        ? source
        : source is String
            ? int.tryParse(source)
            : null;
    final kind = switch (sourceInt) {
      2 => '相簿',
      5 => '视频',
      6 => '专栏',
      7 || 16 || 17 => '番剧',
      11 => '动态',
      _ => source == '直播' ? '直播' : '分享',
    };
    final cover = SessionAccountResolver.normalizeAvatarUrl(
        json['thumb']?.toString() ?? json['image']?.toString());
    final title = json['title']?.toString() ?? '';
    final author = json['author']?.toString() ?? '';
    return Container(
      color: tokens.colors.surfaceContainerHighest,
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: sourceInt == 5 ? () => _openSharedVideo(context, tokens, json) : null,
        child: Padding(
          padding: const EdgeInsets.all(Style.sm),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (cover.isNotEmpty)
                NetworkImgLayer(width: 300, height: 300 / 16 * 9, src: cover),
              const SizedBox(height: Style.sm),
              Text(
                title.isEmpty ? '[$kind]' : title,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: tokens.text.bodyMedium
                    ?.copyWith(fontWeight: FontWeight.w600),
              ),
              const SizedBox(height: 2),
              Text(
                author.isEmpty ? kind : '$author · $kind',
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: tokens.text.bodySmall
                    ?.copyWith(color: tokens.colors.onSurfaceVariant),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 视频稿件卡片（msg_type=11）：content = {bvid, title, cover, times}。
  ///
  /// 直接复用首页竖卡 [VideoCardV]（shrinkWrap 模式），消息协议缺失的
  /// UP / 播放 / 弹幕由 [VideoCardMetaService] 按 bvid 补全后显示；
  /// 卡片提供与首页一致的「更多操作」（三点菜单 + 右键菜单）。
  Widget _buildVideoCard(BuildContext context, AppTokens tokens) {
    final json = _contentJson;
    if (json == null) return _fallbackText(tokens);
    final bvid = json['bvid']?.toString() ?? '';
    final title = json['title']?.toString() ?? '';
    final cover = SessionAccountResolver.normalizeAvatarUrl(
      json['cover']?.toString(),
    );
    final duration = (json['times'] as num?)?.toInt() ??
        (json['duration'] as num?)?.toInt() ??
        0;
    return _ChatVideoCard(
      bvid: bvid,
      title: title,
      cover: cover,
      duration: duration,
      onTap: bvid.isEmpty ? null : () => _openVideo(context, bvid, cover),
    );
  }

  /// 专栏卡片（msg_type=12）：暂不支持专栏阅读器，仅展示图文预览。
  Widget _buildArticleCard(AppTokens tokens) {
    final json = _contentJson;
    if (json == null) return _fallbackText(tokens);
    final images = json['image_urls'];
    final first = images is List && images.isNotEmpty
        ? SessionAccountResolver.normalizeAvatarUrl(images.first?.toString())
        : '';
    final title = json['title']?.toString() ?? '';
    final summary = json['summary']?.toString() ?? '';
    return Container(
      color: tokens.colors.surfaceContainerHighest,
      padding: const EdgeInsets.all(Style.sm),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (first.isNotEmpty)
            NetworkImgLayer(width: 300, height: 300 / 16 * 9, src: first),
          const SizedBox(height: Style.sm),
          Text(
            title.isEmpty ? '[专栏]' : title,
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: tokens.text.bodyMedium?.copyWith(fontWeight: FontWeight.w600),
          ),
          if (summary.isNotEmpty) ...[
            const SizedBox(height: 2),
            Text(
              summary,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tokens.text.bodySmall
                  ?.copyWith(color: tokens.colors.onSurfaceVariant),
            ),
          ],
        ],
      ),
    );
  }

  Widget _fallbackText(AppTokens tokens) {
    final text = _text;
    return Container(
      color: tokens.colors.surfaceContainerHighest,
      padding: const EdgeInsets.symmetric(horizontal: Style.md, vertical: Style.sm),
      child: AppSelectableText(
        text.isEmpty ? '[消息]' : text,
        style: tokens.text.bodyMedium,
      ),
    );
  }

  void _openSharedVideo(
      BuildContext context, AppTokens tokens, Map<String, dynamic> json) {
    String? bvid = json['bvid']?.toString();
    if (bvid == null || bvid.isEmpty) {
      final aid = (json['id'] as num?)?.toInt();
      if (aid != null && aid > 0) bvid = IdUtils.av2bv(aid);
    }
    if (bvid == null || bvid.isEmpty) {
      _toast(context, '无法解析稿件信息');
      return;
    }
    _openVideo(context, bvid, json['thumb']?.toString());
  }

  void _openVideo(BuildContext context, String bvid, String? cover) {
    Navigator.of(context).push(
      AppRoute<void>(
        builder: (_) => VideoDetailPage(
          bvid: bvid,
          cover: SessionAccountResolver.normalizeAvatarUrl(cover),
        ),
      ),
    );
  }

  void _toast(BuildContext context, String msg) {
    showToast(context, msg, duration: const Duration(seconds: 1));
  }
}

/// 聊天视频卡：直接挂 [VideoCardV]（与首页推荐流同构），
/// 并按 bvid 补全消息协议缺失的 UP / 播放 / 弹幕信息。
class _ChatVideoCard extends StatefulWidget {
  const _ChatVideoCard({
    required this.bvid,
    required this.title,
    required this.cover,
    required this.duration,
    this.onTap,
  });

  final String bvid;
  final String title;
  final String cover;
  final int duration;
  final VoidCallback? onTap;

  @override
  State<_ChatVideoCard> createState() => _ChatVideoCardState();
}

class _ChatVideoCardState extends State<_ChatVideoCard> {
  late VideoCardData _data;

  @override
  void initState() {
    super.initState();
    _reset();
  }

  @override
  void didUpdateWidget(covariant _ChatVideoCard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.bvid != widget.bvid) {
      _reset();
    }
  }

  void _reset() {
    _data = VideoCardMetaService.cached(widget.bvid) ??
        VideoCardData(
          bvid: widget.bvid,
          cover: widget.cover,
          title: widget.title.isEmpty ? '[视频]' : widget.title,
          duration: widget.duration,
        );
    _enrich();
  }

  void _enrich() {
    if (widget.bvid.isEmpty) return;
    if (VideoCardMetaService.cached(widget.bvid) != null) return;
    VideoCardMetaService.enrich(_data).then((data) {
      if (!mounted || data.bvid != widget.bvid) return;
      setState(() => _data = data);
    });
  }

  @override
  Widget build(BuildContext context) {
    return VideoCardV(
      videoItem: _data,
      shrinkWrap: true,
      showStat: _data.playCount != null || _data.danmakuCount != null,
      onTap: widget.onTap,
    );
  }
}
