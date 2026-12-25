import 'package:flutter/foundation.dart' show Listenable, ValueListenable;
import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/user_info_card.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/account/login_utils.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/models/user/user_info.dart';
import 'package:winwin/pages/download/download_page.dart';
import 'package:winwin/pages/fav/fav_page.dart';
import 'package:winwin/pages/history/history_page.dart';
import 'package:winwin/pages/login/login_page.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/pages/setting/setting_page.dart';
import 'package:winwin/pages/setting/widgets/normal_item.dart';
import 'package:winwin/pages/toview/toview_page.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_data_colors.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/ui/adaptive/adaptive.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';
import 'package:winwin/ui/profile/widgets/profile_sections.dart';

/// 个人页 — 卡片化自适应布局（设计稿 v5 落地）。
///
/// 结构：
/// ```
/// ┌────────────────────────────────────────────┐
/// │ 用户信息主卡（framed UserInfoCard）          │
/// │  · 窄窗：经验条通栏在上，四统计块另起一行     │
/// │  · 宽窗（窗口 ≥ 1280）：经验条压缩左侧 32%，  │
/// │    关注/粉丝/硬币/获赞并排嵌入右侧同一行      │
/// ├────────────────────────────────────────────┤
/// │ 快捷入口（四宫格，AdaptiveGrid）             │
/// ├────────────────────────────────────────────┤
/// │ 离线缓存（横幅状态卡）                       │
/// ├────────────────────────────────────────────┤
/// │ AdaptiveStack：我的收藏 / 历史记录 / 稍后再看 │
/// │  · 窄窗：一行一个，卡内多行多列自适应网格      │
/// │  · 宽窗（≥1280）：一行三个，每卡 2×2 网格     │
/// ├────────────────────────────────────────────┤
/// │ 设置卡（账号切换 / 设置 / 退出登录）          │
/// │  · 窄窗：一行一个（纵向 + 横向分割线）         │
/// │  · 宽窗（≥1280）：一行三个（三列 + 纵向分割线）│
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

  /// 快捷入口数量（由各分区加载完成后回填）。
  final ValueNotifier<int?> _downloadCount = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _favCount = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _historyCount = ValueNotifier<int?>(null);
  final ValueNotifier<int?> _toviewCount = ValueNotifier<int?>(null);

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
    _downloadCount.dispose();
    _favCount.dispose();
    _historyCount.dispose();
    _toviewCount.dispose();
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

  /// 拉取自己的详细卡片数据：
  /// - `/x/web-interface/card`：获赞 / 经验进度 / 简介；
  /// - APP `/x/v2/space`：空间标签（IP 属地、学校信息，Web 卡片接口不返回）。
  ///
  /// 两个请求并行；失败静默降级，卡片其余字段由登录用户信息映射兜底。
  Future<void> _loadCardInfo({bool force = false}) async {
    final mid = AccountService().userInfo?.mid;
    if (mid == null || mid <= 0) return;
    if (!force && mid == _cardInfoMid && _cardInfo != null) return;
    _cardInfoMid = mid;
    final cardInfoFuture = MemberHttp.memberCardInfo(mid: mid);
    final spaceFuture = MemberHttp.space(mid: mid);
    final cardInfoRes = await cardInfoFuture;
    final spaceRes = await spaceFuture;
    if (!mounted || _cardInfoMid != mid) return;

    MemberCardInfoData? ci;
    MemberCard? spaceCard;
    if (cardInfoRes case Success(:final response)) ci = response;
    if (spaceRes case Success(:final response)) spaceCard = response.card;
    if (ci == null && spaceCard == null) return;

    final List<MemberSpaceTag> spaceTags =
        (spaceCard?.spaceTags.isNotEmpty ?? false)
            ? spaceCard!.spaceTags
            : (ci?.spaceTags ?? const <MemberSpaceTag>[]);
    final String? sign = (spaceCard?.sign?.isNotEmpty ?? false)
        ? spaceCard!.sign
        : ci?.sign;

    setState(() {
      _cardInfo = MemberCardInfoData(
        currentLevel: ci?.currentLevel ?? spaceCard?.levelInfo?.currentLevel,
        currentMin: ci?.currentMin,
        currentExp: ci?.currentExp,
        nextExp: ci?.nextExp,
        archiveCount: ci?.archiveCount,
        articleCount: ci?.articleCount,
        follower: ci?.follower ?? spaceCard?.fans,
        likeNum: ci?.likeNum ?? spaceCard?.likes?.likeNum,
        spaceLImg: ci?.spaceLImg,
        spaceSImg: ci?.spaceSImg,
        sign: sign,
        spaceTags: spaceTags,
      );
    });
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
            children: <Widget>[
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 24),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 1360),
                    child: AdaptiveContainer(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: <Widget>[
                        _buildProfileHeader(context, info, isLogin),
                        const SizedBox(height: 12),
                        _QuickEntryCard(
                          isLogin: isLogin,
                          downloadCount: _downloadCount,
                          favCount: _favCount,
                          historyCount: _historyCount,
                          toviewCount: _toviewCount,
                          onOpenDownload: () => showDownloadPage(context),
                          onOpenFav: () => _openFavPage(context),
                          onOpenHistory: () => _gotoHistory(context),
                          onOpenToview: () => _openToviewPage(context),
                        ),
                        const SizedBox(height: 12),
                        ProfileDownloadSection(
                          key: _downloadKey,
                          onCountChanged: (int? v) => _downloadCount.value = v,
                        ),
                        const SizedBox(height: 12),
                        AdaptiveStack(
                          spacing: 12,
                          wideSpacing: 16,
                          runSpacing: 12,
                          children: <Widget>[
                            ProfileFavSection(
                              key: _favKey,
                              onCountChanged: (int? v) => _favCount.value = v,
                            ),
                            ProfileHistorySection(
                              key: _historyKey,
                              onNavigate: widget.onNavigate,
                              onCountChanged: (int? v) =>
                                  _historyCount.value = v,
                            ),
                            ProfileToviewSection(
                              key: _toviewKey,
                              onCountChanged: (int? v) =>
                                  _toviewCount.value = v,
                            ),
                          ],
                        ),
                        const SizedBox(height: 12),
                        _SettingsGroup(
                          isLogin: isLogin,
                          onLogout: _onLogout,
                        ),
                      ],
                    ),
                  ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// 顶部用户信息区：我的页主卡形态（framed），窄/宽窗自适应经验条与统计行。
  Widget _buildProfileHeader(
    BuildContext context,
    UserInfoModel? info,
    bool isLogin,
  ) {
    if (!isLogin) {
      return _LoginPromptCard(onTap: () => showLoginPage(context));
    }
    final mid = info?.mid ?? 0;
    void openSpace() {
      if (mid > 0) {
        Navigator.push(
          context,
          AppRoute(builder: (_) => MemberSpacePage(mid: mid)),
        );
      }
    }

    return MouseRegion(
      cursor: mid > 0 ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: mid > 0 ? openSpace : null,
        child: UserInfoCard(
          mid: mid,
          card: _memberCardFrom(info),
          cardInfo: _cardInfoFor(info),
          silence: info?.silence,
          isOwner: true,
          framed: true,
          onOpenSpace: mid > 0 ? openSpace : null,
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
    );
  }

  /// 登录用户信息 + 详细卡片 → 用户空间卡片模型
  /// （头像/昵称/等级/会员/关注/粉丝/获赞 + 简介/空间标签）。
  MemberCard? _memberCardFrom(UserInfoModel? info) {
    if (info == null) return null;
    final li = info.levelInfo;
    final level = info.level ?? li?.currentLevel;
    final likeNum = _cardInfo?.likeNum;
    return MemberCard(
      mid: info.mid,
      name: info.name,
      face: info.face,
      sign: _cardInfo?.sign,
      spaceTags: _cardInfo?.spaceTags ?? const [],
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
      sign: ci?.sign,
      spaceTags: ci?.spaceTags ?? const [],
    );
  }

  void _gotoHistory(BuildContext context) {
    if (widget.onNavigate != null) {
      widget.onNavigate!(AppPage.history);
    } else {
      showHistoryPage(context);
    }
  }

  void _openFavPage(BuildContext context) {
    Navigator.of(context)
        .push(AppRoute<void>(builder: (_) => const FavPage()))
        .then((_) => _favKey.currentState?.reload());
  }

  void _openToviewPage(BuildContext context) {
    Navigator.of(context)
        .push(AppRoute<void>(builder: (_) => const ToviewPage()))
        .then((_) => _toviewKey.currentState?.reload());
  }

  Future<void> _onLogout(BuildContext context) async {
    final confirmed = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: const Text('退出登录'),
        content: const Text('确定要退出当前账号吗？'),
        actions: [
          MiuixTextButton('取消', onPressed: () => Navigator.pop(ctx, false)),
          MiuixTextButton(
            '确定',
            onPressed: () => Navigator.pop(ctx, true),
            colors: MiuixButtonColors(
              color: AppColors.transparent,
              disabledColor: AppColors.transparent,
              contentColor: AppColors.red,
              disabledContentColor: AppColors.red,
            ),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    await LoginUtils.onLogoutMain();
  }
}

// ════════════════════════════════════════════════════════════════
// 未登录主卡 — 点击登录 / 登录后同步账户数据
// ════════════════════════════════════════════════════════════════

class _LoginPromptCard extends StatelessWidget {
  const _LoginPromptCard({required this.onTap});

  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final bool isDark = tokens.isDark;
    final double radius = AppShapes.miuix.large.x;

    return MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: Container(
        decoration: BoxDecoration(
          color: cs.surfaceContainer,
          borderRadius: BorderRadius.circular(radius),
        ),
        clipBehavior: Clip.antiAlias,
        child: Stack(
          children: <Widget>[
            Positioned.fill(
              child: IgnorePointer(
                child: DecoratedBox(
                  decoration: BoxDecoration(
                    gradient: RadialGradient(
                      center: const Alignment(1.0, -1.0),
                      radius: 1.15,
                      colors: <Color>[
                        cs.primary.withValues(alpha: isDark ? 0.17 : 0.20),
                        cs.primary.withValues(alpha: 0.0),
                      ],
                      stops: const <double>[0.0, 0.68],
                    ),
                  ),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: <Widget>[
                  Container(
                    width: 72,
                    height: 72,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: LinearGradient(
                        colors: <Color>[
                          cs.primary,
                          cs.primary.withValues(alpha: 0.7),
                        ],
                      ),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: cs.primary.withValues(alpha: 0.25),
                          blurRadius: 18,
                          offset: const Offset(0, 8),
                        ),
                      ],
                    ),
                    child: Center(
                      child: AppIcon(
                        AppIcons.profile(),
                        color: AppColors.white,
                        size: 34,
                      ),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Text(
                          '点击登录',
                          style: tokens.ink.copyWith(
                            fontSize: AppFontSizes.headlineSmall,
                            fontWeight: FontWeight.w700,
                            height: 1.2,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          '登录后同步你的账户数据、收藏与观看历史',
                          style: TextStyle(
                            fontSize: AppFontSizes.bodyMedium,
                            color: cs.onSurfaceVariant,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    height: 38,
                    padding: const EdgeInsets.symmetric(horizontal: 20),
                    decoration: BoxDecoration(
                      color: cs.primary,
                      borderRadius: BorderRadius.circular(100),
                      boxShadow: <BoxShadow>[
                        BoxShadow(
                          color: cs.primary.withValues(alpha: 0.32),
                          blurRadius: 16,
                          offset: const Offset(0, 6),
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(
                        '立即登录',
                        style: TextStyle(
                          fontSize: AppFontSizes.bodyMedium,
                          fontWeight: FontWeight.w600,
                          color: cs.onPrimary,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// 快捷入口 — 四宫格（AdaptiveGrid，最小项宽 140）
// ════════════════════════════════════════════════════════════════

class _QuickEntryCard extends StatelessWidget {
  const _QuickEntryCard({
    required this.isLogin,
    required this.downloadCount,
    required this.favCount,
    required this.historyCount,
    required this.toviewCount,
    required this.onOpenDownload,
    required this.onOpenFav,
    required this.onOpenHistory,
    required this.onOpenToview,
  });

  final bool isLogin;
  final ValueListenable<int?> downloadCount;
  final ValueListenable<int?> favCount;
  final ValueListenable<int?> historyCount;
  final ValueListenable<int?> toviewCount;
  final VoidCallback onOpenDownload;
  final VoidCallback onOpenFav;
  final VoidCallback onOpenHistory;
  final VoidCallback onOpenToview;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.large.x),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: <Widget>[
                Text(
                  '快捷入口',
                  style: tokens.ink.copyWith(
                    fontSize: AppFontSizes.titleMedium,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  '常用功能与内容入口',
                  style: TextStyle(
                    fontSize: AppFontSizes.labelMedium,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 10),
          ListenableBuilder(
            listenable: Listenable.merge(<Listenable>[
              downloadCount,
              favCount,
              historyCount,
              toviewCount,
            ]),
            builder: (BuildContext context, Widget? _) {
              final String? d = downloadCount.value?.toString();
              final String? f = favCount.value?.toString();
              final String? h = historyCount.value?.toString();
              final String? t = toviewCount.value?.toString();
              return AdaptiveGrid(
                minItemWidth: 140,
                spacing: 8,
                runSpacing: 8,
                children: <Widget>[
                  _QuickTile(
                    icon: AppIcons.download(),
                    label: '离线缓存',
                    subtitle: d != null ? '$d 个缓存' : '本地缓存',
                    color: cs.primary,
                    onTap: onOpenDownload,
                  ),
                  _QuickTile(
                    icon: AppIcons.favorite(),
                    label: '我的收藏',
                    subtitle: isLogin
                        ? (f != null ? '$f 个收藏夹' : '我的收藏')
                        : '登录后同步',
                    color: AppDataColors.msgAt,
                    onTap: onOpenFav,
                  ),
                  _QuickTile(
                    icon: AppIcons.history(),
                    label: '历史记录',
                    subtitle: isLogin
                        ? (h != null ? '$h 条记录' : '历史记录')
                        : '登录后同步',
                    color: AppDataColors.msgReply,
                    onTap: onOpenHistory,
                  ),
                  _QuickTile(
                    icon: AppIcons.watchLater(),
                    label: '稍后再看',
                    subtitle: isLogin
                        ? (t != null ? '$t 个视频' : '稍后再看')
                        : '登录后同步',
                    color: AppDataColors.medalPurple,
                    onTap: onOpenToview,
                  ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _QuickTile extends StatelessWidget {
  const _QuickTile({
    required this.icon,
    required this.label,
    required this.subtitle,
    required this.color,
    required this.onTap,
  });

  final IconData icon;
  final String label;
  final String subtitle;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    return MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(6, 12, 6, 10),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: color.withValues(alpha: 0.13),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Center(
                child: AppIcon(icon, size: 22, color: color),
              ),
            ),
            const SizedBox(height: 8),
            Text(
              label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: tokens.ink.copyWith(
                fontSize: AppFontSizes.bodyMedium,
                fontWeight: FontWeight.w600,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              subtitle,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: TextStyle(
                fontSize: AppFontSizes.labelMedium,
                color: cs.onSurfaceVariant,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// ════════════════════════════════════════════════════════════════
// 设置卡 — 账号切换 / 设置 / 退出登录（AdaptiveStack：一行一个 ↔ 一行三个）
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

    Widget trailingChevron(TeakTokens tokens) => AppIcon(
          AppIcons.chevronForward(),
          size: 14,
          color: tokens.colors.onSurfaceVariant,
        );

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.large.x),
      ),
      clipBehavior: Clip.antiAlias,
      child: AdaptiveBuilder(
        builder: (BuildContext context, AdaptiveMetrics metrics) {
          final bool wide = metrics.atLeast(AdaptiveSizeClass.md);
          final List<Widget> rows = <Widget>[
            NormalItem(
              leading: AppIcon(AppIcons.switchAccount(), color: cs.primary),
              title: isLogin ? '账号切换' : '登录 / 切换账号',
              getTrailing: trailingChevron,
              onTap: (ctx, _) {
                AppLogger.w('Coverage', 'profile account-switch → login page');
                showLoginPage(context);
              },
            ),
            NormalItem(
              leading: AppIcon(AppIcons.settings(), color: cs.primary),
              title: '设置',
              getTrailing: trailingChevron,
              onTap: (ctx, _) => Navigator.push(
                context,
                AppRoute(builder: (_) => const SettingPage()),
              ),
            ),
            if (isLogin)
              NormalItem(
                leading: AppIcon(AppIcons.logout(), color: AppColors.red),
                title: '退出登录',
                titleStyle: const TextStyle(color: AppColors.red),
                getTrailing: trailingChevron,
                onTap: (ctx, _) => onLogout(context),
              ),
          ];

          if (wide) {
            return Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: <Widget>[
                  for (int i = 0; i < rows.length; i++) ...<Widget>[
                    if (i > 0)
                      Container(
                        width: 1,
                        height: 24,
                        color: cs.outlineVariant.withValues(alpha: 0.85),
                      ),
                    Expanded(child: rows[i]),
                  ],
                ],
              ),
            );
          }

          return Padding(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: <Widget>[
                for (int i = 0; i < rows.length; i++) ...<Widget>[
                  if (i > 0)
                    Container(
                      height: 1,
                      margin: const EdgeInsets.only(left: 50, right: 16),
                      color: cs.outlineVariant.withValues(alpha: 0.85),
                    ),
                  rows[i],
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}
