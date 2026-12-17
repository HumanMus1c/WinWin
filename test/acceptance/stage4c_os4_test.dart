// 阶段4C 无头验收：OS4 审计（图标语义层 / 字号阶梯 / 圆角阶梯）。
//
// 断言口径：
//   ① 全库零裸 `Icon(Icons.*)`（图标一律走 AppIcons 语义层）；
//   ② 全库 `fontSize` 必须走 `AppFontSizes` 字号阶梯——禁止裸数字；
//      图标字形 `ParagraphStyle(fontSize: 460)` 为渲染尺寸，单独豁免；
//   ③ 旧 `Style.radius*` 与 `AppShapes.miuix` 保持同一阶梯
//      （6 / 12 / 14 / 16 / 23 / 32），防新代码引入阶梯外圆角。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';

void main() {
  group('阶段4C·图标语义层', () {
    test('lib 内零裸 Icon(Icons.*)', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('Icon(Icons.')) {
            offenders.add('${entity.path.replaceAll('\\', '/')}:${i + 1}');
          }
        }
      }
      expect(offenders, isEmpty,
          reason: '图标必须走 AppIcon(AppIcons.*()) 语义层：$offenders');
    });
  });

  group('阶段4C·字号阶梯', () {
    test('全库 fontSize 走 AppFontSizes（图标字形豁免）', () {
      final offenders = <String>[];
      final raw = RegExp(r'fontSize:\s*\d');

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!raw.hasMatch(lines[i])) continue;
          // Token 定义本身与图标字形渲染尺寸（ParagraphStyle）豁免。
          if (path.endsWith('theme/app_typography.dart')) continue;
          if (path.endsWith('common/widgets/level_icon.dart') &&
              lines[i].contains('460')) {
            continue;
          }
          offenders.add('$path:${i + 1}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: '字号必须取 AppFontSizes.*，禁止裸数字：$offenders',
      );
      expect(AppFontSizes.overline, 8);
      expect(AppFontSizes.caption, 9);
      expect(AppFontSizes.labelSmall, 10);
      expect(AppFontSizes.labelMedium, 11);
      expect(AppFontSizes.bodySmall, 12);
      expect(AppFontSizes.bodyMedium, 13);
      expect(AppFontSizes.bodyLarge, appBaseFontSize);
      expect(AppFontSizes.titleSmall, 15);
      expect(AppFontSizes.titleMedium, 16);
      expect(AppFontSizes.titleLarge, 17);
      expect(AppFontSizes.headlineSmall, 18);
      expect(AppFontSizes.headlineMedium, 19);
    });
  });

  group('阶段4C·颜色来源', () {
    test('theme 外零裸 Color(0x...)', () {
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = entity.path.replaceAll('\\', '/');
        if (path.startsWith('lib/theme/')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (lines[i].contains('Color(0x')) offenders.add('$path:${i + 1}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '硬编码颜色请登记到 AppDataColors / AppMediaColors / '
            'AppColors / TeakColorScheme：$offenders',
      );
    });
  });

  group('阶段4C·圆角阶梯', () {
    test('AppShapes.miuix 阶梯锁定为 6/12/14/16/23/32', () {
      expect(AppShapes.miuix.tiny.x, 6);
      expect(AppShapes.miuix.small.x, 12);
      expect(AppShapes.miuix.medium.x, 14);
      expect(AppShapes.miuix.large.x, 16);
      expect(AppShapes.miuix.extraLarge.x, 23);
      expect(AppShapes.miuix.floating.x, 32);
    });

    test('旧 Style.radius* 副本已退役（零残留）', () {
      // 阶段4D：旧常量已删除，新代码一律取 AppShapes.miuix。
      final offenders = <String>[];
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final text = entity.readAsStringSync();
        if (RegExp(r'Style\.radius\w+').hasMatch(text)) {
          offenders.add(entity.path.replaceAll('\\', '/'));
        }
      }
      expect(offenders, isEmpty, reason: '仍引用旧圆角常量：$offenders');
    });
  });
}
