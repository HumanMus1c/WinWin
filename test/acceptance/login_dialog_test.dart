// 登录页弹窗形态（2026-12-18 收敛）：
//   ① 桌面端只有一种形态：非全屏覆盖页的居中弹窗（PopupRoute）；
//   ② 最小窗口 640×400 下卡片按可用空间收缩，内容自身滚动；
//   ③ 不再存在窄屏全屏页分支（无 fullscreenDialog / AppScaffold 壳）。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/pages/login/login_page.dart';

import '../support/app_test_host.dart';

class _RouteSpy extends NavigatorObserver {
  final List<Route<dynamic>> pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}

Future<_RouteSpy> _openLogin(WidgetTester tester, Size window) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = window;
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);

  final spy = _RouteSpy();
  late BuildContext ctx;
  await tester.pumpWidget(
    appTestHost(
      Builder(
        builder: (context) {
          ctx = context;
          return const SizedBox.shrink();
        },
      ),
      navigatorObservers: <NavigatorObserver>[spy],
    ),
  );
  showLoginPage(ctx);
  await tester.pumpAndSettle();
  return spy;
}

void main() {
  group('登录页弹窗形态', () {
    test('源码口径：登录恒为弹窗，无窄屏全屏分支', () {
      final source =
          File('lib/pages/login/login_page.dart').readAsStringSync();
      expect(source.contains('showAppDialog<void>('), isTrue);
      expect(source.contains('fullscreenDialog'), isFalse);
      expect(source.contains('kAppTabBreakpoint'), isFalse);
      expect(source.contains('AppScaffold'), isFalse);
    });

    testWidgets('宽窗口：PopupRoute + 非全屏居中卡片', (tester) async {
      final spy = await _openLogin(tester, const Size(1400, 900));

      expect(spy.pushed.last, isA<PopupRoute<dynamic>>());
      expect(spy.pushed.last, isNot(isA<PageRoute<dynamic>>()));
      final Rect card =
          tester.getRect(find.byKey(const Key('login-dialog-card')));
      expect(card.width, lessThan(1400));
      expect(card.height, lessThan(900));
      // 内容同构：分段控件 4 个 tab 可用。
      expect(find.text('扫码'), findsOneWidget);
    });

    testWidgets('最小窗口 640×400：卡片收缩后仍可用', (tester) async {
      final spy = await _openLogin(tester, const Size(640, 400));

      expect(spy.pushed.last, isA<PopupRoute<dynamic>>());
      final Rect card =
          tester.getRect(find.byKey(const Key('login-dialog-card')));
      expect(card.width, lessThanOrEqualTo(640 - 48));
      expect(card.height, lessThanOrEqualTo(400 - 64));
      expect(find.text('扫码'), findsOneWidget);
    });
  });
}
