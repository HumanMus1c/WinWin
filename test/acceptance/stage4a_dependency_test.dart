// 阶段4A 无头验收：过渡依赖出口收敛。
//
// 断言口径：
//   ① `lib/` 内零 `package:flutter_miuix` 直连导入（全部经 `teak_ui` 转出）；
//   ② `teak_ui` 的 barrel 显式转出 flutter_miuix（唯一出口）；
//   ③ 过渡期依赖仍保留在 pubspec（根工程 + teak_ui 包），不提前物理移除；
//   ④ 出口收敛覆盖到位：`lib/` 内引用 teak_ui 的文件数不低于基线 90。
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

const String _miuixImport = "import 'package:flutter_miuix";
const String _teakImport = "import 'package:teak_ui/teak_ui.dart'";
const String _miuixExport = "export 'package:flutter_miuix/miuix.dart'";

String _rel(FileSystemEntity e) => e.path.replaceAll('\\', '/');

void main() {
  group('阶段4A·依赖出口收敛', () {
    test('lib 内零 flutter_miuix 直连导入', () {
      final offenders = <String>[];
      final lib = Directory('lib');
      expect(lib.existsSync(), isTrue, reason: '未在包根目录运行测试？');

      for (final entity in lib.listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.readAsStringSync().contains(_miuixImport)) {
          offenders.add(_rel(entity));
        }
      }

      expect(
        offenders,
        isEmpty,
        reason: '应用侧应统一经 teak_ui 出口消费 miuix，'
            '以下文件仍直连 flutter_miuix：$offenders',
      );
    });

    test('teak_ui barrel 转出 flutter_miuix', () {
      final barrel = File('packages/teak_ui/lib/teak_ui.dart');
      expect(barrel.existsSync(), isTrue, reason: '缺少 teak_ui barrel');
      expect(barrel.readAsStringSync().contains(_miuixExport), isTrue,
          reason: 'teak_ui 必须显式转出 flutter_miuix 作为唯一出口');
    });

    test('过渡期依赖仍保留在 pubspec', () {
      final root = File('pubspec.yaml').readAsStringSync();
      expect(RegExp(r'^\s*flutter_miuix\s*:', multiLine: true).hasMatch(root),
          isTrue, reason: '过渡期根工程仍应声明 flutter_miuix');

      final teak = File('packages/teak_ui/pubspec.yaml').readAsStringSync();
      expect(RegExp(r'^\s*flutter_miuix\s*:', multiLine: true).hasMatch(teak),
          isTrue, reason: 'teak_ui 应声明 flutter_miuix 依赖');
    });

    test('出口收敛覆盖 ≥90 个 lib 文件', () {
      var count = 0;
      for (final entity in Directory('lib').listSync(recursive: true)) {
        if (entity is! File || !entity.path.endsWith('.dart')) continue;
        if (entity.readAsStringSync().contains(_teakImport)) count++;
      }
      expect(count, greaterThanOrEqualTo(90),
          reason: '经 teak_ui 出口的文件数异常偏低（实际 $count）');
    });
  });
}
