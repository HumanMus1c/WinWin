// 阶段4C 无头验收：OS4 审计（图标语义层 / 字号阶梯 / 圆角阶梯）。
//
// 断言口径：
//   ① 全库零裸 `Icon(Icons.*)`（图标一律走 AppIcons 语义层）；
//   ② 全库 `fontSize` 只允许整数——半像素字号会让 100%/125%/150% 三档
//      缩放下的基线不一致（OS4 字号阶梯为整数）；
//   ③ 旧 `Style.radius*` 与 `AppShapes.miuix` 保持同一阶梯
//      （6 / 12 / 14 / 16 / 23 / 32），防新代码引入阶梯外圆角。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/theme/app_shapes.dart';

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
    test('全库 fontSize 均为整数', () {
      final offenders = <String>[];
      final half = RegExp(r'fontSize:\s*\d+\.\d+');

      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (half.hasMatch(lines[i])) {
            offenders.add('${entity.path.replaceAll('\\', '/')}:${i + 1}');
          }
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'OS4 字号阶梯为整数；半像素字号请四舍五入到相邻整数：$offenders',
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
