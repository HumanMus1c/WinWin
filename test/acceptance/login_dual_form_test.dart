// 登录页双形态（2026-12-18）：
//   ① 宽屏（≥ kAppTabBreakpoint）：showLoginPage 以非全屏弹窗打开——
//      PopupRoute + 居中卡片，且不套 AppScaffold；
//   ② 窄屏：fullscreenDialog 页面（PageRoute + AppScaffold）；
//   ③ 两形态共用同一份登录内容（分段控件 + 4 个 tab）。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/core/shell/app_scaffold.dart' show AppScaffold;
import 'package:winwin/pages/login/login_page.dart';
import 'package:winwin/ui/components/app_tab_view.dart' show kAppTabBreakpoint;

import '../support/app_test_host.dart';

class _RouteSpy extends NavigatorObserver {
  final List<Route<dynamic>> pushed = <Route<dynamic>>[];

  @override
  void didPush(Route<dynamic> route, Route<dynamic>? previousRoute) {
    pushed.add(route);
  }
}

Future<_RouteSpy> _openLogin(WidgetTester tester, double width) async {
  tester.view.devicePixelRatio = 1.0;
  tester.view.physicalSize = Size(width, 900);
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
  group('登录页双形态', () {
    test('源码口径：showLoginPage 按整窗宽分派弹窗 / 全屏页', () {
      final source =
          File('lib/pages/login/login_page.dart').readAsStringSync();
      expect(source.contains('kAppTabBreakpoint'), isTrue);
      expect(source.contains('showAppDialog<void>('), isTrue);
      expect(source.contains('fullscreenDialog: true'), isTrue);
    });

    testWidgets('宽屏：非全屏弹窗（PopupRoute + 居中卡片，无 AppScaffold）',
        (tester) async {
      final spy = await _openLogin(tester, kAppTabBreakpoint + 200);

      // 路由形态：PopupRoute（弹窗），非 PageRoute。
      expect(spy.pushed.last, isA<PopupRoute<dynamic>>());
      expect(spy.pushed.last, isNot(isA<PageRoute<dynamic>>()));
      expect(find.byType(AppScaffold), findsNothing);
      expect(find.byKey(const Key('login-dialog-card')), findsOneWidget);
      final Rect card =
          tester.getRect(find.byKey(const Key('login-dialog-card')));
      expect(card.width, lessThan(kAppTabBreakpoint)); // 非全屏覆盖
      expect(card.height, lessThan(900));
      // 内容同构：分段控件 4 个 tab 可用。
      expect(find.text('扫码'), findsOneWidget);
    });

    testWidgets('窄屏：全屏覆盖页（PageRoute + AppScaffold）', (tester) async {
      final spy = await _openLogin(tester, kAppTabBreakpoint - 100);

      expect(spy.pushed.last, isA<PageRoute<dynamic>>());
      expect(find.byType(AppScaffold), findsOneWidget);
      expect(find.byKey(const Key('login-dialog-card')), findsNothing);
      expect(find.text('扫码'), findsOneWidget);
    });
  });
}
