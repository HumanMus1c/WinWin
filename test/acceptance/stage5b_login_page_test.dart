// 阶段5B·组件内化第二批（登录页：Button / TextField）。
//
// 断言口径：
//   ① 登录页不再直连 flutter_miuix 的 Button / TextField / Divider，改用 Teak 组件；
//   ② Teak 组件当前临时委托 flutter_miuix（后续批次替换实现）；
//   ③ 根级 MaterialLocalizations 可用——文本框选择工具栏构建于根 Overlay，
//      MiuixCompat 作用域覆盖不到，缺失时 release 空断言崩溃（2026-12-17 复盘）；
//   ④ TeakButton / TeakTextField 的可渲染与输入行为不变。
import 'dart:io';

import 'package:flutter/material.dart' as legacy;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart' show TeakButton, TeakTextField;

import '../support/app_test_host.dart';

void main() {
  group('阶段5B·登录页组件内化', () {
    test('登录页使用 Teak 组件，不再直连 flutter_miuix 控件', () {
      final source =
          File('lib/pages/login/login_page.dart').readAsStringSync();
      expect(source.contains('MiuixButton('), isFalse);
      expect(source.contains('MiuixTextField('), isFalse);
      expect(source.contains('MiuixHorizontalDivider('), isFalse);
      expect(source.contains('TeakButton('), isTrue);
      expect(source.contains('TeakHorizontalDivider('), isTrue);
    });

    test('AppTextField / AppPrimaryButton 经 Teak 组件实现', () {
      final source =
          File('lib/ui/components/app_components.dart').readAsStringSync();
      expect(source.contains('MiuixTextField('), isFalse);
      expect(source.contains('MiuixButton('), isFalse);
      expect(source.contains('MiuixCompat('), isFalse);
      expect(source.contains('TeakTextField('), isTrue);
      expect(source.contains('TeakButton('), isTrue);
    });

    test('Teak Button / TextField 为 teak_ui 原生实现（不再委托 flutter_miuix）',
        () {
      final button = File(
        'packages/teak_ui/lib/src/components/teak_button.dart',
      ).readAsStringSync();
      final field = File(
        'packages/teak_ui/lib/src/components/teak_text_field.dart',
      ).readAsStringSync();
      expect(button.contains("import 'package:flutter_miuix"), isFalse);
      expect(field.contains("import 'package:flutter_miuix"), isFalse);
      expect(button.contains('RoundedSuperellipseBorder('), isTrue);
      expect(field.contains('RoundedSuperellipseBorder('), isTrue);
      // 输入内核仍是 SDK TextField（行为稳定），兼容宿主已内化。
      expect(field.contains('TextField('), isTrue);
      expect(field.contains('_TeakFieldHost'), isTrue);
    });

    test('AppShell 根级提供 Global Material 本地化委托', () {
      final source = File('lib/core/shell/app_shell.dart').readAsStringSync();
      expect(source.contains('GlobalMaterialLocalizations.delegate'), isTrue);
    });
  });

  group('阶段5B·根级本地化', () {
    testWidgets('根级 MaterialLocalizations 可用（选择工具栏崩溃回归）',
        (tester) async {
      late legacy.MaterialLocalizations localizations;
      await tester.pumpWidget(
        appTestHost(
          Builder(
            builder: (context) {
              localizations = legacy.MaterialLocalizations.of(context);
              return const SizedBox.shrink();
            },
          ),
        ),
      );
      expect(localizations.copyButtonLabel, isNotEmpty);
      expect(localizations.pasteButtonLabel, isNotEmpty);
    });
  });

  group('阶段5B·Teak 组件行为', () {
    testWidgets('TeakButton 点击回调可达', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: TeakButton(
              onPressed: () => tapped = true,
              child: const Text('登录'),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TeakButton));
      await tester.pump();
      expect(tapped, isTrue);
    });

    testWidgets('TeakTextField 输入更新控制器', (tester) async {
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        appTestHost(
          TeakTextField(controller: controller, label: '账号'),
        ),
      );
      await tester.enterText(find.byType(TeakTextField), 'demo');
      await tester.pump();
      expect(controller.text, 'demo');
    });

    testWidgets('TeakTextField：前导图标距输入框边缘 16dp', (tester) async {
      const iconKey = Key('teak-leading-icon');
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 320,
              child: TeakTextField(
                label: '账号',
                leadingIcon: const SizedBox(
                  key: iconKey,
                  width: 20,
                  height: 20,
                ),
              ),
            ),
          ),
        ),
      );
      final double fieldLeft =
          tester.getTopLeft(find.byType(TeakTextField)).dx;
      final double iconLeft = tester.getTopLeft(find.byKey(iconKey)).dx;
      expect(iconLeft - fieldLeft, 16);
    });

    testWidgets('TeakTextField：聚焦/输入不改变高度，占位不位移', (tester) async {
      // Teak 规范：静态占位（输入后消失）+ 聚焦仅改描边，尺寸恒定。
      final controller = TextEditingController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: SizedBox(
              width: 320,
              child: TeakTextField(controller: controller, label: '账号'),
            ),
          ),
        ),
      );

      final double heightBefore =
          tester.getSize(find.byType(TeakTextField)).height;
      final Offset placeholderBefore = tester.getTopLeft(find.text('账号'));

      await tester.tap(find.byType(TeakTextField));
      await tester.pumpAndSettle();
      expect(tester.getSize(find.byType(TeakTextField)).height, heightBefore);
      expect(tester.getTopLeft(find.text('账号')), placeholderBefore);

      await tester.enterText(find.byType(TeakTextField), 'demo');
      await tester.pump();
      expect(find.text('账号'), findsNothing);
      expect(tester.getSize(find.byType(TeakTextField)).height, heightBefore);
    });
  });
}
