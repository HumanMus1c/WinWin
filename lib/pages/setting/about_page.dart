import 'package:teak_ui/teak_ui.dart'
    show TeakTheme, TeakTokens, TeakHorizontalDivider, TeakIconButton;
import 'package:flutter/widgets.dart';
import 'package:package_info_plus/package_info_plus.dart';

import 'package:winwin/pages/onboarding/user_agreement_page.dart';
import 'package:winwin/pages/setting/widgets/centered_scroll_body.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/ui/components/app_selectable_text.dart';

/// 关于页面。
///
/// 移植自 PiliPlus 的 `AboutPage`，精简为桌面端版本。
class AboutPage extends StatelessWidget {
  const AboutPage({super.key, this.showAppBar = true});

  final bool showAppBar;

  /// 构建版本信息：只读取一次并缓存，避免每次重建都走平台通道。
  static final Future<PackageInfo> _packageInfo = PackageInfo.fromPlatform();

  /// 按《版本号管理规范》§4 的 UI 形态 `name (code)` 展示真实构建版本。
  static String _formatVersion(PackageInfo? info) {
    if (info == null) return '版本 —';
    final code = info.buildNumber;
    return code.isEmpty ? '版本 ${info.version}' : '版本 ${info.version} ($code)';
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    return AppScaffold(
      // 内嵌进设置页右列时不预留顶部安全行（返回按钮由壳层单实例按栈深决定）。
      reserveTopStrip: showAppBar,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 680),
          child: SettingCenteredScrollBody(
            padding: const EdgeInsets.all(Style.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                _buildHeader(tokens),
                const SizedBox(height: Style.lg),
                _buildInfoSection(context, tokens),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildHeader(TeakTokens tokens) {
    return Center(
      child: Column(
        children: [
          // 程序品牌 logo：直接展示官方**双色**标志。
          // 2026-10-23 用户定：去掉原 88×88 圆角底色容器（彩色标志压在主题色块上、
          // 尤其深色模式不协调）；同时把显示尺寸由 48 提到 64 —— 无底色块承托后
          // 48 显得偏小。若需回到 48 或进一步放大，改此两处数值即可。
          Image.asset(
            'assets/flutter_logo.png',
            width: 64,
            height: 64,
            filterQuality: FilterQuality.high,
            semanticLabel: 'Flutter 官方 Logo',
          ),
          const SizedBox(height: Style.md),
          AppSelectableText(
            'WinWin',
            style: tokens.ink.copyWith(
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: Style.xs),
          AppSelectableText(
            'PiliPlus + BiliPai',
            style: tokens.ink.copyWith(
              color: tokens.colors.onSurfaceVariant,
            ),
          ),
          const SizedBox(height: Style.sm),
          FutureBuilder<PackageInfo>(
            future: _packageInfo,
            builder: (context, snapshot) => AppSelectableText(
              _formatVersion(snapshot.data),
              style: tokens.ink.copyWith(
                color: tokens.colors.onSurfaceVariant,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildInfoSection(BuildContext context, TeakTokens tokens) {
    return AppGroup(
      children: [
        AppListItem(
          icon: AppIcon(AppIcons.aboutCode()),
          title: '项目说明',
          subtitle: 'WinWin 是以 PiliPlus 为主体框架，BiliPai 前端组件的桌面客户端，使用 Flutter + fvp/mdk 内核构建。',
        ),
        AppListItem(
          icon: AppIcon(AppIcons.openSource()),
          title: '开源协议',
          subtitle: 'GPL-3.0｜点击查看用户条款',
          onTap: () => _showAgreementClauses(context),
        ),
      ],
    );
  }

  /// 只读查看用户协议条款（复测反馈：条款在常规流程中无入口）。
  void _showAgreementClauses(BuildContext context) {
    showAppDialog<void>(
      context: context,
      builder: (dialogCtx) {
        final tokens = TeakTheme.of(dialogCtx);
        return AppDialogShell(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 560, maxHeight: 560),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 10, 8),
                  child: Row(
                    children: [
                      Expanded(
                        child: Text(
                          '开源协议与用户条款',
                          style: tokens.ink.copyWith(
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                      ),
                      TeakIconButton(

                        onPressed: () => Navigator.pop(dialogCtx),

                        child: AppTooltip(message: '关闭', child: AppIcon(AppIcons.clear(), size: 20)),
                      ),
                    ],
                  ),
                ),
                const TeakHorizontalDivider(),
                const Flexible(
                  child: SingleChildScrollView(
                    padding: EdgeInsets.fromLTRB(12, 8, 12, 16),
                    child: UserAgreementClauses(),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }
}

