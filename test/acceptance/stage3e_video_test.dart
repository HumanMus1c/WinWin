// 阶段3E 无头验收（源码语义不变量 + 视频互动行渲染不变量）。
//
// 断言口径（D2-A 语义不变量）：
//   ① 视频页范围内禁止把 `outline` 当文本/图标色；
//   ② 播放器覆盖层禁止大面积高斯模糊（BackdropFilter / ImageFilter.blur）；
//   ③ 详情页保持「无页面级顶栏」形态：reserveTopStrip=false，玻璃返回钮由壳层
//      全局按钮提供（AppTopBarSurface + MiuixFrostedSurface）；
//   ④ 元信息骨架入口存在（_buildInfoSectionSkeleton / _buildDescSectionSkeleton）；
//   ⑤ 互动行六钮：图标/计数未激活态取 onSurfaceVariant，最小行高 56。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/pages/video/video_action_row.dart';
import 'package:winwin/theme/app_icons.dart';

import '../support/app_test_host.dart';

void main() {
  group('阶段3E·源码语义不变量', () {
    test('视频页范围内不得用 outline 作前景色（非 outlineVariant）', () {
      final offenders = <String>[];
      final outline = RegExp(r'\.outline(?!Variant)\b');

      final root = Directory('lib/pages/video');
      expect(root.existsSync(), isTrue, reason: '视频页目录不存在');

      for (final entity in root.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (outline.hasMatch(lines[i])) {
            offenders.add('${entity.path.replaceAll('\\', '/')}:${i + 1}');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'outline 是描边色，当文本/图标色会失去对比度；'
            '请改用 onSurfaceVariant。命中：$offenders',
      );
    });

    test('播放器覆盖层不得使用大面积高斯模糊', () {
      final source = File('lib/pages/video/player_panel.dart').readAsStringSync();
      expect(
        source.contains('BackdropFilter('),
        isFalse,
        reason: '覆盖层模糊会持续采样 D3D 视频纹理，HyperOS 方案要求实色/半透明',
      );
      expect(
        source.contains('ImageFilter.blur('),
        isFalse,
        reason: '播放器覆盖层不得创建高斯模糊滤镜',
      );
    });

    test('详情页保持无页面级顶栏 + 壳层玻璃返回钮', () {
      final detail = File('lib/pages/video/detail_page.dart').readAsStringSync();
      expect(detail.contains('reserveTopStrip: false'), isTrue,
          reason: '详情页不应为顶栏预留安全行（播放区贴顶）');

      final backButton =
          File('lib/core/shell/global_back_button.dart').readAsStringSync();
      expect(backButton.contains('AppTopBarSurface'), isTrue,
          reason: '返回钮材质应与首页顶栏同源（AppTopBarSurface）');
      expect(backButton.contains('MiuixFrostedSurface'), isTrue,
          reason: '返回钮应使用毛玻璃表面');
    });

    test('元信息骨架入口存在', () {
      final detail = File('lib/pages/video/detail_page.dart').readAsStringSync();
      expect(detail.contains('_buildInfoSectionSkeleton'), isTrue,
          reason: '元信息区应有骨架屏');
      expect(detail.contains('_buildDescSectionSkeleton'), isTrue,
          reason: '简介区应有骨架屏');
    });
  });

  group('阶段3E·渲染不变量', () {
    testWidgets('VideoActionRow 六钮未激活态取 onSurfaceVariant 且行高 ≥56',
        (tester) async {
      await tester.binding.setSurfaceSize(const Size(600, 240));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 560,
              child: VideoActionRow(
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
            ),
          ),
        ),
      );
      await tester.pump();

      final cs = AppThemeHost.tokensFor(Brightness.light).colors;
      final icons = tester.widgetList<AppIcon>(
        find.descendant(
          of: find.byType(VideoActionRow),
          matching: find.byType(AppIcon),
        ),
      );
      expect(icons, hasLength(6), reason: '互动行应为六钮');
      for (final icon in icons) {
        expect(icon.color, cs.onSurfaceVariant, reason: '未激活图标未取次要文字色');
      }

      final texts = tester.widgetList<Text>(
        find.descendant(
          of: find.byType(VideoActionRow),
          matching: find.byType(Text),
        ),
      );
      expect(texts, hasLength(6));
      for (final text in texts) {
        expect(text.style?.color, cs.onSurfaceVariant, reason: '未激活计数未取次要文字色');
      }

      final boxes = tester.widgetList<ConstrainedBox>(
        find.descendant(
          of: find.byType(VideoActionRow),
          matching: find.byType(ConstrainedBox),
        ),
      );
      expect(
        boxes.any((b) => b.constraints.minHeight >= 56),
        isTrue,
        reason: '互动钮最小行高应 ≥56',
      );
    });
  });
}
