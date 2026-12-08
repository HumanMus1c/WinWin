import 'dart:async';
import 'package:flutter/foundation.dart';

import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/msg.dart';

/// 消息未读计数服务。
///
/// 汇总消息中心**总未读**，供导航栏气泡与消息页四类入口展示：
/// - 四类互动（回复/艾特/点赞/系统）来自 `/x/msgfeed/unread`
///   （系统消息字段为 `sys_msg`，与 PiliPlus / BiliPai 一致）；
/// - 私信未读来自 `session_svr/v1/session_svr/single_unread`。
class MsgUnreadService extends ChangeNotifier {
  MsgUnreadService._() {
    AccountService().addListener(_onAccountChanged);
  }

  static final MsgUnreadService _instance = MsgUnreadService._();
  factory MsgUnreadService() => _instance;

  /// 切页刷新节流窗口（对齐 PiliPlus `_period` = 5 分钟）。
  static const Duration _refreshInterval = Duration(minutes: 5);

  int _reply = 0;
  int _at = 0;
  int _like = 0;
  int _system = 0;
  int _private = 0;

  bool _fetching = false;
  DateTime? _lastFetchAt;

  int get reply => _reply;
  int get at => _at;
  int get like => _like;
  int get system => _system;

  /// 私信未读总数（关注 + 未关注 + 粉丝团业务 + 未关注推送 + 自定义，
  /// 不含拦截箱；口径对齐 PiliPlus `_msgUnread`）。
  int get privateUnread => _private;

  /// 消息中心总未读气泡数：四类互动 + 私信。
  int get totalUnread => _reply + _at + _like + _system + _private;

  void _onAccountChanged() {
    if (AccountService().isLogin) {
      unawaited(fetchUnread());
    } else {
      reset();
    }
  }

  /// 拉取未读数：两类接口独立容错，任一失败不影响另一类刷新。
  Future<void> fetchUnread() async {
    if (!AccountService().isLogin) {
      reset();
      return;
    }
    if (_fetching) return;
    _fetching = true;
    _lastFetchAt = DateTime.now();
    var changed = false;
    try {
      final res = await MsgHttp.msgFeedUnread();
      if (res case Success(:final response)) {
        final reply = (response['reply'] as num?)?.toInt() ?? 0;
        final at = (response['at'] as num?)?.toInt() ?? 0;
        final like = (response['like'] as num?)?.toInt() ?? 0;
        final system = (response['sys_msg'] as num?)?.toInt() ?? 0;
        if (reply != _reply ||
            at != _at ||
            like != _like ||
            system != _system) {
          _reply = reply;
          _at = at;
          _like = like;
          _system = system;
          changed = true;
        }
      } else if (res case Error(:final errMsg)) {
        AppLogger.w('MsgUnread', 'msgfeed/unread 失败: ${errMsg ?? '未知错误'}');
      }
    } catch (error, stackTrace) {
      AppLogger.e(
        'MsgUnread',
        'msgfeed/unread 异常',
        error: error,
        stackTrace: stackTrace,
      );
    }
    try {
      final res = await MsgHttp.msgUnread();
      if (res case Success(:final response)) {
        final value = _sumPrivateUnread(response);
        if (value != _private) {
          _private = value;
          changed = true;
        }
      } else if (res case Error(:final errMsg)) {
        AppLogger.w('MsgUnread', 'single_unread 失败: ${errMsg ?? '未知错误'}');
      }
    } catch (error, stackTrace) {
      AppLogger.e(
        'MsgUnread',
        'single_unread 异常',
        error: error,
        stackTrace: stackTrace,
      );
    } finally {
      _fetching = false;
    }
    if (changed) notifyListeners();
  }

  /// 按 [_refreshInterval] 节流刷新：根导航切页 / 回前台时调用，
  /// 既能让新到未读及时出现在导航气泡，又避免每次切页都打接口。
  Future<void> fetchUnreadThrottled() async {
    final last = _lastFetchAt;
    if (last != null && DateTime.now().difference(last) < _refreshInterval) {
      return;
    }
    await fetchUnread();
  }

  /// 私信未读求和（字段见 `single_unread` 接口返回）。
  static int _sumPrivateUnread(Map<String, dynamic> data) {
    int read(String key) => (data[key] as num?)?.toInt() ?? 0;
    return read('follow_unread') +
        read('unfollow_unread') +
        read('biz_msg_follow_unread') +
        read('biz_msg_unfollow_unread') +
        read('unfollow_push_msg') +
        read('custom_unread');
  }

  /// 乐观清零某类互动未读数。
  void clearKey(String key) {
    var changed = false;
    switch (key) {
      case 'reply':
        if (_reply > 0) {
          _reply = 0;
          changed = true;
        }
      case 'at':
        if (_at > 0) {
          _at = 0;
          changed = true;
        }
      case 'like':
        if (_like > 0) {
          _like = 0;
          changed = true;
        }
      case 'system':
        if (_system > 0) {
          _system = 0;
          changed = true;
        }
    }
    if (changed) {
      notifyListeners();
    }
  }

  /// 重置为 0。
  void reset() {
    if (_reply != 0 ||
        _at != 0 ||
        _like != 0 ||
        _system != 0 ||
        _private != 0) {
      _reply = 0;
      _at = 0;
      _like = 0;
      _system = 0;
      _private = 0;
      notifyListeners();
    }
  }
}
