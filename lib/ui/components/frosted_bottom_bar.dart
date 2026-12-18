import 'package:teak_ui/teak_ui.dart';
import 'package:flutter/widgets.dart';

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/core/account/account_service.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/services/msg_unread_service.dart';

import 'package:winwin/core/input/app_search_scope.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/app_shell_metrics.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/theme/app_typography.dart';

/// 顶层导航页面枚举。
enum AppPage { home, dynamic, history, whisper, profile }

/// 导航项配置 — 图标 / 标签。
///
/// 供 [FrostedBottomBar] 与桌面侧边栏共用，保证两端导航项一致；
/// 选中态统一取主题 `primary`（HyperOS 品牌粉），不再按页面分色。
class NavDestination {
  final AppPage page;
  final String label;

  const NavDestination(
    this.page,
    this.label,
  );
  /// 依据 [UiStyle] 动态分发 M3 与 Miuix 图标
  IconData icon({bool selected = false}) => switch (page) {
        AppPage.home => AppIcons.home(selected: selected),
        AppPage.dynamic => AppIcons.dynamic(selected: selected),
        AppPage.history => AppIcons.history(selected: selected),
        AppPage.whisper => AppIcons.whisper(selected: selected),
        AppPage.profile => AppIcons.profile(selected: selected),
      };

  IconData get outlinedIcon => icon(selected: false);
  IconData get filledIcon => icon(selected: true);
}

/// 默认导航项顺序（可后续接入 [SettingBoxKey.navBarSort] 用户重排）。
///
/// 列表数量是侧栏最小窗口高度的**唯一来源**：`WindowStateController
/// .minimumWindowSize` 按 `navDestinations.length` 推导最小高度。未来自定义
/// 导航栏增删 TAB 后，调用 `WindowStateController.applyMinimumWindowSize()`
/// 即可让窗口最小高度自动适配新的 TAB 数量。
const List<NavDestination> navDestinations = [
  NavDestination(AppPage.home, '首页'),
  NavDestination(AppPage.dynamic, '动态'),
  NavDestination(AppPage.history, '历史'),
  NavDestination(AppPage.whisper, '消息'),
  NavDestination(AppPage.profile, '我的'),
];

/// 导航项自适应图标：
/// 1. 「我的」页面在登录状态下展示用户头像，未登录展示默认图标；
/// 2. 「消息」页面在有未读消息（四类互动 + 私信）时展示红底未读角标气泡。
class NavDestinationIcon extends StatelessWidget {
  final NavDestination destination;
  final bool selected;
  final double size;

  /// 选中态颜色覆写；null = 主题 `primary`。
  ///
  /// 窄窗玻璃胶囊的选中底衬为实心品牌粉，需传 `onPrimary` 保证对比度；
  /// 宽屏侧栏为浅粉底衬，保持默认品牌粉。
  final Color? selectedColor;

  const NavDestinationIcon({
    super.key,
    required this.destination,
    required this.selected,
    this.size = 24,
    this.selectedColor,
  });

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final color =
        selected ? (selectedColor ?? cs.primary) : cs.onSurfaceVariant;
    final iconData = destination.icon(selected: selected);

    if (destination.page == AppPage.profile) {
      return ListenableBuilder(
        listenable: AccountService(),
        builder: (context, _) {
          final account = AccountService();
          // 演示模式下头像走程序默认图标（displayUserInfo.face 已置空）。
          final face = account.displayUserInfo?.face ?? '';
          if (account.isLogin && face.isNotEmpty) {
            return Container(
              width: size,
              height: size,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                border: Border.all(
                  color: selected
                      ? (selectedColor ?? cs.primary)
                      : cs.outlineVariant.withValues(alpha: 0.5),
                  width: selected ? 2 : 1,
                ),
              ),
              child: ClipOval(
                child: CachedNetworkImage(
                  imageUrl: ImageUtils.thumbnailUrl(face, type: 'avatar'),
                  fit: BoxFit.cover,
                  memCacheWidth: ImageUtils.decodeClamp(size, context, max: 256),
                  memCacheHeight: ImageUtils.decodeClamp(size, context, max: 256),
                  placeholder: (_, _) => const ColoredBox(
                    color: AppColors.grey,
                    child: SizedBox.expand(),
                  ),
                  errorBuilder: (_, _, _) => AppIcon(
                    iconData,
                    color: color,
                    size: size - 4,
                  ),
                ),
              ),
            );
          }
          return AppIcon(
            iconData,
            color: color,
            size: size,
          );
        },
      );
    }

    final Widget baseIcon = AppIcon(
      iconData,
      color: color,
      size: size,
    );

    if (destination.page == AppPage.whisper) {
      return ListenableBuilder(
        listenable: Listenable.merge([MsgUnreadService(), Pref.demoModeNotifier]),
        builder: (context, _) {
          // 演示模式：不显示未读角标（账号数据脱敏）。
          if (Pref.demoMode) return baseIcon;
          final unreadCount = MsgUnreadService().totalUnread;
          final label = unreadCount > 99 ? '99+' : unreadCount.toString();

          // 阶段5d-L1：M3 分支已移除；原生 BadgedBox + Badge（error 容器 /
          // onError 内容色取自桥接主题）。
          if (unreadCount <= 0) return baseIcon;
          return MiuixBadgedBox(
            badge: MiuixBadge(
              child: Text(
                label,
                style: TextStyle(
                  fontSize: AppFontSizes.labelSmall,
                  color: cs.onError,
                  fontWeight: FontWeight.bold,
                ),
              ),
            ),
            child: baseIcon,
          );
        },
      );
    }

    return baseIcon;
  }
}

/// 浮动底部导航栏 — HyperOS 玻璃胶囊 + 独立搜索键（阶段 2B）。
///
/// 高级材质开启：`MiuixGlassNavigationBar`（54dp，实心品牌粉选中 pill，
/// 右侧 48dp 圆形玻璃搜索键）；关闭：回退 `MiuixFloatingNavigationBar` +
/// 实色圆形搜索键。由 [MainLayout] 通过 [AnimatedSlide] 控制滚动联动显隐。
class FrostedBottomBar extends StatelessWidget {
  const FrostedBottomBar({
    super.key,
    required this.currentIndex,
    required this.onSelect,
  });

  final int currentIndex;
  final ValueChanged<int> onSelect;

  void _openSearch(BuildContext context) {
    openSearchPage(context);
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final advanced = AppMaterialNotifier.advanced.value;

    final searchChild = AppIcon(
      AppIcons.search(),
      size: 20,
      color: cs.onSurface,
    );
    final searchButton = advanced
        ? MiuixGlassIconButton(
            onPressed: () => _openSearch(context),
            inheritTopBarMaterial: false,
            size: AppShellMetrics.searchButtonSize,
            tooltip: '搜索',
            child: searchChild,
          )
        : MiuixIconButton(
            onPressed: () => _openSearch(context),
            minWidth: AppShellMetrics.searchButtonSize,
            minHeight: AppShellMetrics.searchButtonSize,
            cornerRadius: AppShellMetrics.searchButtonSize / 2,
            backgroundColor: cs.surfaceContainer,
            child: searchChild,
          );

    final bar = advanced
        ? MiuixGlassNavigationBar(
            items: [
              for (var i = 0; i < navDestinations.length; i++)
                MiuixGlassNavigationItem(
                  label: navDestinations[i].label,
                  icon: NavDestinationIcon(
                    destination: navDestinations[i],
                    selected: i == currentIndex,
                    selectedColor: cs.onPrimary,
                    size: 24,
                  ),
                ),
            ],
            selectedIndex: currentIndex,
            onSelect: onSelect,
            height: AppShellMetrics.capsuleHeight,
            actionSpacing: AppShellMetrics.searchActionSpacing,
            indicatorColor: cs.primary,
            indicatorPressedColor: cs.primary.withValues(alpha: 0.85),
            selectedColor: cs.onPrimary,
            unselectedColor: cs.onSurfaceVariant,
            trailingAction: searchButton,
          )
        : Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Flexible(
                child: MiuixFloatingNavigationBar(
                  children: [
                    for (var i = 0; i < navDestinations.length; i++)
                      MiuixFloatingNavigationBarItem(
                        label: navDestinations[i].label,
                        selected: i == currentIndex,
                        onPressed: () => onSelect(i),
                        icon: NavDestinationIcon(
                          destination: navDestinations[i],
                          selected: i == currentIndex,
                          size: 24,
                        ),
                      ),
                  ],
                ),
              ),
              const SizedBox(width: AppShellMetrics.searchActionSpacing),
              searchButton,
            ],
          );

    return Padding(
      padding: const EdgeInsets.only(
        left: 16,
        right: 16,
        bottom: AppShellMetrics.capsuleBottomMargin,
      ),
      child: bar,
    );
  }
}

