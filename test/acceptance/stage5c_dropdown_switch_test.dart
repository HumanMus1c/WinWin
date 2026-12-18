// 阶段5C·下拉与开关内化（Teak 原生实现）。
//
// 断言口径：
//   ① 登录页零 Miuix 下拉/弹层直连，改经 TeakDropdown* + AppPopupMenu；
//   ② 开关全库零 MiuixSwitch 直连（AppSwitch / 设置行 / 播放器面板）；
//   ③ TeakSwitch / TeakDropdown 不依赖 flutter_miuix；
//   ④ TeakSwitch 点击切换、禁用不响应；AppPopupMenu 选择回调并收起。
import 'dart:io';

import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:teak_ui/teak_ui.dart'
    show
        TeakDropdownEntry,
        TeakDropdownItem,
        TeakDropdownMenu,
        TeakSwitch,
        TeakTextField;

import 'package:winwin/common/widgets/app_popup_menu.dart' show AppPopupMenu;
import 'package:winwin/models/common/country_code.dart';
import 'package:winwin/ui/components/app_components.dart' show AppSwitch;

import '../support/app_test_host.dart';

void main() {
  group('阶段5C·源码闸门', () {
    test('登录页零 Miuix 下拉/旧弹层直连，改用 TeakDropdownMenu', () {
      final source =
          File('lib/pages/login/login_page.dart').readAsStringSync();
      expect(source.contains('MiuixPopupMenu'), isFalse);
      expect(source.contains('MiuixDropdown'), isFalse);
      expect(source.contains('AppPopupMenu('), isFalse);
      expect(source.contains('TeakDropdownMenu('), isTrue);
      expect(source.contains('TeakDropdownEntry('), isTrue);
      expect(source.contains('TeakDropdownItem('), isTrue);
    });

    test('登录页国家码来自官方接口快照（18 + 222 条）', () {
      expect(BiliCountryCodes.common.length, 18);
      expect(BiliCountryCodes.others.length, 222);
      expect(BiliCountryCodes.all.length, 240);
      expect(BiliCountryCodes.common.first.name, '中国大陆');
      expect(BiliCountryCodes.common.first.dialCode, 86);
      expect(
        BiliCountryCodes.all.every((c) => c.id > 0 && c.dialCode > 0),
        isTrue,
      );
      expect(
        BiliCountryCodes.all.map((c) => c.id).toSet().length,
        BiliCountryCodes.all.length,
      );
      expect(
        BiliCountryCodes.all.any(
          (c) => c.name == '中国香港特别行政区' && c.dialCode == 852,
        ),
        isTrue,
      );
    });

    test('弹层壳改用 Teak 下拉数据模型与 Teak 分割线', () {
      final source =
          File('lib/common/widgets/app_popup_menu.dart').readAsStringSync();
      expect(source.contains('MiuixDropdown'), isFalse);
      expect(source.contains('MiuixHorizontalDivider'), isFalse);
      expect(source.contains('TeakDropdownEntry'), isTrue);
      expect(source.contains('TeakHorizontalDivider'), isTrue);
      expect(source.contains('AppPopupMenuRow'), isTrue);
    });

    test('开关消费面零 MiuixSwitch 直连', () {
      final consumers = <String>[
        'lib/ui/components/app_components.dart',
        'lib/pages/setting/widgets/set_switch_item.dart',
        'lib/pages/video/sponsor_block_panel.dart',
        'lib/pages/video/danmaku_settings_panel.dart',
        'lib/common/widgets/demo_player_chrome.dart',
      ];
      for (final path in consumers) {
        final source = File(path).readAsStringSync();
        expect(source.contains('MiuixSwitch('), isFalse, reason: path);
        expect(source.contains('MiuixSwitchPreference'), isFalse, reason: path);
      }
      expect(
        File('lib/ui/components/app_components.dart')
            .readAsStringSync()
            .contains('TeakSwitch('),
        isTrue,
      );
    });

    test('Teak Switch / Dropdown 不依赖 flutter_miuix', () {
      final switchSource = File(
        'packages/teak_ui/lib/src/components/teak_switch.dart',
      ).readAsStringSync();
      final dropdownSource = File(
        'packages/teak_ui/lib/src/components/teak_dropdown.dart',
      ).readAsStringSync();
      expect(
        switchSource.contains("import 'package:flutter_miuix"),
        isFalse,
      );
      expect(
        dropdownSource.contains("import 'package:flutter_miuix"),
        isFalse,
      );
    });
  });

  group('阶段5C·TeakSwitch 行为', () {
    testWidgets('点击切换并回调新值', (tester) async {
      var value = false;
      await tester.pumpWidget(
        appTestHost(
          StatefulBuilder(
            builder: (context, setState) => Center(
              child: TeakSwitch(
                value: value,
                onChanged: (v) => setState(() => value = v),
              ),
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TeakSwitch));
      await tester.pumpAndSettle();
      expect(value, isTrue);

      await tester.tap(find.byType(TeakSwitch));
      await tester.pumpAndSettle();
      expect(value, isFalse);
    });

    testWidgets('禁用态不响应点击', (tester) async {
      var changed = false;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: TeakSwitch(
              value: false,
              enabled: false,
              onChanged: (_) => changed = true,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(TeakSwitch));
      await tester.pump();
      expect(changed, isFalse);
    });

    testWidgets('AppSwitch 渲染为 TeakSwitch', (tester) async {
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: AppSwitch(value: true, onChanged: (_) {}),
          ),
        ),
      );
      expect(find.byType(TeakSwitch), findsOneWidget);
    });
  });

  group('阶段5C·TeakDropdownMenu 行为', () {
    testWidgets('打开 → 搜索过滤 → 选择回调并收起', (tester) async {
      var picked = '';
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: TeakDropdownMenu(
              title: '选择国际冠码',
              searchHint: '搜索国家/地区或冠码',
              entries: [
                TeakDropdownEntry(
                  items: [
                    TeakDropdownItem(
                      text: '中国大陆  +86',
                      onClick: () => picked = '86',
                    ),
                    TeakDropdownItem(
                      text: '中国香港特别行政区  +852',
                      onClick: () => picked = '852',
                    ),
                    TeakDropdownItem(
                      text: '日本  +81',
                      onClick: () => picked = '81',
                    ),
                  ],
                ),
              ],
              child: const Text('+86'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('+86'));
      // 首帧测量 → 启动生长动画；多泵几帧确保测量帧与动画起点都被处理。
      for (var i = 0; i < 5; i++) {
        await tester.pump(const Duration(milliseconds: 60));
      }
      expect(find.text('选择国际冠码'), findsOneWidget);
      expect(find.text('日本  +81'), findsOneWidget);

      await tester.enterText(find.byType(TeakTextField), '香港');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 80));
      expect(find.text('日本  +81'), findsNothing);
      expect(find.text('中国香港特别行政区  +852'), findsOneWidget);

      await tester.tap(find.text('中国香港特别行政区  +852'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(picked, '852');
      expect(find.text('中国香港特别行政区  +852'), findsNothing);
    });
  });

  group('阶段5C·AppPopupMenu 行为', () {
    testWidgets('打开显示条目，选择后回调并收起', (tester) async {
      var clicked = false;
      await tester.pumpWidget(
        appTestHost(
          Center(
            child: AppPopupMenu(
              title: '测试菜单',
              entries: [
                TeakDropdownEntry(
                  items: [
                    TeakDropdownItem(
                      text: '选项甲',
                      onClick: () => clicked = true,
                    ),
                    TeakDropdownItem(text: '选项乙'),
                  ],
                ),
              ],
              child: const Text('打开'),
            ),
          ),
        ),
      );

      await tester.tap(find.text('打开'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));
      expect(find.text('测试菜单'), findsOneWidget);
      expect(find.text('选项甲'), findsOneWidget);

      await tester.tap(find.text('选项甲'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();
      expect(clicked, isTrue);
      expect(find.text('选项甲'), findsNothing);
    });
  });
}
