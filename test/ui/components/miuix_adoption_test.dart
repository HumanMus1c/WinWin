import 'dart:async';
import 'dart:io';

import 'package:cupertino_ui/cupertino_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:winwin/common/widgets/level_badge.dart';
import 'package:winwin/common/widgets/medal_widget.dart';
import 'package:winwin/common/widgets/miuix_frosted_surface.dart';
import 'package:winwin/common/widgets/app_popup_menu.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/core/shell/miuix_compat.dart';
import 'package:winwin/pages/onboarding/user_agreement_page.dart';
import 'package:winwin/pages/setting/widgets/slider_dialog.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/app_shell_metrics.dart';
import 'package:winwin/theme/miuix_theme_bridge.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';

import '../../support/app_test_host.dart';

/// B1b：测试内 Material 字形载体（widgets 层 `IconData`），不依赖 material_ui。
const _materialSettings = IconData(0xe57f, fontFamily: 'MaterialIcons');
const _materialSearch = IconData(0xe567, fontFamily: 'MaterialIcons');

Widget wrapMiuix(Widget child, {bool dark = false}) => AppTestApp(
      dark: dark,
      home: AppTestScaffold(body: Center(child: child)),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('Miuix 桥接配色（阶段1 → HyperOS 契约）', () {
    // 阶段3A 基线修正（2026-12-14）：桥接唯一权威源为 `TeakPalette`
    // （bdFun `BdFunPalette.kt` 移植），不再比对 `colors.dart` 的过渡常量镜像。
    // `primaryContainer` 等 Material 容器角色**故意不映射**——bdFun 上游
    // 同样不设，保留 flutter_miuix 默认值；实机若暴露蓝容器再单独评估。
    test('浅色桥接锁定 HyperOS 27 角色取值', () {
      final colors = miuixBridgeLightColors();
      expect(colors.primary, const Color(0xFFFB7299));
      expect(colors.onPrimary, const Color(0xFFFFFFFF));
      expect(colors.background, const Color(0xFFF3F3F3));
      expect(colors.onBackground, const Color(0xFF191919));
      expect(colors.onBackgroundVariant, const Color(0xFF6F6F6F));
      expect(colors.surface, const Color(0xFFF3F3F3));
      expect(colors.onSurface, const Color(0xFF191919));
      expect(colors.surfaceContainer, const Color(0xFFFFFFFF));
      expect(colors.surfaceContainerHigh, const Color(0xFFE8E8E8));
      expect(colors.surfaceContainerHighest, const Color(0xFFE8E8E8));
      expect(colors.outline, const Color(0xFFD9D9D9));
      expect(colors.dividerLine, const Color(0xFFE0E0E0));
    });

    test('浅色容器角色保留库默认（与 bdFun 一致，不做私有发明）', () {
      final colors = miuixBridgeLightColors();
      final libraryDefault = lightColorScheme();
      expect(colors.primaryContainer, libraryDefault.primaryContainer);
    });

    test('深色桥接锁定 HyperOS 27 角色取值', () {
      final colors = miuixBridgeDarkColors();
      expect(colors.primary, const Color(0xFFFB7299));
      expect(colors.background, const Color(0xFF000000));
      expect(colors.surface, const Color(0xFF000000));
      expect(colors.surfaceContainer, const Color(0xFF242424));
      expect(colors.surfaceContainerHighest, const Color(0xFF2D2D2D));
      expect(colors.onSurface, const Color(0xFFF2F2F2));
      expect(colors.onSurfaceVariantSummary, const Color(0xFFA6A6A6));
      expect(colors.outline, const Color(0xFF404040));
      expect(colors.dividerLine, const Color(0xFF393939));
    });

    test('字体非空时注入全部 14 个文本样式字段', () {
      final styles = miuixBridgeTextStyles('Microsoft YaHei');
      final all = [
        styles.main,
        styles.paragraph,
        styles.body1,
        styles.body2,
        styles.button,
        styles.footnote1,
        styles.footnote2,
        styles.headline1,
        styles.headline2,
        styles.subtitle,
        styles.title1,
        styles.title2,
        styles.title3,
        styles.title4,
      ];
      expect(all, hasLength(14));
      for (final style in all) {
        expect(style.fontFamily, 'Microsoft YaHei');
      }
      expect(miuixBridgeTextStyles(null).main.fontFamily, isNull);
    });
  });

  group('Miuix 组件替换（阶段1）', () {
    testWidgets('miuix 风格：四类控件替换为 Miuix 原生组件', (tester) async {
      var toggled = false;
      await tester.pumpWidget(
        wrapMiuix(
          Column(
            children: [
              AppSwitch(value: false, onChanged: (v) => toggled = v),
              AppPrimaryButton(onPressed: () {}, child: const Text('确定')),
              const AppCard(child: Text('卡片')),
              const AppProgressBar(value: 0.5),
            ],
          ),
        ),
      );

      expect(find.byType(TeakSwitch), findsOneWidget);
      expect(find.byType(TeakButton), findsOneWidget);
      expect(find.byType(MiuixCard), findsOneWidget);
      expect(find.byType(MiuixLinearProgressIndicator), findsOneWidget);

      await tester.tap(find.byType(TeakSwitch));
      await tester.pumpAndSettle();
      expect(toggled, isTrue);
    });

    testWidgets('L1/L4-2 后组件恒由 flutter_miuix 驱动（单轨）', (tester) async {
      await tester.pumpWidget(
        AppTestApp(
            home: AppTestScaffold(
              body: Column(
                children: [
                  AppSwitch(value: false, onChanged: (_) {}),
                  AppPrimaryButton(onPressed: () {}, child: const Text('确定')),
                  const AppCard(child: Text('卡片')),
                  const AppProgressBar(value: 0.5),
                ],
              ),
            ),
        ),
      );

      // 阶段5d-L1：M3 冻结分支已移除——material3 风格下同样由 flutter_miuix
      // 驱动（渐进退役的预期行为）。
      expect(find.byType(TeakSwitch), findsOneWidget);
      // 按 runtimeType 判定，避免直接依赖 material_ui。
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'Switch'),
        findsNothing,
      );
      expect(find.byType(TeakButton), findsOneWidget);
      expect(find.byType(MiuixCard), findsOneWidget);
      expect(find.byType(MiuixLinearProgressIndicator), findsOneWidget);
    });
  });

  group('Miuix 组件替换（阶段2）', () {
    testWidgets('AppTextField：渲染 TeakTextField 且格式化器在控制器层生效', (tester) async {
      final digitsCtrl = TextEditingController();
      final denyCtrl = TextEditingController();
      addTearDown(digitsCtrl.dispose);
      addTearDown(denyCtrl.dispose);

      await tester.pumpWidget(
        wrapMiuix(
          Column(
            children: [
              AppTextField(
                controller: digitsCtrl,
                label: '手机号',
                keyboardType: TextInputType.number,
                inputFormatters: [FilteringTextInputFormatter.digitsOnly],
              ),
              AppTextField(
                controller: denyCtrl,
                label: '账号',
                inputFormatters: [
                  FilteringTextInputFormatter.deny(RegExp(r'\s')),
                ],
              ),
            ],
          ),
        ),
      );

      expect(find.byType(TeakTextField), findsNWidgets(2));
      await tester.enterText(find.byType(TeakTextField).first, '1a2 3');
      await tester.pump();
      expect(digitsCtrl.text, '123');

      await tester.enterText(find.byType(TeakTextField).last, 'a b c');
      await tester.pump();
      expect(denyCtrl.text, 'abc');
    });

    testWidgets('AppSegmentedControl：渲染 TeakSegmentedBar 且切换回调正确', (tester) async {
      var selected = 0;
      await tester.pumpWidget(
        wrapMiuix(
          AppSegmentedControl<int>(
            value: 0,
            segments: const [(0, '密码'), (1, '短信'), (2, '扫码')],
            onChanged: (v) => selected = v,
          ),
        ),
      );

      // 2026-12-19：分段栏已内化为 teak_ui 原生实现（透明容器 + 弹簧指示器），
      // 不再渲染 flutter_miuix 的 MiuixTabRow。
      expect(find.byType(TeakSegmentedBar), findsOneWidget);
      expect(find.byType(MiuixTabRow), findsNothing);
      await tester.tap(find.text('扫码'));
      await tester.pump();
      expect(selected, 2);
    });

    testWidgets('AppGroup/AppListItem/NormalItem：渲染 MiuixCard 与行组件', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          AppGroup(
            children: [
              const AppListItem(
                icon: Icon(CupertinoIcons.chevron_left_slash_chevron_right),
                title: '项目说明',
                subtitle: 'GPL-3.0',
              ),
              NormalItem(leading: const Icon(_materialSettings), title: '设置'),
            ],
          ),
        ),
      );

      expect(find.byType(MiuixCard), findsOneWidget);
      // 阶段5C 收尾：行本体已内化为 teak_ui 原生实现。
      expect(find.byType(TeakBasicComponent), findsNWidgets(2));
      expect(find.byType(MiuixBasicComponent), findsNothing);
      expect(find.text('项目说明'), findsOneWidget);
      expect(find.text('设置'), findsOneWidget);
    });

    testWidgets('NormalItem：miuix 行点击回调可用', (tester) async {
      var tapped = false;
      await tester.pumpWidget(
        wrapMiuix(
          NormalItem(
            title: '账号切换',
            onTap: (ctx, refresh) => tapped = true,
          ),
        ),
      );
      await tester.tap(find.text('账号切换'));
      await tester.pumpAndSettle();
      expect(tapped, isTrue);
    });
  });

  group('Miuix 图标升级（阶段3c）', () {
    test('映射表初始化安全（byName 全部非空）且未映射回退 null', () {
      // 触发整表初始化：任一 byName 拼写错误都会在此抛错。
      expect(miuixVectorForGlyph(CupertinoIcons.settings), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.house_fill), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.star_fill), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.ellipsis), isNotNull);
      // 阶段5e-L5-5：⚠️ 待补语义已内置矢量（等价轮廓），person 不再回退。
      expect(miuixVectorForGlyph(CupertinoIcons.person), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.hand_thumbsup), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.play_circle), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.calendar), isNotNull);
      // 阶段5e-L5-4：OS4 图集补齐（通知/气泡/发送/重播）。
      // B7-c3 补丁：bell_fill 无实心素材 → 回退实心字形；未选中 bell 走线条。
      expect(miuixVectorForGlyph(CupertinoIcons.bell), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.bell_fill), isNull);
      expect(miuixVectorForGlyph(CupertinoIcons.chat_bubble_fill), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.bubble_left), isNotNull);
      expect(miuixVectorForGlyph(CupertinoIcons.restart), isNotNull);
    });

    testWidgets('AppIcon：映射字形恒渲染 MiuixIcon；未映射回退 Icon（阶段5d-L3）',
        (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          Column(
            children: const [
              AppIcon(CupertinoIcons.settings, size: 20),
              // 仍未映射的字形（三集与内置均无）→ 回退 Icon 渲染。
              AppIcon(CupertinoIcons.alarm, size: 20),
            ],
          ),
        ),
      );
      expect(find.byType(MiuixIcon), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.alarm), findsOneWidget);

      // 阶段5d-L3/L4-2：映射恒启用（单轨）。
      await tester.pumpWidget(
        AppTestApp(
            home: AppTestScaffold(
              body: const AppIcon(CupertinoIcons.settings, size: 20),
            ),
        ),
      );
      expect(find.byType(MiuixIcon), findsOneWidget);
    });

    testWidgets('修复R2：AppIcon 无显式 size 时继承 IconTheme 尺寸（不落矢量 intrinsic）',
        (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          const IconTheme(
            data: IconThemeData(size: 24),
            child: AppIcon(CupertinoIcons.settings),
          ),
        ),
      );
      expect(tester.getSize(find.byType(MiuixIcon)), const Size(24, 24));
    });

    testWidgets('修复R2/R2b：消息中心入口结构复刻——reply/favorite 矢量须为 24×24',
        (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceAround,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: IconTheme(
                  data: const IconThemeData(color: Color(0xFF2196F3), size: 24),
                  child: AppIcon(AppIcons.reply()),
                ),
              ),
              SizedBox(
                width: 52,
                height: 52,
                child: IconTheme(
                  data: const IconThemeData(color: Color(0xFFE91E63), size: 24),
                  child: AppIcon(AppIcons.favorite(active: false)),
                ),
              ),
            ],
          ),
        ),
      );
      final sizes = tester
          .widgetList<MiuixIcon>(find.byType(MiuixIcon))
          .map((w) => w.size)
          .toList();
      expect(sizes, everyElement(24.0));
      expect(tester.getSize(find.byType(MiuixIcon).first), const Size(24, 24));
    });

    testWidgets('修复R2c：宽松槽位（prefixIcon 场景）中 AppIcon 不得膨胀',
        (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            width: 400,
            child: Row(
              children: [
                ConstrainedBox(
                  constraints:
                      const BoxConstraints(minWidth: 48, maxWidth: 400),
                  child: AppIcon(AppIcons.search(), size: 20),
                ),
                const Expanded(child: Text('内容')),
              ],
            ),
          ),
        ),
      );
      expect(tester.getSize(find.byType(AppIcon)).width, 48);
      expect(tester.getSize(find.byType(MiuixIcon)), const Size(20, 20));
    });
  });

  group('B7-c5 反馈轮（两站下拉刷新：换回自绘环）', () {
    testWidgets('两站同款 physics（Clamping+AlwaysScrollable）下自绘环可触发 onRefresh', (
      tester,
    ) async {
      var called = 0;
      final completer = Completer<void>();
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            height: 400,
            child: AppRefreshIndicator(
              onRefresh: () {
                called++;
                return completer.future;
              },
              child: ListView(
                physics: const ClampingScrollPhysics(
                  parent: AlwaysScrollableScrollPhysics(),
                ),
                children: const [SizedBox(height: 1200, child: Text('长内容'))],
              ),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(called, greaterThanOrEqualTo(1));

      completer.complete();
      await tester.pumpAndSettle();
    });

    test('源码级：消息中心与视频评论区已换回 AppRefreshIndicator（不再用 Miuix 下拉）', () {
      for (final path in const [
        'lib/pages/whisper/view.dart',
        'lib/pages/video/detail_page.dart',
      ]) {
        final src = File(path).readAsStringSync();
        expect(src.contains('AppMiuixRefresh('), isFalse, reason: path);
        expect(src.contains('AppRefreshIndicator('), isTrue, reason: path);
      }
    });
  });

  group('Miuix 刷新（阶段3d / b7-c5 自绘紧凑环）', () {
    testWidgets('AppRefreshIndicator：自绘紧凑环渲染（零 material_ui 刷新指示器）', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            height: 400,
            child: AppRefreshIndicator(
              onRefresh: () async {},
              child: ListView(children: const [Text('内容')]),
            ),
          ),
        ),
      );
      expect(find.byType(AppRefreshIndicator), findsOneWidget);
      // b7-c5：自绘环 —— 树上不应再出现 material_ui 的 RefreshIndicator
      expect(
        find.byWidgetPredicate(
            (w) => w.runtimeType.toString() == 'RefreshIndicator'),
        findsNothing,
      );
      expect(find.byType(MiuixPullToRefresh), findsNothing);
    });

    testWidgets('AppRefreshIndicator：下拉可触发 onRefresh（自绘环下功能保持）', (tester) async {
      var called = 0;
      final completer = Completer<void>();
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            height: 400,
            child: AppRefreshIndicator(
              onRefresh: () {
                called++;
                return completer.future;
              },
              child: ListView(
                children: const [SizedBox(height: 800, child: Text('长内容'))],
              ),
            ),
          ),
        ),
      );

      await tester.drag(find.byType(ListView), const Offset(0, 300));
      await tester.pump();
      await tester.pump(const Duration(seconds: 1));
      expect(called, greaterThanOrEqualTo(1));

      completer.complete();
      await tester.pumpAndSettle();
    });

    testWidgets('MiuixSlider：宽松宽度语境（Column）下需显式撑满才可见', (tester) async {
      double? changed;
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            width: 400,
            height: 120,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // 与面板 _SliderRow 相同的用法：宽松宽度下必须显式撑满，
                // 否则内部 CustomPaint 坍缩为 0 宽（滑块"缺失"根因）。
                SizedBox(
                  width: double.infinity,
                  child: MiuixSlider(
                    value: 0.2,
                    onValueChanged: (v) => changed = v,
                  ),
                ),
              ],
            ),
          ),
        ),
      );

      final size = tester.getSize(find.byType(MiuixSlider));
      expect(size.width, greaterThan(0));
      expect(size.height, greaterThan(0));

      await tester.drag(find.byType(MiuixSlider), const Offset(160, 0));
      await tester.pumpAndSettle();
      expect(changed, isNotNull);
      expect(changed!, greaterThan(0.2));
    });

    testWidgets('AppSliderDialog：渲染 TeakSlider 且确定返回当前值', (tester) async {
      double? result;
      // B1b：统一宿主 AppTestApp（自建 MiuixThemeScope/ToastHost 链路，零 material）。
      await tester.pumpWidget(
        AppTestApp(
          home: Builder(
            builder: (context) => Center(
              child: GestureDetector(
                onTap: () async {
                  result = await showAppDialog<double>(
                    context: context,
                    builder: (_) => const AppSliderDialog(
                      title: '字体大小',
                      value: 1.0,
                      min: 0.8,
                      max: 1.4,
                      divisions: 12,
                      suffix: 'x',
                      decimals: 2,
                    ),
                  );
                },
                child: const Padding(
                  padding: EdgeInsets.all(12),
                  child: Text('open'),
                ),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('open'));
      await tester.pumpAndSettle();
      // 阶段5C 收尾：滑块已内化为 teak_ui 原生 TeakSlider。
      expect(find.byType(TeakSlider), findsOneWidget);
      expect(find.text('1.00x'), findsOneWidget);

      await tester.tap(find.text('确定'));
      await tester.pumpAndSettle();
      expect(result, 1.0);
    });

    testWidgets('字体弹窗搜索框：固定高度 Column 下高度正常（MiuixCompat 包裹）', (tester) async {
      final ctrl = TextEditingController();
      addTearDown(ctrl.dispose);
      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            width: 460,
            height: 520,
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: MiuixCompat(
                    child: MiuixTextField(
                      controller: ctrl,
                      label: '搜索字体…',
                      useLabelAsPlaceholder: true,
                      singleLine: true,
                      leadingIcon: const Icon(_materialSearch, size: 20),
                      onChanged: (_) {},
                    ),
                  ),
                ),
                Expanded(child: ListView(children: const [Text('x')])),
              ],
            ),
          ),
        ),
      );
      await tester.pump();

      // 回归：桥接缺失时 SDK TextField 内部渲染失败（release 大灰块 /
      // debug 断言），表现为搜索框高度异常溢出——这里锁定正常高度。
      final size = tester.getSize(find.byType(MiuixTextField));
      expect(size.width, greaterThan(300));
      expect(size.height, lessThan(100));
    });
  });

  group('阶段4：sweep 完全化', () {
    testWidgets('底栏：高级材质开 → 54dp 玻璃胶囊 + 品牌粉选中 + 48dp 搜索键',
        (tester) async {
      AppMaterialNotifier.advanced.value = true;
      addTearDown(() => AppMaterialNotifier.advanced.value = true);

      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            height: 160,
            child: FrostedBottomBar(currentIndex: 0, onSelect: (_) {}),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(MiuixGlassNavigationBar), findsOneWidget);
      expect(find.byType(MiuixFloatingNavigationBar), findsNothing);
      // 玻璃分支由库内着色器渲染（非 BackdropFilter），此处只锁形态归属；
      // 着色器可用性由实机探针 `miuixAdopt: glass preload loaded` 取证。

      final bar = tester.widget<MiuixGlassNavigationBar>(
        find.byType(MiuixGlassNavigationBar),
      );
      final tokens = TeakTheme.tokensFor(Brightness.light);
      expect(bar.items, hasLength(5));
      expect(bar.selectedIndex, 0);
      expect(bar.height, AppShellMetrics.capsuleHeight);
      expect(bar.indicatorColor, tokens.colors.primary);
      expect(bar.selectedColor, tokens.colors.onPrimary);
      expect(bar.trailingAction, isNotNull);
      expect(find.byType(MiuixGlassIconButton), findsOneWidget);
    });

    testWidgets('底栏：高级材质关 → 回退 MiuixFloatingNavigationBar 且无模糊',
        (tester) async {
      AppMaterialNotifier.advanced.value = false;
      addTearDown(() => AppMaterialNotifier.advanced.value = true);

      await tester.pumpWidget(
        wrapMiuix(
          SizedBox(
            height: 160,
            child: FrostedBottomBar(currentIndex: 0, onSelect: (_) {}),
          ),
        ),
      );
      await tester.pump();

      expect(find.byType(MiuixFloatingNavigationBar), findsOneWidget);
      expect(find.byType(MiuixGlassNavigationBar), findsNothing);
      expect(find.byType(BackdropFilter), findsNothing);
      expect(find.byType(MiuixIconButton), findsOneWidget);
    });

    testWidgets('Toast：miuix 经 ToastHost 上浮显示 MiuixSurface 反色卡', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          Builder(
            builder: (context) => GestureDetector(
              onTap: () => showToast(context, '操作成功'),
              child: const Padding(
                padding: EdgeInsets.all(12),
                child: Text('toast'),
              ),
            ),
          ),
        ),
      );

      await tester.tap(find.text('toast'));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      // 不再使用 SnackBar（横向分展过渡）；改为宿主内条目卡。
      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'SnackBar'),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(MiuixToastHost),
          matching: find.byType(MiuixSurface),
        ),
        findsOneWidget,
      );
      expect(find.text('操作成功'), findsOneWidget);

      // 点击卡片关闭。
      await tester.tap(find.text('操作成功'));
      await tester.pump();
      await tester.pumpAndSettle();
      expect(find.text('操作成功'), findsNothing);
      miuixToastRequest.value = null;
    });

    testWidgets('Toast：无 context 路径（showAppSnackBar）经宿主走 miuix 分支', (tester) async {
      // showAppSnackBar 无 context：miuix 路径经全局通道直达宿主，
      // 不再依赖 ScaffoldMessenger（其 context 位于 builder 链之上）。
      addTearDown(() {
        miuixToastRequest.value = null;
      });

      await tester.pumpWidget(
        wrapMiuix(const SizedBox.shrink()),
      );

      showAppSnackBar('网络异常，请稍后重试');
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 300));

      expect(
        find.byWidgetPredicate((w) => w.runtimeType.toString() == 'SnackBar'),
        findsNothing,
      );
      expect(
        find.descendant(
          of: find.byType(MiuixToastHost),
          matching: find.byType(MiuixSurface),
        ),
        findsOneWidget,
      );
      expect(find.text('网络异常，请稍后重试'), findsOneWidget);

      // 等待自动收起（计时器归零 → 退出动画完成 → 卡片移除）。
      await tester.pump(const Duration(seconds: 5));
      await tester.pumpAndSettle();
      expect(find.byType(MiuixSurface), findsNothing);
    });

    testWidgets('ActionTile：miuix 按压原语为 MiuixPressable', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          Row(children: [AppActionTile(count: '12', label: '动态', onTap: () {})]),
        ),
      );
      await tester.pump();
      expect(find.byType(MiuixPressable), findsOneWidget);
      expect(find.text('12'), findsOneWidget);
      expect(find.text('动态'), findsOneWidget);
    });

    testWidgets('LevelExpBar：miuix 进度条为 MiuixLinearProgressIndicator', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          const LevelExpBar(level: 5, currentExp: 100, nextExp: 200),
        ),
      );
      await tester.pump();
      expect(find.byType(MiuixLinearProgressIndicator), findsOneWidget);
    });

    testWidgets('MedalWidget：miuix onTap 用 MiuixPressable 包裹', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(
          MedalWidget(
            medalName: '粉丝牌',
            level: 21,
            backgroundColor: const Color(0xFFE91E63),
            onTap: () {},
          ),
        ),
      );
      await tester.pump();
      expect(find.byType(MiuixPressable), findsOneWidget);
      expect(find.text('粉丝牌'), findsOneWidget);
    });

    testWidgets('AppTextField：渲染 TeakTextField（原生实现，无需 MiuixCompat）',
        (tester) async {
      // 阶段5B-实现替换：输入框改由 teak_ui 自绘，Material 祖先 / Theme /
      // 本地化由 TeakTextField 内部的 _TeakFieldHost 就地提供。
      await tester.pumpWidget(wrapMiuix(const AppTextField(label: '用户名')));
      await tester.pump();
      expect(find.byType(TeakTextField), findsOneWidget);
      expect(
        find.ancestor(
          of: find.byType(TeakTextField),
          matching: find.byType(MiuixCompat),
        ),
        findsNothing,
      );
    });

    testWidgets('用户协议页：miuix 渲染三条条款（标题+图标）', (tester) async {
      await tester.pumpWidget(
        wrapMiuix(UserAgreementPage(onAgreed: () {})),
      );
      await tester.pump();
      expect(find.text('开源且免费'), findsOneWidget);
      expect(find.text('免责与版权'), findsOneWidget);
      expect(find.text('反馈与日志'), findsOneWidget);
      expect(find.byIcon(CupertinoIcons.heart), findsOneWidget);
    });

    testWidgets('AppPopupMenu：点开显示条目、单组选择后收起并回调', (tester) async {
      var clicked = false;
      await tester.pumpWidget(
        wrapMiuix(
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
      // c860698：弹层材质收敛——AppPopupMenu 面板已由自绘 MiuixSurface
      // 换成 MiuixFrostedSurface（与 MiuixOverlayPanel 同源）。断言随代码更新。
      expect(find.byType(MiuixFrostedSurface), findsOneWidget);

      await tester.tap(find.text('选项甲'));
      await tester.pump();
      // 点击先即时反馈、130ms 后收起（复测反馈：先变化再关闭）。
      await tester.pump(const Duration(milliseconds: 200));
      await tester.pumpAndSettle();

      expect(clicked, isTrue);
      expect(find.text('选项甲'), findsNothing);
    });
  });
}
