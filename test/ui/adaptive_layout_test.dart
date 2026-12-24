import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'package:winwin/ui/adaptive/adaptive.dart';

import '../support/app_test_host.dart';

void main() {
  group('AdaptiveBreakpoints 断点与列数公式', () {
    test('档位边界：XS / SM / MD / LG', () {
      expect(AdaptiveBreakpoints.sizeClassOf(759), AdaptiveSizeClass.xs);
      expect(AdaptiveBreakpoints.sizeClassOf(760), AdaptiveSizeClass.sm);
      expect(AdaptiveBreakpoints.sizeClassOf(772), AdaptiveSizeClass.sm);
      expect(AdaptiveBreakpoints.sizeClassOf(1151), AdaptiveSizeClass.sm);
      expect(AdaptiveBreakpoints.sizeClassOf(1152), AdaptiveSizeClass.md);
      expect(AdaptiveBreakpoints.sizeClassOf(1279), AdaptiveSizeClass.md);
      expect(AdaptiveBreakpoints.sizeClassOf(1280), AdaptiveSizeClass.lg);
      expect(AdaptiveBreakpoints.sizeClassOf(1360), AdaptiveSizeClass.lg);
    });

    test('列数公式 floor((宽 + 间距) / (最小项宽 + 间距))', () {
      expect(
        AdaptiveBreakpoints.columns(
          contentWidth: 740,
          minItemWidth: 170,
          gap: 12,
        ),
        4,
      );
      expect(
        AdaptiveBreakpoints.columns(
          contentWidth: 410,
          minItemWidth: 170,
          gap: 12,
        ),
        2,
      );
      expect(
        AdaptiveBreakpoints.columns(
          contentWidth: 740,
          minItemWidth: 140,
          gap: 8,
        ),
        5,
      );
      expect(
        AdaptiveBreakpoints.columns(contentWidth: 200, minItemWidth: 170),
        1,
      );
      expect(
        AdaptiveBreakpoints.columns(contentWidth: 0, minItemWidth: 170),
        1,
      );
      expect(
        AdaptiveBreakpoints.columns(
          contentWidth: 9999,
          minItemWidth: 170,
          gap: 12,
          maxColumns: 6,
        ),
        6,
      );
    });

    test('断点阶梯：默认 1 → 3 在 MD 切换', () {
      expect(
        AdaptiveBreakpoints.steppedColumns(772, kAdaptiveOneToThreeSteps),
        1,
      );
      expect(
        AdaptiveBreakpoints.steppedColumns(1152, kAdaptiveOneToThreeSteps),
        3,
      );
      expect(
        AdaptiveBreakpoints.steppedColumns(1360, kAdaptiveOneToThreeSteps),
        3,
      );
    });
  });

  group('AdaptiveStack：一行一个 ↔ 一行三个', () {
    Widget host(double width) {
      return appTestHost(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: AdaptiveStack(
              spacing: 12,
              wideSpacing: 16,
              children: const <Widget>[
                SizedBox(key: Key('a'), height: 40, child: Text('A')),
                SizedBox(key: Key('b'), height: 40, child: Text('B')),
                SizedBox(key: Key('c'), height: 40, child: Text('C')),
              ],
            ),
          ),
        ),
      );
    }

    testWidgets('内容宽 1152（窗口 1280）→ 一行三个', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host(1152));
      await tester.pump();

      final a = tester.getTopLeft(find.byKey(const Key('a')));
      final b = tester.getTopLeft(find.byKey(const Key('b')));
      final c = tester.getTopLeft(find.byKey(const Key('c')));
      expect(a.dy, moreOrLessEquals(b.dy, epsilon: 0.01));
      expect(b.dy, moreOrLessEquals(c.dy, epsilon: 0.01));
      expect(a.dx < b.dx, isTrue);
      expect(b.dx < c.dx, isTrue);
      expect(
        tester.getSize(find.byKey(const Key('a'))).width,
        moreOrLessEquals((1152 - 16 * 2) / 3, epsilon: 0.05),
      );
    });

    testWidgets('内容宽 1151（窗口不足 1280）→ 纵向一行一个', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host(1151));
      await tester.pump();

      final a = tester.getTopLeft(find.byKey(const Key('a')));
      final b = tester.getTopLeft(find.byKey(const Key('b')));
      final c = tester.getTopLeft(find.byKey(const Key('c')));
      expect(a.dx, moreOrLessEquals(b.dx, epsilon: 0.01));
      expect(b.dx, moreOrLessEquals(c.dx, epsilon: 0.01));
      expect(a.dy < b.dy, isTrue);
      expect(b.dy < c.dy, isTrue);
      expect(
        tester.getSize(find.byKey(const Key('a'))).width,
        moreOrLessEquals(1151, epsilon: 0.05),
      );
    });

    testWidgets('未登录只剩两项时按实际数量均分（不留守空列）', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        appTestHost(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 1152,
              child: AdaptiveStack(
                spacing: 0,
                wideSpacing: 0,
                children: const <Widget>[
                  SizedBox(key: Key('a'), height: 40, child: Text('A')),
                  SizedBox(key: Key('b'), height: 40, child: Text('B')),
                ],
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      expect(
        tester.getSize(find.byKey(const Key('a'))).width,
        moreOrLessEquals(576, epsilon: 0.05),
      );
    });
  });

  group('AdaptiveGrid：按内容宽自动算列数', () {
    testWidgets('740 宽最小项 170 → 4 列', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        appTestHost(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 740,
              child: AdaptiveGrid(
                minItemWidth: 170,
                spacing: 12,
                runSpacing: 14,
                children: List<Widget>.generate(
                  8,
                  (int i) => SizedBox(
                    key: Key('g$i'),
                    height: 40,
                    child: Text('$i'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final p0 = tester.getTopLeft(find.byKey(const Key('g0')));
      final p1 = tester.getTopLeft(find.byKey(const Key('g1')));
      final p2 = tester.getTopLeft(find.byKey(const Key('g2')));
      final p3 = tester.getTopLeft(find.byKey(const Key('g3')));
      final p4 = tester.getTopLeft(find.byKey(const Key('g4')));
      expect(p0.dy, moreOrLessEquals(p1.dy, epsilon: 0.01));
      expect(p1.dy, moreOrLessEquals(p2.dy, epsilon: 0.01));
      expect(p2.dy, moreOrLessEquals(p3.dy, epsilon: 0.01));
      expect(p4.dy > p3.dy, isTrue);
      expect(
        tester.getSize(find.byKey(const Key('g0'))).width,
        moreOrLessEquals((740 - 12 * 3) / 4, epsilon: 0.05),
      );
    });

    testWidgets('三列卡内 410 宽 → 2 列（四列内容自动降列）', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        appTestHost(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 410,
              child: AdaptiveGrid(
                minItemWidth: 170,
                spacing: 12,
                runSpacing: 14,
                children: List<Widget>.generate(
                  4,
                  (int i) => SizedBox(
                    key: Key('g$i'),
                    height: 40,
                    child: Text('$i'),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();
      final p0 = tester.getTopLeft(find.byKey(const Key('g0')));
      final p1 = tester.getTopLeft(find.byKey(const Key('g1')));
      final p2 = tester.getTopLeft(find.byKey(const Key('g2')));
      expect(p0.dy, moreOrLessEquals(p1.dy, epsilon: 0.01));
      expect(p2.dy > p1.dy, isTrue);
      expect(
        tester.getSize(find.byKey(const Key('g0'))).width,
        moreOrLessEquals((410 - 12) / 2, epsilon: 0.05),
      );
    });
  });

  group('AdaptiveInline：窄窗堆叠 ↔ 宽窗并排', () {
    Widget host(double width) {
      return appTestHost(
        Align(
          alignment: Alignment.topLeft,
          child: SizedBox(
            width: width,
            child: AdaptiveInline(
              leading: const SizedBox(key: Key('lead'), height: 50, child: Text('L')),
              trailing: const SizedBox(key: Key('trail'), height: 50, child: Text('T')),
              stackedDivider: const SizedBox(height: 1),
              wideDivider: const SizedBox(key: Key('vdiv'), width: 1, height: 32),
            ),
          ),
        ),
      );
    }

    testWidgets('内容宽 1152 → 并排，leading 压缩至约 32%', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host(1152));
      await tester.pump();

      final lead = tester.getRect(find.byKey(const Key('lead')));
      final trail = tester.getRect(find.byKey(const Key('trail')));
      expect(lead.width, moreOrLessEquals(1152 * 0.32, epsilon: 0.1));
      expect(trail.left > lead.right, isTrue);
      expect(trail.top, moreOrLessEquals(lead.top, epsilon: 0.01));
      expect(find.byKey(const Key('vdiv')), findsOneWidget);
    });

    testWidgets('内容宽 772 → 纵向堆叠，leading 占满宽', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1000, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(host(772));
      await tester.pump();

      final lead = tester.getRect(find.byKey(const Key('lead')));
      final trail = tester.getRect(find.byKey(const Key('trail')));
      expect(lead.width, moreOrLessEquals(772, epsilon: 0.1));
      expect(trail.top >= lead.bottom, isTrue);
      expect(find.byKey(const Key('vdiv')), findsNothing);
    });

    testWidgets('AdaptiveContainer 页面作用域：卡片内边距不改变断点判定', (tester) async {
      await tester.binding.setSurfaceSize(const Size(1400, 600));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      await tester.pumpWidget(
        appTestHost(
          Align(
            alignment: Alignment.topLeft,
            child: SizedBox(
              width: 1152,
              child: AdaptiveContainer(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: AdaptiveInline(
                    leading: const SizedBox(
                      key: Key('lead'),
                      height: 50,
                      child: Text('L'),
                    ),
                    trailing: const SizedBox(
                      key: Key('trail'),
                      height: 50,
                      child: Text('T'),
                    ),
                    wideDivider: const SizedBox(
                      key: Key('vdiv'),
                      width: 1,
                      height: 32,
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      await tester.pump();

      final lead = tester.getRect(find.byKey(const Key('lead')));
      final trail = tester.getRect(find.byKey(const Key('trail')));
      // 页面内容宽 1152 命中 MD → 并排；leading 按卡片内实际宽 1112 的 32% 压缩
      expect(lead.width, moreOrLessEquals(1112 * 0.32, epsilon: 0.1));
      expect(trail.left > lead.right, isTrue);
      expect(trail.top, moreOrLessEquals(lead.top, epsilon: 0.01));
      expect(find.byKey(const Key('vdiv')), findsOneWidget);
    });
  });
}
