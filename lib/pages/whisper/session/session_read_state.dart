import 'package:flutter/foundation.dart';

/// 会话已读广播（消息页各分类列表共享）。
///
/// 消息页每个分类列表都是独立保活的 State，各自持有 `get_sessions` 返回的
/// 原始 Map；聊天页 ack 成功后只改自己持有的数据，无法让其它分类页
/// （甚至当前列表）的未读气泡消失。故在进程内广播最近一次已读进度，
/// 所有会话列表监听后同步本地未读计数（对齐 BiliPai
/// `MessageRepository.notifyReadStateChanged` + `InboxViewModel` 的做法）。
///
/// 与上游不同的是：这里支持**部分已读**——聊天页按用户实际浏览到的消息
/// 推进 ack 并上报剩余未读数，列表气泡据此实时递减（例如 10 → 6 → 0）。
class SessionReadState extends ChangeNotifier {
  SessionReadState._();

  static final SessionReadState instance = SessionReadState._();

  int _talkerId = 0;
  int _sessionType = 1;
  int _ackSeqno = 0;
  int _maxSeqno = 0;
  int _unreadRemaining = 0;

  int get talkerId => _talkerId;
  int get sessionType => _sessionType;
  int get ackSeqno => _ackSeqno;
  int get maxSeqno => _maxSeqno;
  int get unreadRemaining => _unreadRemaining;

  /// 整段已读（进入无未读会话 / 发送后回到底部等场景）。
  void markRead({
    required int talkerId,
    required int sessionType,
    required int ackSeqno,
    required int maxSeqno,
  }) {
    markProgress(
      talkerId: talkerId,
      sessionType: sessionType,
      ackSeqno: ackSeqno,
      maxSeqno: maxSeqno,
      unreadRemaining: 0,
    );
  }

  /// 广播一次已读进度（部分已读或全部已读）。
  void markProgress({
    required int talkerId,
    required int sessionType,
    required int ackSeqno,
    required int maxSeqno,
    required int unreadRemaining,
  }) {
    if (_talkerId == talkerId &&
        _sessionType == sessionType &&
        _ackSeqno == ackSeqno &&
        _maxSeqno == maxSeqno &&
        _unreadRemaining == unreadRemaining) {
      return;
    }
    _talkerId = talkerId;
    _sessionType = sessionType;
    _ackSeqno = ackSeqno;
    _maxSeqno = maxSeqno;
    _unreadRemaining = unreadRemaining;
    notifyListeners();
  }

  /// 把最近一次已读进度应用到 [session]（仅处理事件对应的会话键）。
  ///
  /// 返回值表示会话行是否需要重建。规则：
  /// - 已读进度覆盖到会话最新消息（`ackSeqno >= max_seqno`）→ 气泡清零；
  /// - 仅部分已读 → 气泡显示事件携带的剩余未读数；
  /// - 列表中的会话已有**比事件更新**的消息（`max_seqno` 更大）→ 保留原未读，
  ///   避免把聊天页加载后新到达的未读误清。
  bool applyTo(Map<String, dynamic> session) {
    if (_ackSeqno <= 0) return false;
    if (_intValue(session['talker_id']) != _talkerId) return false;
    if (_intValue(session['session_type'], fallback: 1) != _sessionType) {
      return false;
    }
    final sessionMax = _intValue(session['max_seqno']);
    final currentUnread = _intValue(session['unread_count']);
    var targetUnread = currentUnread;
    if (sessionMax > 0 && _ackSeqno >= sessionMax) {
      targetUnread = 0;
    } else if (sessionMax <= 0 || sessionMax <= _maxSeqno) {
      final remaining = _unreadRemaining < 0 ? 0 : _unreadRemaining;
      // 只降不升：本地/其它端已把该会话清得更小时，不用事件值把它抬高。
      targetUnread = currentUnread < remaining ? currentUnread : remaining;
    } else if (_unreadRemaining == 0 && _maxSeqno <= 0) {
      // 事件未携带会话最新 seqno（接口缺字段）但已全部读完：按清零处理。
      targetUnread = 0;
    }
    var changed = false;
    if (currentUnread != targetUnread) {
      session['unread_count'] = targetUnread;
      changed = true;
    }
    final ack = _intValue(session['ack_seqno']);
    if (_ackSeqno > ack) {
      session['ack_seqno'] = _ackSeqno;
      changed = true;
    }
    return changed;
  }

  static int _intValue(Object? value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
