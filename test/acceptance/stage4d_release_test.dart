// 阶段4D 最终验收（无头聚合门禁）。
//
// 把 3A–4C 锁定的全部规范收进一个可执行矩阵，作为发布前最后一道静态闸门：
//   ① 依赖出口：lib 零 flutter_miuix 直连、teak_ui 转出；
//   ② 颜色语义：零 outline 前景色（描边豁免）、surface == background、
//      theme 外零裸 Color(0x...)；
//   ③ 图标语义：零裸 Icon(Icons.*)；
//   ④ 字号阶梯：fontSize 走 AppFontSizes（裸数字零残留）；
//   ⑤ 圆角阶梯：AppShapes 6/12/14/16/23/32，Style.radius* 同值；
//   ⑥ 版本与产物标识：pubspec 版本格式合法、应用名 WinWin。
import 'dart:io';

import 'package:flutter/widgets.dart' show Size;
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';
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
      expect(TeakColorScheme.light.surface, TeakColorScheme.light.background);
      expect(TeakColorScheme.dark.surface, TeakColorScheme.dark.background);
    });

    test('theme 外零裸 Color(0x...)', () {
      final offenders = _dartFiles()
          .where((f) => !_rel(f).startsWith('lib/theme/'))
          .where((f) => f.readAsStringSync().contains('Color(0x'))
          .map(_rel)
          .toList();
      expect(offenders, isEmpty, reason: '硬编码颜色未登记 Token：$offenders');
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

    test('fontSize 走 AppFontSizes（裸数字零残留）', () {
      final offenders = <String>[];
      final raw = RegExp(r'fontSize:\s*\d');
      for (final file in _dartFiles()) {
        final path = _rel(file);
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!raw.hasMatch(lines[i])) continue;
          if (path.endsWith('theme/app_typography.dart')) continue;
          if (path.endsWith('common/widgets/level_icon.dart') &&
              lines[i].contains('460')) {
            continue;
          }
          offenders.add('$path:${i + 1}');
        }
      }
      expect(offenders, isEmpty, reason: '字号未走 Token：$offenders');
      expect(AppFontSizes.bodyLarge, appBaseFontSize);
      expect(AppFontSizes.headlineMedium, 19);
    });
  });

  group('4D·圆角阶梯', () {
    test('AppShapes.miuix 阶梯锁定，旧 Style.radius* 零残留', () {
      expect(AppShapes.miuix.tiny.x, 6);
      expect(AppShapes.miuix.small.x, 12);
      expect(AppShapes.miuix.medium.x, 14);
      expect(AppShapes.miuix.large.x, 16);
      expect(AppShapes.miuix.extraLarge.x, 23);
      expect(AppShapes.miuix.floating.x, 32);

      final offenders = _dartFiles()
          .where((f) => RegExp(r'Style\.radius\w+').hasMatch(f.readAsStringSync()))
          .map(_rel)
          .toList();
      expect(offenders, isEmpty, reason: '旧圆角常量仍有引用：$offenders');
    });
  });

  group('4D·Token 收敛', () {
    test('静态 Token 不经 TeakTheme', () {
      final offenders = <String>[];
      final pattern = RegExp(
        r'(?:tokens|TeakTheme\.of\(context\))\.(?:shapes|chrome|typography)\b',
      );
      for (final file in _dartFiles()) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (pattern.hasMatch(lines[i])) offenders.add('${_rel(file)}:${i + 1}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '形状/外壳/字距请直接取 AppShapes/AppChrome/AppTypography：$offenders',
      );
    });

    test('TeakTokens 仅保留主题相关字段', () {
      final source = File(
        'packages/teak_ui/lib/src/theme/teak_theme.dart',
      ).readAsStringSync();
      expect(source.contains('class TeakColorScheme'), isTrue);
      expect(source.contains('class TeakTokens'), isTrue);
      expect(source.contains('class TeakTheme'), isTrue);
      expect(source.contains('MiuixColors miuix'), isFalse,
          reason: 'TeakTokens 不应承载 flutter_miuix 桥配色');
      expect(source.contains('AppShapes shapes'), isFalse);
      expect(source.contains('AppTypography typography'), isFalse);
      expect(source.contains('AppChrome chrome'), isFalse);
      expect(source.contains('AppTextStyles'), isFalse);
      expect(
        File('lib/core/shell/app_theme_host.dart').existsSync(),
        isFalse,
        reason: 'App 侧主题宿主应已迁入 teak_ui',
      );
      expect(AppShapes.miuix.small.x, 12);
    });

    test('文本槽位零残留（统一 tokens.ink）', () {
      final offenders = <String>[];
      final slot = RegExp(
        r'\.text\.(?:titleLarge|titleMedium|titleSmall|bodyLarge|bodyMedium|'
        r'bodySmall|labelLarge|labelMedium|labelSmall|headlineSmall)\b',
      );
      for (final file in _dartFiles()) {
        final lines = file.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (slot.hasMatch(lines[i])) offenders.add('${_rel(file)}:${i + 1}');
        }
      }
      expect(
        offenders,
        isEmpty,
        reason: '文本样式请统一取 tokens.ink + AppFontSizes：$offenders',
      );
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
