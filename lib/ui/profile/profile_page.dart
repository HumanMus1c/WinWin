import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/user_info_card.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/account/login_utils.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/models/user/user_info.dart';
import 'package:winwin/pages/login/login_page.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/setting/setting_page.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';
import 'package:winwin/ui/profile/widgets/profile_sections.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/app_shapes.dart';

/// 个人页 — 顶部复用用户空间的用户信息卡片（头像/昵称/会员/等级/经验条/
/// 关注·粉丝·硬币·获赞统计），下方为离线缓存/收藏/历史/稍后再看与设置组。
///
/// 结构：
/// ```
/// ┌────────────────────────────────────────────┐
/// │ ┌──┐  昵称 [大会员][LV] [粉丝牌]            │
/// │ │av│  [LV  EXP ====bar====]               │ 用户信息卡片
/// │ └──┘  UID: xxx                            │
/// │       关注   粉丝   硬币   获赞            │ 统计行（硬币在粉丝右侧）
/// ├────────────────────────────────────────────┤
/// │ 离线缓存 [>]                           [🔄]│
/// │ [===== 横向直接展示内容卡片列表 =====]     │
/// ├────────────────────────────────────────────┤
/// │ 我的收藏 [>]                           [🔄]│
/// │ [===== 横向直接展示内容卡片列表 =====]     │
/// ├────────────────────────────────────────────┤
/// │ 历史记录 [>]                           [🔄]│
/// │ [===== 横向直接展示内容卡片列表 =====]     │
/// ├────────────────────────────────────────────┤
/// │ 稍后再看 [>]                           [🔄]│
/// │ [===== 横向直接展示内容卡片列表 =====]     │
/// ├────────────────────────────────────────────┤
/// │ 账号切换                                >  │
/// │ 退出登录                                >  │ AppGroup
/// │ 设置                                    >  │
/// └────────────────────────────────────────────┘
/// ```
class ProfilePage extends StatefulWidget {
  const ProfilePage({super.key, this.onNavigate});

  /// 切换到根导航 tab（动态/历史等）。
  ///
  /// 传入时「动态」「历史记录」入口切换到对应根级共享实例，
  /// 与导航栏入口内容保持一致；未传入时回退为 push 独立页面。
  final ValueChanged<AppPage>? onNavigate;

  @override
  State<ProfilePage> createState() => _ProfilePageState();
}

class _ProfilePageState extends State<ProfilePage> {
  final _downloadKey = GlobalKey<ProfileDownloadSectionState>();
  final _favKey = GlobalKey<ProfileFavSectionState>();
  final _historyKey = GlobalKey<ProfileHistorySectionState>();
  final _toviewKey = GlobalKey<ProfileToviewSectionState>();

  /// 我的页主滚动控制器：接入滚轮补间（默认控制器仍是逐刻度硬跳）。
  final ScrollController _scrollController = AppScrollController();

  /// 自己的详细卡片数据（获赞 / 经验进度，供用户信息卡片使用）。
  MemberCardInfoData? _cardInfo;
  int? _cardInfoMid;

  @override
  void initState() {
    super.initState();
    AccountService().addListener(_onAccountChanged);
    _loadCardInfo();
  }

  @override
  void dispose() {
    _scrollController.dispose();
    AccountService().removeListener(_onAccountChanged);
    super.dispose();
  }

  void _onAccountChanged() {
    if (!mounted) return;
    setState(() {});
    final mid = AccountService().userInfo?.mid;
    if (mid != _cardInfoMid) {
      _cardInfo = null;
      _cardInfoMid = null;
      _loadCardInfo();
    }
  }

  /// 拉取自己的详细卡片数据（`/x/web-interface/card`，获赞 / 经验进度）。
  ///
  /// 失败静默降级：卡片其余字段由登录用户信息映射兜底，不阻断页面展示。
  Future<void> _loadCardInfo({bool force = false}) async {
    final mid = AccountService().userInfo?.mid;
    if (mid == null || mid <= 0) return;
    if (!force && mid == _cardInfoMid && _cardInfo != null) return;
    _cardInfoMid = mid;
    final res = await MemberHttp.memberCardInfo(mid: mid);
    if (!mounted || _cardInfoMid != mid) return;
    if (res case Success(:final response)) {
      setState(() => _cardInfo = response);
    }
  }

  Future<void> _onRefresh() async {
    await Future.wait([
      LoginUtils.onLoginMain(),
      _downloadKey.currentState?.reload() ?? Future.value(),
      _favKey.currentState?.reload() ?? Future.value(),
      _historyKey.currentState?.reload() ?? Future.value(),
      _toviewKey.currentState?.reload() ?? Future.value(),
    ]);
    await _loadCardInfo(force: true);
  }

  @override
  Widget build(BuildContext context) {
    final service = AccountService();
    final info = service.displayUserInfo;
    final isLogin = service.isLogin;
    return AppScaffold(
      title: '我的',
      body: SafeArea(
        bottom: false,
        child: AppRefreshIndicator(
          displacement: 40.0,
          strokeWidth: 2.5,
          color: biliPink,
          onRefresh: _onRefresh,
          child: ListView(
            controller: _scrollController,
            padding: const EdgeInsets.only(top: 16, bottom: 100),
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              _buildProfileHeader(context, info, isLogin),
              ProfileDownloadSection(key: _downloadKey),
              const SizedBox(height: 12),
              ProfileFavSection(key: _favKey),
              const SizedBox(height: 12),
              ProfileHistorySection(
                key: _historyKey,
                onNavigate: widget.onNavigate,
              ),
              const SizedBox(height: 12),
              ProfileToviewSection(key: _toviewKey),
              const SizedBox(height: Style.md),
              _SettingsGroup(
                isLogin: isLogin,
                onLogout: _onLogout,
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶部用户信息区：复用用户空间的用户信息卡片，统计行在粉丝右侧追加硬币。
  Widget _buildProfileHeader(
    BuildContext context,
    UserInfoModel? info,
    bool isLogin,
  ) {
    if (!isLogin) {
      return _LoginPromptCard(onTap: () => showLoginPage(context));
    }
    final mid = info?.mid ?? 0;
    return MouseRegion(
      cursor: mid > 0 ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: mid > 0
            ? () => Navigator.push(
                  context,
                  AppRoute(builder: (_) => MemberSpacePage(mid: mid)),
                )
            : null,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 20),
          child: UserInfoCard(
            mid: mid,
            card: _memberCardFrom(info),
            cardInfo: _cardInfoFor(info),
            silence: info?.silence,
            isOwner: true,
            extraStatsAfterFans: [
              UserInfoStat(
                overrideKey: 'profile.coins',
                title: '硬币数',
                label: '硬币',
                count: info?.money?.toInt() ?? info?.coins,
                icon: AppIcons.coin(),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 登录用户信息 → 用户空间卡片模型（头像/昵称/等级/会员/关注/粉丝/获赞）。
  MemberCard? _memberCardFrom(UserInfoModel? info) {
    if (info == null) return null;
    final li = info.levelInfo;
    final level = info.level ?? li?.currentLevel;
    final likeNum = _cardInfo?.likeNum;
    return MemberCard(
      mid: info.mid,
      name: info.name,
      face: info.face,
      level: level,
      fans: info.follower,
      following: info.following,
      vip: MemberVip(
        type: info.vipType,
        status: info.vipStatus,
        labelText: info.isVip
            ? (info.isYearVip ? '年度大会员' : '大会员')
            : null,
      ),
      levelInfo: MemberLevelInfo(
        currentLevel: level,
        identity: int.tryParse(li?.identity ?? ''),
      ),
      likes: likeNum != null ? MemberLikes(likeNum: likeNum) : null,
    );
  }

  /// 经验进度数据：详细卡片接口优先，登录用户信息兜底。
  MemberCardInfoData? _cardInfoFor(UserInfoModel? info) {
    final li = info?.levelInfo;
    final ci = _cardInfo;
    if (li == null && ci == null) return null;
    return MemberCardInfoData(
      currentLevel: ci?.currentLevel ?? li?.currentLevel ?? info?.level,
      currentMin: ci?.currentMin ?? li?.currentMin,
      currentExp: ci?.currentExp ?? li?.currentExp,
      nextExp: ci?.nextExp ?? li?.nextExp,
      follower: ci?.follower ?? info?.follower,
      likeNum: ci?.likeNum,
    );
  }

  Future<void> _onLogout(BuildContext context) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定要退出当前账号吗？'),
        actions: [
          MiuixTextButton('取消', onPressed: () => Navigator.pop(ctx, false)),
          MiuixTextButton('确定', onPressed: () => Navigator.pop(ctx, true), colors: MiuixButtonColors(color: AppColors.transparent, disabledColor: AppColors.transparent, contentColor: AppColors.red, disabledContentColor: AppColors.red)),
        ],
      ),
    );
    if (confirmed != true) return;
    await LoginUtils.onLogoutMain();
  }
}

// ════════════════════════════════════════════════════════════════
// 未登录提示卡片 — 头像 + 点击登录 / 登录后同步你的账户数据
// ════════════════════════════════════════════════════════════════

class _LoginPromptCard extends StatelessWidget {
  const _LoginPromptCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    const typo = AppTypography.miuix;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 0, 20, 12),
          child: Row(
            children: [
              Container(
                width: 78,
                height: 78,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  gradient: LinearGradient(
                    colors: [
                      biliPink,
                      biliPink.withValues(alpha: 0.7),
                    ],
                  ),
                  border: Border.all(
                    color: AppColors.white.withValues(alpha: 0.3),
                    width: 1.5,
                  ),
                ),
                child: AppIcon(AppIcons.profile(),
                    color: AppColors.white, size: 36),
              ),
              const SizedBox(width: 16),
              Expanded(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      '点击登录',
                      style: tokens.ink.copyWith(
                        height: 1,
                        fontWeight: typo.titleWeight,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      '登录后同步你的账户数据',
                      style: tokens.ink.copyWith(
                        color: cs.onSurface.withValues(alpha: 0.6),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// 设置组 — 账号切换 / 退出登录 / 设置（AppGroup + AppListItem）
// ════════════════════════════════════════════════════════════════

class _SettingsGroup extends StatelessWidget {
  const _SettingsGroup({
    required this.isLogin,
    required this.onLogout,
  });

  final bool isLogin;
  final Future<void> Function(BuildContext) onLogout;

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    const shapes = AppShapes.miuix;
    // 阶段5d-L1：M3 分支已移除。
    final r = Radius.circular(shapes.large.x);

    // NormalItem.getTrailing 的签名已随 B2-t 迁移为 TeakTokens。
    Widget trailingChevron(TeakTokens tokens) => AppIcon(AppIcons.chevronForward(),
          size: 14,
          color: tokens.colors.onSurfaceVariant,
        );

    return Column(
      children: [
        AppGroup(
          margin: const EdgeInsets.symmetric(horizontal: Style.lg),
          children: [
            NormalItem(
              leading: AppIcon(AppIcons.switchAccount(), color: cs.primary),
              title: '账号切换',
              getTrailing: trailingChevron,
              borderRadius: isLogin
                  ? BorderRadius.vertical(top: r)
                  : BorderRadius.all(r),
              // 直接进入登录页（**无论当前是否已登录**）：账号切换的入口语义
              // 就是去登录页换一个账号登录。原实现走 `_guarded` + 空回调，
              // 导致「已登录」时点击毫无反应（未登录时才偶然可用）。
              onTap: (ctx, _) {
                AppLogger.w('Coverage', 'profile account-switch → login page');
                showLoginPage(context);
              },
            ),
            if (isLogin)
              NormalItem(
                leading: AppIcon(AppIcons.logout(), color: AppColors.red),
                title: '退出登录',
                titleStyle: const TextStyle(color: AppColors.red),
                getTrailing: trailingChevron,
                borderRadius: BorderRadius.vertical(bottom: r),
                onTap: (ctx, _) => onLogout(context),
              ),
          ],
        ),
        const SizedBox(height: Style.md),
        AppGroup(
          margin: const EdgeInsets.symmetric(horizontal: Style.lg),
          children: [
            NormalItem(
              leading: AppIcon(AppIcons.settings(), color: cs.primary),
              title: '设置',
              getTrailing: trailingChevron,
              borderRadius: BorderRadius.all(r),
              onTap: (ctx, _) => Navigator.push(
                context,
                AppRoute(builder: (_) => const SettingPage()),
              ),
            ),
          ],
        ),
      ],
    );
  }
}
