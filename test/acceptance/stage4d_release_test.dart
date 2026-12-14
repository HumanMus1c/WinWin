// 阶段4D 最终验收（无头聚合门禁）。
//
// 把 3A–4C 锁定的全部规范收进一个可执行矩阵，作为发布前最后一道静态闸门：
//   ① 依赖出口：lib 零 flutter_miuix 直连、teak_ui 转出；
//   ② 颜色语义：零 outline 前景色（描边豁免）、surface == background；
//   ③ 图标语义：零裸 Icon(Icons.*)；
//   ④ 字号阶梯：fontSize 全为整数；
//   ⑤ 圆角阶梯：AppShapes 6/12/14/16/23/32，Style.radius* 同值；
//   ⑥ 版本与产物标识：pubspec 版本格式合法、应用名 WinWin。
import 'dart:io';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/profile/widgets/profile_horizontal_section.dart';

import '../support/app_test_host.dart';

const Set<String> _borderAllow = <String>{
  'lib/common/widgets/app_top_bar_surface.dart',
  'lib/common/widgets/demo_editable.dart',
};

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

Iterable<File> _dartFiles() => Directory('lib')
    .listSync(recursive: true)
    .whereType<File>()
    .where((f) => f.path.endsWith('.dart'));

void main() {
  group('4D·依赖出口', () {
    test('lib 零 flutter_miuix 直连', () {
      final offenders = _dartFiles()
          .where((f) => f.readAsStringSync().contains("import 'package:flutter_miuix"))
          .map(_rel)
          .toList();
      expect(offenders, isEmpty, reason: '仍直连 flutter_miuix：$offenders');
    });

    test('teak_ui barrel 转出 flutter_miuix', () {
      final barrel = File('packages/teak_ui/lib/teak_ui.dart').readAsStringSync();
      expect(barrel.contains("export 'package:flutter_miuix/miuix.dart'"), isTrue);
    });
  });

  group('4D·颜色语义', () {
    test('零 outline 前景色（描边豁免）', () {
      final offenders = <String>[];
      final use = RegExp(r'(?:cs|\.colors)\.outline(?!Variant)');
      final border = RegExp(r'border|BorderSide|Border\.all', caseSensitive: false);

      for (final file in _dartFiles()) {
        final path = _rel(file);
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!use.hasMatch(lines[i])) continue;
          final prev = i > 0 ? lines[i - 1] : '';
          if (_borderAllow.contains(path) ||
              border.hasMatch(lines[i]) ||
              border.hasMatch(prev)) {
            continue;
          }
          offenders.add('$path:${i + 1}');
        }
      }
      expect(offenders, isEmpty, reason: 'outline 被当作前景色：$offenders');
    });

    test('surface == background（页面底色同义）', () {
      expect(AppPalette.light.surface, AppPalette.light.background);
      expect(AppPalette.dark.surface, AppPalette.dark.background);
    });
  });

  group('4D·图标与字号', () {
    test('零裸 Icon(Icons.*)', () {
      final offenders = _dartFiles()
          .where((f) => f.readAsStringSync().contains('Icon(Icons.'))
          .map(_rel)
          .toList();
      expect(offenders, isEmpty, reason: '图标未走语义层：$offenders');
    });

    test('fontSize 全为整数', () {
      final offenders = <String>[];
      final decimal = RegExp(r'fontSize:\s*\d+\.\d+');
      for (final file in _dartFiles()) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (decimal.hasMatch(lines[i])) offenders.add('${_rel(file)}:${i + 1}');
        }
      }
      expect(offenders, isEmpty, reason: '存在非整数字号：$offenders');
    });
  });

  group('4D·圆角阶梯', () {
    test('AppShapes.miuix 与 Style.radius* 同阶梯', () {
      expect(AppShapes.miuix.tiny.x, 6);
      expect(AppShapes.miuix.small.x, 12);
      expect(AppShapes.miuix.medium.x, 14);
      expect(AppShapes.miuix.large.x, 16);
      expect(AppShapes.miuix.extraLarge.x, 23);
      expect(AppShapes.miuix.floating.x, 32);

      expect(Style.radiusXs, AppShapes.miuix.tiny.x);
      expect(Style.radiusSm, AppShapes.miuix.tiny.x);
      expect(Style.radiusMd, AppShapes.miuix.small.x);
      expect(Style.radiusLg, AppShapes.miuix.medium.x);
      expect(Style.radiusXl, AppShapes.miuix.extraLarge.x);
      expect(Style.radiusFloating, AppShapes.miuix.floating.x);
    });
  });

  group('4D·版本与产物标识', () {
    test('pubspec 版本格式与产品名合法', () {
      final pubspec = File('pubspec.yaml').readAsStringSync();
      final version =
          RegExp(r'^version:\s*(\S+)$', multiLine: true).firstMatch(pubspec);
      expect(version, isNotNull, reason: 'pubspec 缺少 version');
      expect(RegExp(r'^\d+\.\d+\.\d+(\+\d+)?$').hasMatch(version!.group(1)!),
          isTrue,
          reason: '版本号应满足 x.y.z 或 x.y.z+build：${version.group(1)}');
      expect(pubspec.contains('name: winwin'), isTrue);
      expect(pubspec.contains('flutter_miuix:'), isTrue,
          reason: '过渡期依赖仍应显式声明');
    });
  });

  group('4D·紧凑骨架', () {
    testWidgets('ProfileCardSkeleton 在 120dp 高度不溢出', (tester) async {
      await tester.binding.setSurfaceSize(const Size(800, 400));
      addTearDown(() => tester.binding.setSurfaceSize(null));

      await tester.pumpWidget(
        appTestHost(const ProfileCardSkeleton(height: 120)),
      );
      await tester.pump();

      expect(tester.takeException(), isNull,
          reason: '紧凑高度骨架出现溢出（个人页横向卡片）');
    });
  });
}
