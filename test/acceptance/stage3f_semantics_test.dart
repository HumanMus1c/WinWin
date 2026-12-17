// 阶段3F 无头验收（全库语义统一）。
//
// 断言口径：
//   ① 全库禁止把 `outline` 当文本/图标色（描边用法显式豁免）；
//   ② `TeakColorScheme.surface` 与页面背景同义，卡片/面板面统一走 `surfaceContainer`；
//   ③ 应用侧 `surface` 与库级 `MiuixColors.surface` 取值一致（跨体系语义对齐）；
//   ④ `primaryContainer` 观测项：应用侧为粉容器，库级保留默认（与 bdFun 一致）。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/theme/miuix_theme_bridge.dart';

/// 允许 `outline` 作描边的文件（该行或上一行为 border 声明）。
const Set<String> _borderFiles = <String>{
  'lib/common/widgets/app_top_bar_surface.dart',
  'lib/common/widgets/demo_editable.dart',
};

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

/// 前景色误用：`cs.outline` / `colors.outline`（排除 `outlineVariant`）。
final RegExp _foregroundUse = RegExp(r'(?:cs|\.colors)\.outline(?!Variant)');

/// 描边特征：本行或上一行出现 border 系列标识。
final RegExp _borderHint =
    RegExp(r'border|BorderSide|Border\.all', caseSensitive: false);

void main() {
  group('阶段3F·全库前景色审计', () {
    test('lib 内不得用 outline 作文本/图标色（描边豁免）', () {
      final offenders = <String>[];
      final lib = Directory('lib');
      expect(lib.existsSync(), isTrue, reason: '未在包根目录运行测试？');

      for (final entity in lib.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        final path = _rel(entity);
        final lines = entity.readAsLinesSync();
        for (var i = 0; i < lines.length; i++) {
          if (!_foregroundUse.hasMatch(lines[i])) continue;
          final prev = i > 0 ? lines[i - 1] : '';
          if (_borderFiles.contains(path) ||
              _borderHint.hasMatch(lines[i]) ||
              _borderHint.hasMatch(prev)) {
            continue;
          }
          offenders.add('$path:${i + 1}');
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: 'HyperOS 的 outline 只用于描边；文本/图标请用 onSurfaceVariant。'
            '命中：$offenders',
      );
    });
  });

  group('阶段3F·surface 语义对齐', () {
    test('应用侧 surface == background（页面底色）', () {
      expect(TeakColorScheme.light.surface, TeakColorScheme.light.background);
      expect(TeakColorScheme.dark.surface, TeakColorScheme.dark.background);
    });

    test('卡片/面板白面走 surfaceContainer', () {
      expect(TeakColorScheme.light.surfaceContainer, const Color(0xFFFFFFFF));
      expect(TeakColorScheme.dark.surfaceContainer, const Color(0xFF242424));
    });

    test('应用侧 surface 与库级 MiuixColors.surface 取值一致', () {
      expect(miuixBridgeLightColors().surface, TeakColorScheme.light.surface);
      expect(miuixBridgeDarkColors().surface, TeakColorScheme.dark.surface);
    });

    test('primaryContainer 观测项：应用侧粉容器 / 库级保留默认', () {
      // 应用侧（TeakColorScheme）承担品牌粉容器语义。
      expect(TeakColorScheme.light.primaryContainer, const Color(0xFFFFD9E3));
      // 库级映射与 bdFun 一致不覆盖（保留 flutter_miuix 默认），此处仅锁
      // 「不与应用侧粉容器混用」这一事实，避免误以为桥接已映射。
      expect(
        miuixBridgeLightColors().primaryContainer,
        isNot(TeakColorScheme.light.primaryContainer),
      );
    });
  });
}
