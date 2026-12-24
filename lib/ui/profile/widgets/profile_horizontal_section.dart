import 'package:teak_ui/teak_ui.dart'
    show
        MiuixIconButton,
        MiuixPressFeedbackType,
        MiuixPressable,
        TeakTheme;
import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/ui/adaptive/adaptive.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';

/// 个人页分区卡片容器（白卡 `surfaceContainer` + 16 圆角 + 裁切）。
class ProfileSectionCard extends StatelessWidget {
  const ProfileSectionCard({super.key, required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.large.x),
      ),
      clipBehavior: Clip.antiAlias,
      child: child,
    );
  }
}

/// 个人页各内容分区的统一标题行：标题 + 数量胶囊 + 箭头 + 刷新按钮。
class ProfileSectionHeader extends StatelessWidget {
  const ProfileSectionHeader({
    super.key,
    required this.title,
    this.count,
    this.onTapTitle,
    this.onRefresh,
    this.isRefreshing = false,
  });

  final String title;
  final int? count;
  final VoidCallback? onTapTitle;
  final VoidCallback? onRefresh;
  final bool isRefreshing;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;

    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 8, 10, 6),
      child: Row(
        children: <Widget>[
          MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: onTapTitle,
            borderRadius: const BorderRadius.all(Radius.circular(10)),
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 8),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.ink.copyWith(
                      fontSize: AppFontSizes.titleMedium,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  if (count != null) ...<Widget>[
                    const SizedBox(width: 6),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 7,
                        vertical: 1,
                      ),
                      decoration: BoxDecoration(
                        color: cs.primary.withValues(alpha: 0.12),
                        borderRadius: BorderRadius.circular(100),
                      ),
                      child: Text(
                        '$count',
                        style: TextStyle(
                          fontSize: AppFontSizes.bodySmall,
                          fontWeight: FontWeight.w700,
                          color: cs.primary,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ],
                  const SizedBox(width: 6),
                  AppIcon(
                    AppIcons.chevronForward(),
                    size: 14,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
          const Spacer(),
          if (onRefresh != null)
            MiuixIconButton(
              onPressed: isRefreshing ? null : onRefresh,
              child: AppTooltip(
                message: '刷新$title',
                child: isRefreshing
                    ? SizedBox(
                        width: 16,
                        height: 16,
                        child: AppProgressIndicator(
                          strokeWidth: 2,
                          color: cs.primary,
                        ),
                      )
                    : AppIcon(AppIcons.refresh(), size: 20),
              ),
            ),
        ],
      ),
    );
  }
}

/// 分区横幅：离线缓存状态 / 空态 / 未登录占位统一形态。
class ProfileBanner extends StatelessWidget {
  const ProfileBanner({
    super.key,
    required this.icon,
    required this.title,
    this.subtitle,
    this.actionText,
    this.onTap,
  });

  final IconData icon;
  final String title;
  final String? subtitle;
  final String? actionText;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final Widget? action = actionText == null
        ? null
        : MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.96,
            onPressed: onTap,
            borderRadius: const BorderRadius.all(Radius.circular(100)),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.12),
                borderRadius: BorderRadius.circular(100),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    actionText!,
                    style: TextStyle(
                      fontSize: AppFontSizes.bodySmall,
                      fontWeight: FontWeight.w600,
                      color: cs.primary,
                    ),
                  ),
                  const SizedBox(width: 2),
                  AppIcon(
                    AppIcons.chevronForward(),
                    size: 13,
                    color: cs.primary,
                  ),
                ],
              ),
            ),
          );

    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: tokens.isDark
            ? cs.surfaceContainerHighest
            : cs.surfaceContainerLow,
        borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
      ),
      child: Row(
        children: <Widget>[
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: cs.primary.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(14),
            ),
            child: Center(
              child: AppIcon(icon, size: 22, color: cs.primary),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                Text(
                  title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.ink.copyWith(
                    fontSize: AppFontSizes.bodyLarge,
                    fontWeight: FontWeight.w600,
                    height: 1.35,
                  ),
                ),
                if (subtitle != null) ...<Widget>[
                  const SizedBox(height: 2),
                  Text(
                    subtitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSizes.bodySmall,
                      color: cs.onSurfaceVariant,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          if (action != null) ...<Widget>[
            const SizedBox(width: 8),
            action,
          ],
        ],
      ),
    );
  }
}

/// 收藏夹网格卡片（16:9 封面 + 双层折叠硬阴影 + 标题 + 共 n 条视频）。
class ProfileFolderCard extends StatelessWidget {
  const ProfileFolderCard({
    super.key,
    required this.title,
    required this.cover,
    required this.count,
    required this.isPublic,
    required this.onTap,
    this.heroTag,
  });

  final String title;
  final String cover;
  final int count;
  final bool isPublic;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final double radius = AppShapes.miuix.small.x;

    return MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          DecoratedBox(
            decoration: BoxDecoration(
              borderRadius: BorderRadius.all(Radius.circular(radius)),
              boxShadow: <BoxShadow>[
                BoxShadow(
                  color: cs.onInverseSurface.withValues(alpha: 0.4),
                  offset: const Offset(4, -6),
                ),
              ],
            ),
            child: AspectRatio(
              aspectRatio: 16 / 9,
              child: ClipRRect(
                borderRadius: BorderRadius.all(Radius.circular(radius)),
                child: LayoutBuilder(
                  builder: (
                    BuildContext context,
                    BoxConstraints constraints,
                  ) {
                    final double w = constraints.maxWidth;
                    final double h = constraints.maxHeight;
                    if (cover.isNotEmpty) {
                      return NetworkImgLayer(
                        src: cover,
                        width: w,
                        height: h,
                        heroTag: heroTag,
                      );
                    }
                    return ColoredBox(
                      color: cs.surfaceContainerHighest,
                      child: Center(
                        child: AppIcon(
                          isPublic ? AppIcons.folder() : AppIcons.lock(),
                          size: 32,
                          color: cs.primary,
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tokens.ink.copyWith(
                fontSize: AppFontSizes.bodyMedium,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            '共$count条视频 · ${isPublic ? '公开' : '私密'}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppFontSizes.labelMedium,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 视频网格卡片（历史记录 / 稍后再看）。
class ProfileVideoCard extends StatelessWidget {
  const ProfileVideoCard({
    super.key,
    required this.title,
    required this.cover,
    this.subtitle,
    this.durationBadge,
    this.progressFraction,
    required this.onTap,
    this.heroTag,
  });

  final String title;
  final String cover;
  final String? subtitle;
  final String? durationBadge;
  final double? progressFraction;
  final VoidCallback onTap;
  final String? heroTag;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final double radius = AppShapes.miuix.small.x;

    return MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: onTap,
      borderRadius: BorderRadius.circular(radius),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          AspectRatio(
            aspectRatio: 16 / 9,
            child: ClipRRect(
              borderRadius: BorderRadius.all(Radius.circular(radius)),
              child: LayoutBuilder(
                builder: (
                  BuildContext context,
                  BoxConstraints constraints,
                ) {
                  final double w = constraints.maxWidth;
                  final double h = constraints.maxHeight;
                  return Stack(
                    children: <Widget>[
                      Positioned.fill(
                        child: cover.isNotEmpty
                            ? NetworkImgLayer(
                                src: cover,
                                width: w,
                                height: h,
                                heroTag: heroTag,
                              )
                            : ColoredBox(color: cs.surfaceContainerHighest),
                      ),
                      if (durationBadge != null && durationBadge!.isNotEmpty)
                        Positioned(
                          right: 6,
                          bottom: (progressFraction != null &&
                                  progressFraction! > 0)
                              ? 7
                              : 6,
                          child: PBadge(
                            text: durationBadge!,
                            type: PBadgeType.duration,
                          ),
                        ),
                      if (progressFraction != null && progressFraction! > 0)
                        Positioned(
                          left: 0,
                          right: 0,
                          bottom: 0,
                          child: AppLinearProgressIndicator(
                            value: progressFraction!.clamp(0.0, 1.0),
                            minHeight: 3,
                            backgroundColor: AppColors.black26,
                            color: cs.primary,
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
          const SizedBox(height: 8),
          SizedBox(
            height: 36,
            child: Text(
              title,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: tokens.ink.copyWith(
                fontSize: AppFontSizes.bodyMedium,
                fontWeight: FontWeight.w600,
                height: 1.35,
              ),
            ),
          ),
          const SizedBox(height: 2),
          Text(
            subtitle ?? '',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: AppFontSizes.labelMedium,
              height: 1.4,
              color: cs.onSurfaceVariant,
            ),
          ),
        ],
      ),
    );
  }
}

/// 网格骨架屏（加载中占位；按统一自适应逻辑决定列数与条数）。
class ProfileGridSkeleton extends StatelessWidget {
  const ProfileGridSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return AdaptiveBuilder(
      builder: (BuildContext context, AdaptiveMetrics metrics) {
        final int count = metrics.atLeast(AdaptiveSizeClass.md) ? 4 : 8;
        return AdaptiveGrid(
          minItemWidth: 170,
          spacing: 12,
          runSpacing: 14,
          columns: metrics.atLeast(AdaptiveSizeClass.md) ? 2 : null,
          children: List<Widget>.generate(count, (int i) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                AspectRatio(
                  aspectRatio: 16 / 9,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                      borderRadius: BorderRadius.circular(
                        AppShapes.miuix.small.x,
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: double.infinity,
                  height: 14,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                FractionallySizedBox(
                  widthFactor: 0.55,
                  alignment: Alignment.centerLeft,
                  child: Container(
                    height: 12,
                    decoration: BoxDecoration(
                      color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
              ],
            );
          }),
        );
      },
    );
  }
}

/// 横向卡片骨架屏（加载中占位；保留给紧凑高度场景与回归测试）。
class ProfileCardSkeleton extends StatelessWidget {
  const ProfileCardSkeleton({super.key, this.height = 180});

  final double height;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    const shapes = AppShapes.miuix;
    final radius = shapes.medium;
    // 阶段4D：骨架内容高度随宿主高度收缩（120/165/180 三种调用）。
    // 垂直可用 = height − ListView 上下内距 12；文字占位固定 40，
    // 封面取剩余空间但不超过 16:9 的 90dp，避免紧凑高度下溢出。
    final coverHeight = (height - 52).clamp(48.0, 90.0);
    final coverWidth = coverHeight * 16 / 9;

    return SizedBox(
      height: height,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
        scrollDirection: Axis.horizontal,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: 4,
        separatorBuilder: (_, _) => const SizedBox(width: 12),
        itemBuilder: (context, index) {
          return SizedBox(
            width: 160,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                ClipRRect(
                  borderRadius: BorderRadius.all(radius),
                  child: Container(
                    width: coverWidth,
                    height: coverHeight,
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                  ),
                ),
                const SizedBox(height: 8),
                Container(
                  width: 130,
                  height: 14,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
                const SizedBox(height: 6),
                Container(
                  width: 80,
                  height: 12,
                  decoration: BoxDecoration(
                    color: cs.surfaceContainerHighest.withValues(alpha: 0.3),
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    );
  }
}
