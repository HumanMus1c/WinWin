import 'dart:async' show unawaited;

import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

import 'package:winwin/core/input/app_escape_scope.dart'
    show AppEscapeNavigatorObserver, isTextInputFocused;
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/pages/search/search_page.dart';

bool _searchOpen = false;

/// 打开搜索页（带重入保护；所有搜索入口共用）。
Future<void> openSearchPage(BuildContext context) =>
    _openSearch(Navigator.of(context));

/// 通过根 Navigator 打开搜索页（全局快捷键用）。
Future<void> openSearchPageFromNavigator(NavigatorState navigator) =>
    _openSearch(navigator);

Future<void> _openSearch(NavigatorState navigator) async {
  if (_searchOpen) return;
  _searchOpen = true;
  try {
    await navigator.push(
      AppRoute(
        settings: const RouteSettings(name: 'SearchPage'),
        builder: (_) => const SearchPage(),
      ),
    );
  } finally {
    _searchOpen = false;
  }
}

/// 全局搜索快捷键（Ctrl+K）。
///
/// 使用 [HardwareKeyboard] 全局处理器而非焦点链：桌面端首次启动可能没有
/// 焦点节点，Focus.onKeyEvent 会收不到按键；全局处理器始终可用。
/// 输入框聚焦时让出按键，不影响文本编辑语义。
class AppSearchShortcutScope extends StatefulWidget {
  const AppSearchShortcutScope({
    super.key,
    required this.navigatorKey,
    required this.observer,
    required this.child,
  });

  final GlobalKey<NavigatorState> navigatorKey;

  /// 路由栈观察器：弹层（对话框/菜单等）在最上层时让出 Ctrl+K。
  final AppEscapeNavigatorObserver observer;

  final Widget child;

  @override
  State<AppSearchShortcutScope> createState() =>
      _AppSearchShortcutScopeState();
}

class _AppSearchShortcutScopeState extends State<AppSearchShortcutScope> {
  @override
  void initState() {
    super.initState();
    HardwareKeyboard.instance.addHandler(_onKeyEvent);
  }

  @override
  void dispose() {
    HardwareKeyboard.instance.removeHandler(_onKeyEvent);
    super.dispose();
  }

  bool _onKeyEvent(KeyEvent event) {
    if (event is! KeyDownEvent) return false;
    if (event.logicalKey != LogicalKeyboardKey.keyK) return false;
    if (!HardwareKeyboard.instance.isControlPressed) return false;
    if (isTextInputFocused()) return false;
    if (widget.observer.hasPopupOnTop) return false;
    final navigator = widget.navigatorKey.currentState;
    if (navigator == null) return false;
    AppLogger.w('Coverage', 'Ctrl+K open search');
    unawaited(openSearchPageFromNavigator(navigator));
    return true;
  }

  @override
  Widget build(BuildContext context) => widget.child;
}
