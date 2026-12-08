import 'package:flutter/foundation.dart';

/// 会话已读广播（消息页各分类列表共享）。
///
/// 消息页每个分类列表都是独立保活的 State，各自持有 `get_sessions` 返回的
/// 原始 Map；聊天页 ack 成功后只改自己持有的数据，无法让其它分类页
/// （甚至当前列表）的未读气泡消失。故在进程内广播最近一次已读事件，
/// 所有会话列表监听后同步本地未读计数（对齐 BiliPai
/// `MessageRepository.notifyReadStateChanged` + `InboxViewModel` 的做法）。
class SessionReadState extends ChangeNotifier {
  SessionReadState._();

  static final SessionReadState instance = SessionReadState._();

  int _talkerId = 0;
  int _sessionType = 1;
  int _ackSeqno = 0;

  int get talkerId => _talkerId;
  int get sessionType => _sessionType;
  int get ackSeqno => _ackSeqno;

  /// 广播一次已读（仅在实际 ack 成功后调用）。
  void markRead({
    required int talkerId,
    required int sessionType,
    required int ackSeqno,
  }) {
    _talkerId = talkerId;
    _sessionType = sessionType;
    _ackSeqno = ackSeqno;
    notifyListeners();
  }

  /// [session] 是否被最近一次已读事件覆盖。
  ///
  /// 需同时满足：会话键一致，且已读进度到达该会话当前最新一条消息
  /// （`get_sessions` 的 `max_seqno`）。已读回执期间若有新消息到达，
  /// 气泡保留，避免把真正的新未读误清。
  bool covers(Map<String, dynamic> session) {
    if (_ackSeqno <= 0) return false;
    if (_intValue(session['talker_id']) != _talkerId) return false;
    if (_intValue(session['session_type'], fallback: 1) != _sessionType) {
      return false;
    }
    final maxSeqno = _intValue(session['max_seqno']);
    return maxSeqno <= 0 || _ackSeqno >= maxSeqno;
  }

  static int _intValue(Object? value, {int fallback = 0}) {
    if (value is num) return value.toInt();
    return int.tryParse(value?.toString() ?? '') ?? fallback;
  }
}
