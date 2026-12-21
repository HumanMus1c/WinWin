import 'package:flutter/widgets.dart';

import 'package:winwin/pages/setting/setting_type.dart';
import 'package:winwin/pages/setting/widgets/centered_scroll_body.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/core/shell/app_scaffold.dart';

/// 通用设置列表：按 [settingType] 渲染对应的设置项列表。
///
/// 移植自 PiliPlus 的 `CommonSetting`，去除 GetX 依赖。
/// [showAppBar] 为 false 时用于桌面端双栏右侧（无独立 AppBar）。
class CommonSetting extends StatefulWidget {
  const CommonSetting({
    super.key,
    required this.settingType,
    this.showAppBar = true,
  });

  final bool showAppBar;
  final SettingType settingType;

  @override
  State<CommonSetting> createState() => _CommonSettingState();
}

class _CommonSettingState extends State<CommonSetting> {
  @override
  Widget build(BuildContext context) {
    final settings = widget.settingType.settings;
    final showAppBar = widget.showAppBar;
    final padding = MediaQuery.viewPaddingOf(context);
    return AppScaffold(
      // 内嵌进设置页右列时不预留顶部安全行（返回按钮由壳层单实例按栈深决定）。
      reserveTopStrip: showAppBar,
      // 内容列宽收口到 680dp 并居中，对齐 bdFun 的设置详情页阅读宽度：
      // 窗口再宽也不把行末控件推到屏幕最右端。
      // 内容不足一屏时整卡垂直居中（与左侧分类栏同轴），超出时正常滚动。
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SettingCenteredScrollBody(
            scrollKey: ValueKey(widget.settingType.name),
            padding: EdgeInsets.only(
              left: showAppBar ? padding.left + Style.md : Style.md,
              right: showAppBar ? padding.right + Style.md : Style.md,
              top: Style.md,
              bottom: padding.bottom + Style.md,
            ),
            child: AppGroup(
              children: settings.map((s) => s.widget).toList(),
            ),
          ),
        ),
      ),
    );
  }
}

