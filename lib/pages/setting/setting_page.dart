import 'package:flutter/widgets.dart';

import 'package:winwin/pages/setting/about_page.dart';
import 'package:winwin/pages/setting/common_setting.dart';
import 'package:winwin/pages/setting/plugin_manager_page.dart';
import 'package:winwin/pages/setting/setting_type.dart';
import 'package:winwin/pages/setting/widgets/centered_scroll_body.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/core/shell/app_scaffold.dart';

/// 设置主页面 — 桌面端双栏布局。
///
/// 左侧分类导航（固定 [\_navWidth]）、右侧内容区（阅读宽度 680dp）；
/// 两块板块以 8dp 间距紧邻，并作为整体在页面内水平、垂直居中。
///
/// 移植自 PiliPlus 的 `SettingPage`，针对桌面端宽屏优化为固定双栏。
///
/// Phase 7.8：左侧导航改用 [AppGroup] / [AppListItem] 美化。
class SettingPage extends StatefulWidget {
  const SettingPage({super.key});

  @override
  State<SettingPage> createState() => _SettingPageState();
}

class _SettingPageState extends State<SettingPage> {
  /// 一级分类栏宽度（固定值，不随窗口比例膨胀）。
  static const double _navWidth = 288;

  /// 二级内容阅读宽度（对齐 bdFun `centeredListWidth` 口径）。
  static const double _contentWidth = 680;

  /// 一级 / 二级板块之间的贴邻间距。
  static const double _columnGap = Style.sm;

  /// 页面左右留白（整块命中窗口后仍保留最小呼吸边距）。
  static const double _pagePadding = Style.md;

  SettingType _type = SettingType.styleSetting;

  static final List<_SettingEntry> _items = [
    _SettingEntry(
      type: SettingType.styleSetting,
      subtitle: '主题模式、字重、界面缩放等',
      icon: AppIcon(AppIcons.appearance()),
    ),
    _SettingEntry(
      type: SettingType.playSetting,
      subtitle: '弹幕开关、自动播放、全屏等',
      icon: AppIcon(AppIcons.touchAction()),
    ),
    _SettingEntry(
      type: SettingType.videoSetting,
      subtitle: '画质、音质、硬解、缓冲等',
      icon: AppIcon(AppIcons.videoSetting()),
    ),
    _SettingEntry(
      type: SettingType.extraSetting,
      subtitle: '网络、代理、日志等',
      icon: AppIcon(AppIcons.extraSetting()),
    ),
    _SettingEntry(
      type: SettingType.plugins,
      subtitle: '内置插件、规则插件与导入',
      icon: AppIcon(AppIcons.plugin()),
    ),
    _SettingEntry(
      type: SettingType.about,
      icon: AppIcon(AppIcons.info()),
    ),
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final padding = MediaQuery.viewPaddingOf(context);
    return AppScaffold(
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(
            maxWidth: _navWidth + _columnGap + _contentWidth + _pagePadding * 2,
          ),
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: _pagePadding),
            child: Row(
              children: [
                // 左侧分类导航：内容不足一屏时整卡垂直居中。
                SizedBox(
                  width: _navWidth,
                  child: SettingCenteredScrollBody(
                    padding: EdgeInsets.only(
                      top: Style.md,
                      bottom: padding.bottom + Style.md,
                    ),
                    child: AppGroup(
                      children: _items
                          .map((item) => _buildCategoryItem(tokens, item))
                          .toList(),
                    ),
                  ),
                ),
                const SizedBox(width: _columnGap),
                // 右侧内容区：与导航板块紧邻，内容列自身再按 680dp 居中。
                Expanded(
                  child: switch (_type) {
                    .styleSetting ||
                    .playSetting ||
                    .videoSetting ||
                    .extraSetting =>
                      CommonSetting(settingType: _type, showAppBar: false),
                    .plugins => const PluginManagerPage(showAppBar: false),
                    .about => const AboutPage(showAppBar: false),
                  },
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildCategoryItem(TeakTokens tokens, _SettingEntry item) {
    final isSelected = item.type == _type;
    // HyperOS 4：选中项用中性高亮（secondaryContainer）整行胶囊承载，
    // 图标转主色；不再用行尾一个小圆点示意。
    // 外圈 ClipPath 让 hover / 按压遮罩同样落在胶囊圆角内。
    final shape = RoundedSuperellipseBorder(
      borderRadius: BorderRadius.circular(16),
    );
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      child: ClipPath(
        clipper: ShapeBorderClipper(shape: shape),
        child: DecoratedBox(
          decoration: ShapeDecoration(
            color: isSelected ? tokens.colors.secondaryContainer : null,
            shape: shape,
          ),
          child: AppListItem(
            icon: item.icon,
            title: item.type.title,
            subtitle: item.subtitle,
            iconTint: isSelected
                ? tokens.colors.primary
                : tokens.colors.onSurfaceVariant,
            onTap: () => setState(() => _type = item.type),
          ),
        ),
      ),
    );
  }
}

class _SettingEntry {
  final SettingType type;
  final String? subtitle;
  final Widget icon;

  const _SettingEntry({
    required this.type,
    this.subtitle,
    required this.icon,
  });
}
