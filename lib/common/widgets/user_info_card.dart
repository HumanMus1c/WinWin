import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';

import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/common/widgets/app_chip.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/common/widgets/demo_editable.dart';
import 'package:winwin/common/widgets/image/image_gallery_viewer.dart';
import 'package:winwin/common/widgets/level_badge.dart';
import 'package:winwin/common/widgets/medal_widget.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/demo/demo_overrides.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/pages/relation/member_relation_page.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_data_colors.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/ui/adaptive/adaptive.dart';
import 'package:winwin/ui/components/app_selectable_text.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/utils/num_utils.dart';

/// 演示模式：VIP 类型下拉选项。
const List<(int, String)> _kVipOptions = [
  (0, '无'),
  (1, '月度大会员'),
  (2, '年度大会员'),
];

/// 演示模式：等级下拉选项。
const List<(int, String)> _kLevelOptions = [
  (0, 'LV0'),
  (1, 'LV1'),
  (2, 'LV2'),
  (3, 'LV3'),
  (4, 'LV4'),
  (5, 'LV5'),
  (6, 'LV6'),
];

/// 演示模式粉丝牌预设配色选项。
const List<(int, String)> _kMedalColorOptions = [
  (0, '默认'),
  (1, '粉色'),
  (2, '蓝色'),
  (3, '青色'),
  (4, '紫色'),
  (5, '金色'),
  (6, '红色'),
];

/// 演示模式粉丝牌预设配色值。
const Map<int, Color> _kMedalColors = {
  1: AppDataColors.medalPink,
  2: AppDataColors.medalBlue,
  3: AppDataColors.medalTeal,
  4: AppDataColors.medalPurple,
  5: AppDataColors.medalGold,
  6: AppDataColors.medalRed,
};

/// 演示模式下可编辑的粉丝牌（牌子名 / 等级 / 配色，仅演示期生效）。
class _DemoMedalEdit extends StatefulWidget {
  const _DemoMedalEdit({
    required this.visible,
    required this.medalName,
    required this.level,
    this.backgroundColor,
    this.nameColor,
  });

  final bool visible;
  final String medalName;
  final int level;
  final Color? backgroundColor;
  final Color? nameColor;

  @override
  State<_DemoMedalEdit> createState() => _DemoMedalEditState();
}

class _DemoMedalEditState extends State<_DemoMedalEdit> {
  bool _hovered = false;

  @override
  void initState() {
    super.initState();
    Pref.demoModeNotifier.addListener(_onChanged);
    DemoOverrides.revision.addListener(_onChanged);
  }

  @override
  void dispose() {
    Pref.demoModeNotifier.removeListener(_onChanged);
    DemoOverrides.revision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _edit() {
    showAppDialog<void>(
      context: context,
      builder: (_) => _DemoMedalDialog(
        name: DemoOverrides.text('space.medal.name') ?? widget.medalName,
        level: DemoOverrides.choice('space.medal.level') ?? widget.level,
        colorIndex: DemoOverrides.choice('space.medal.color') ?? 0,
        canReset: DemoOverrides.text('space.medal.name') != null ||
            DemoOverrides.choice('space.medal.level') != null ||
            DemoOverrides.choice('space.medal.color') != null,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (!Pref.demoMode) {
      if (!widget.visible) return const SizedBox.shrink();
      return MedalWidget(
        medalName: widget.medalName,
        level: widget.level,
        backgroundColor: widget.backgroundColor ?? biliPink,
        nameColor: widget.nameColor ?? AppColors.white,
        onTap: () {
          showToast(context, '粉丝勋章: ${widget.medalName} Lv.${widget.level}');
        },
      );
    }
    // 演示模式：悬停高亮、点击编辑（覆盖值 ?? 真实值）。
    final name = DemoOverrides.text('space.medal.name') ?? widget.medalName;
    final level = DemoOverrides.choice('space.medal.level') ?? widget.level;
    final colorIndex = DemoOverrides.choice('space.medal.color') ?? 0;
    final bg = _kMedalColors[colorIndex] ?? widget.backgroundColor ?? biliPink;
    final hasOverride = DemoOverrides.text('space.medal.name') != null ||
        DemoOverrides.choice('space.medal.level') != null ||
        DemoOverrides.choice('space.medal.color') != null;
    final cs = TeakTheme.of(context).colors;
    return AppTooltip(
      message: '演示模式：点击编辑',
      child: MouseRegion(
        cursor: SystemMouseCursors.click,
        onEnter: (_) => setState(() => _hovered = true),
        onExit: (_) => setState(() => _hovered = false),
        child: GestureDetector(
          behavior: HitTestBehavior.opaque,
          onTap: _edit,
          child: IgnorePointer(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 120),
              curve: Curves.easeOut,
              padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 1),
              decoration: BoxDecoration(
                color: _hovered
                    ? cs.primary.withValues(alpha: 0.10)
                    : AppColors.transparent,
                borderRadius: BorderRadius.circular(6),
              ),
              child: (widget.visible || hasOverride)
                  ? MedalWidget(
                      medalName: name,
                      level: level,
                      backgroundColor: bg,
                      nameColor: widget.nameColor ?? AppColors.white,
                    )
                  : const SizedBox(width: 64, height: 16),
            ),
          ),
        ),
      ),
    );
  }
}

/// 粉丝牌编辑弹层（牌子名 + 等级 + 配色）。
class _DemoMedalDialog extends StatefulWidget {
  const _DemoMedalDialog({
    required this.name,
    required this.level,
    required this.colorIndex,
    required this.canReset,
  });

  final String name;
  final int level;
  final int colorIndex;
  final bool canReset;

  @override
  State<_DemoMedalDialog> createState() => _DemoMedalDialogState();
}

class _DemoMedalDialogState extends State<_DemoMedalDialog> {
  late final TextEditingController _nameCtrl =
      TextEditingController(text: widget.name);
  late final TextEditingController _levelCtrl =
      TextEditingController(text: '${widget.level}');
  late int _colorIndex = widget.colorIndex;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _levelCtrl.dispose();
    super.dispose();
  }

  Future<void> _apply() async {
    final level = int.tryParse(_levelCtrl.text.trim());
    if (level == null || level < 0) {
      showToast(context, '请输入非负整数等级');
      return;
    }
    final name = _nameCtrl.text.trim();
    if (name.isEmpty) {
      showToast(context, '牌子名不能为空');
      return;
    }
    await DemoOverrides.set('space.medal.name', name);
    await DemoOverrides.set('space.medal.level', level);
    await DemoOverrides.set('space.medal.color', _colorIndex);
    if (mounted) Navigator.pop(context);
  }

  Future<void> _reset() async {
    await DemoOverrides.clear('space.medal.name');
    await DemoOverrides.clear('space.medal.level');
    await DemoOverrides.clear('space.medal.color');
    if (mounted) Navigator.pop(context);
  }

  @override
  Widget build(BuildContext context) {
    return AppAlertDialog(
      title: const Text('编辑粉丝牌'),
      content: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          AppTextField(
            controller: _nameCtrl,
            autofocus: true,
            label: '牌子名',
          ),
          const SizedBox(height: 10),
          AppTextField(
            controller: _levelCtrl,
            keyboardType: TextInputType.number,
            inputFormatters: [FilteringTextInputFormatter.digitsOnly],
            label: '等级',
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 6,
            runSpacing: 6,
            children: [
              for (final (idx, label) in _kMedalColorOptions)
                AppChoiceChip(
                  label: Text(label,
                      style: const TextStyle(fontSize: AppFontSizes.bodySmall)),
                  selected: _colorIndex == idx,
                  onSelected: (_) => setState(() => _colorIndex = idx),
                ),
            ],
          ),
        ],
      ),
      actions: [
        if (widget.canReset)
          MiuixTextButton('恢复默认', onPressed: _reset),
        MiuixTextButton('取消', onPressed: () => Navigator.pop(context)),
        AppPrimaryButton(onPressed: _apply, child: const Text('确定')),
      ],
    );
  }
}

/// 额外统计项（如「我的」页在粉丝右侧追加的硬币数量）。
class UserInfoStat {
  const UserInfoStat({
    required this.overrideKey,
    required this.title,
    required this.label,
    required this.count,
    required this.icon,
    this.onTap,
  });

  /// 演示模式覆盖键（如 `profile.coins`）。
  final String overrideKey;

  /// 演示编辑弹层标题（如「硬币数」）。
  final String title;

  /// 统计项标签（如「硬币」）。
  final String label;

  /// 真实数值（无覆盖时展示）。
  final int? count;

  /// 统计项图标（B 站官方图标美术）。
  final IconData icon;

  final VoidCallback? onTap;
}

/// 用户信息卡片（用户空间与「我的」页共用）。
///
/// 布局与样式对齐用户空间页用户卡：头像、昵称 + 会员标 + 等级标 + 粉丝牌、
/// 等级经验进度条、官方认证、签名、UID/空间标签、「我关注的人也在关注」、
/// 封禁提示、关注/粉丝/获赞统计行；可注入额外统计项（如「我的」页硬币）
/// 与关系操作按钮（他人空间）。
class UserInfoCard extends StatefulWidget {
  const UserInfoCard({
    super.key,
    required this.mid,
    required this.card,
    this.cardInfo,
    this.silence,
    this.isOwner = false,
    this.relationActions,
    this.extraStatsAfterFans = const [],
    this.onTap,
    this.framed = false,
    this.onOpenSpace,
  });

  final int mid;

  /// 用户卡片数据；为 null 时展示加载骨架（演示模式他人空间）。
  final MemberCard? card;

  /// 详细卡片数据（经验进度条 / 获赞兜底）。
  final MemberCardInfoData? cardInfo;

  final int? silence;

  /// 是否本人（本人隐藏关系操作按钮，并开放演示编辑）。
  final bool isOwner;

  /// 关系操作按钮（私信 / 关注，仅他人空间传入）。
  final Widget? relationActions;

  /// 粉丝与获赞之间追加的额外统计项（如「我的」页硬币）。
  final List<UserInfoStat> extraStatsAfterFans;

  /// 整卡点击回调（「我的」页点击进入自己的空间）。
  final VoidCallback? onTap;

  /// 是否以「我的」页主卡形态渲染（白卡底 + 粉色渐变装饰 + 自适应经验条/统计行）。
  ///
  /// 默认 false，保持用户空间页原有渲染不变。
  final bool framed;

  /// 「个人空间」胶囊按钮回调（仅 [framed] 为 true 时渲染）。
  final VoidCallback? onOpenSpace;

  @override
  State<UserInfoCard> createState() => _UserInfoCardState();
}

class _UserInfoCardState extends State<UserInfoCard> {
  @override
  void initState() {
    super.initState();
    Pref.demoModeNotifier.addListener(_onChanged);
    DemoOverrides.revision.addListener(_onChanged);
  }

  @override
  void dispose() {
    Pref.demoModeNotifier.removeListener(_onChanged);
    DemoOverrides.revision.removeListener(_onChanged);
    super.dispose();
  }

  void _onChanged() {
    if (mounted) setState(() {});
  }

  void _copyToClipboard(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(context, tip);
  }

  /// 用户空间头像（78×78 圆形）。
  ///
  /// 裁切改用显式 [ClipOval]：不再依赖 `Container` 的装饰裁切（圆形装饰 +
  /// `Clip.antiAlias` 会把头像边缘裁成八边形观感）。外圈描边与投影画在
  /// 图像之外（2px 内距），不覆盖头像像素。真实头像可点击，复用评论/
  /// 动态/专栏同款 [showImageGallery] 查看原图（缩略图秒显）。
  Widget _buildAvatar(
    BuildContext context,
    MemberCard? card,
    bool isOwner,
    TeakColorScheme cs,
  ) {
    final hasFace = card?.face?.isNotEmpty ?? false;
    final canPreview = !Pref.demoMode && hasFace;
    final Widget image;
    if (Pref.demoMode) {
      image = isOwner
          ? Center(child: AppIcon(AppIcons.profile(), size: 40))
          : const SkeletonBox();
    } else if (hasFace) {
      image = CachedNetworkImage(
        imageUrl: ImageUtils.thumbnailUrl(card!.face, type: 'avatar'),
        fit: BoxFit.cover,
        memCacheWidth: ImageUtils.decodeClamp(78, context, max: 256),
        memCacheHeight: ImageUtils.decodeClamp(78, context, max: 256),
        placeholder: (_, _) => const SkeletonBox(),
        errorBuilder: (_, _, _) => AppIcon(AppIcons.profile(), size: 40),
      );
    } else {
      image = card == null
          ? const SkeletonBox()
          : AppIcon(AppIcons.profile(), size: 40);
    }
    return MouseRegion(
      cursor: canPreview ? SystemMouseCursors.click : SystemMouseCursors.basic,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: canPreview
            ? () {
                final face = card!.face!;
                showImageGallery(
                  context,
                  imageUrls: [face],
                  thumbnailUrls: [
                    ImageUtils.thumbnailUrl(face, type: 'avatar'),
                  ],
                );
              }
            : null,
        child: DecoratedBox(
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            border: Border.all(color: cs.surface, width: 2),
            boxShadow: [
              BoxShadow(
                color: AppColors.black.withValues(alpha: 0.15),
                blurRadius: 6,
                offset: const Offset(0, 2),
              ),
            ],
          ),
          // 描边/投影与图像之间留 2px：圆形裁切只作用于图像本身，
          // 外圈装饰不压头像像素。
          child: Padding(
            padding: const EdgeInsets.all(2),
            child: SizedBox(
              width: 74,
              height: 74,
              child: ClipOval(child: image),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildOverlappingAvatars(
    BuildContext context,
    List<MemberFollowedUpperItem> items,
  ) {
    return SizedBox(
      height: 22,
      width: (items.length * 15.0 + 7.0),
      child: Stack(
        children: [
          for (int i = 0; i < items.length; i++)
            Positioned(
              left: i * 15.0,
              child: Container(
                width: 22,
                height: 22,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(color: AppColors.white, width: 1.5),
                ),
                clipBehavior: Clip.antiAlias,
                child: (items[i].face?.isNotEmpty ?? false)
                    ? CachedNetworkImage(
                        imageUrl: ImageUtils.thumbnailUrl(items[i].face,
                            type: 'avatar'),
                        fit: BoxFit.cover,
                        memCacheWidth:
                            ImageUtils.decodeClamp(22, context, max: 256),
                        memCacheHeight:
                            ImageUtils.decodeClamp(22, context, max: 256),
                        errorBuilder: (_, _, _) =>
                            const ColoredBox(color: AppColors.grey),
                      )
                    : const ColoredBox(color: AppColors.grey),
              ),
            ),
        ],
      ),
    );
  }

  /// 演示模式：本人统计项接入即时编辑（他人空间保持原样）。
  Widget _statWithDemoEdit(
    BuildContext context, {
    required IconData icon,
    required String overrideKey,
    required String title,
    required String label,
    required int? count,
    VoidCallback? onTap,
  }) {
    if (!widget.isOwner) {
      return _statItem(context, icon: icon, label: label, count: count, onTap: onTap);
    }
    return DemoEditableNumber(
      overrideKey: overrideKey,
      value: count,
      title: title,
      builder: (context, v) => _statItem(
        context,
        icon: icon,
        label: label,
        count: v?.toInt(),
        onTap: onTap,
      ),
    );
  }

  Widget _statItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    int? count,
    VoidCallback? onTap,
  }) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final numberStyle = tokens.ink.copyWith(fontWeight: FontWeight.bold);
    final labelStyle = TextStyle(
      fontSize: AppFontSizes.bodySmall,
      color: cs.onSurfaceVariant,
    );
    final numberText = count != null ? NumUtils.formatNum(count) : '0';
    // 官方图标边长 = 数字行高 + 底部标签行高（与两行文本总高严格相等）。
    final iconExtent = _statIconExtent(
      context,
      numberText: numberText,
      numberStyle: numberStyle,
      labelStyle: labelStyle,
    );
    Widget content = Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        AppIcon(icon, size: iconExtent, color: cs.onSurfaceVariant),
        const SizedBox(width: 6),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (count != null)
              Text(numberText, style: numberStyle)
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 2),
                child: SkeletonLine(width: 36, height: 16),
              ),
            Text(label, style: labelStyle),
          ],
        ),
      ],
    );

    if (onTap != null) {
      return MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: onTap,
        borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
          child: content,
        ),
      );
    }
    return content;
  }

  /// 统计项图标边长：数字行高 + 底部标签行高（与两行文本总高一致）。
  double _statIconExtent(
    BuildContext context, {
    required String numberText,
    required TextStyle numberStyle,
    required TextStyle labelStyle,
  }) {
    final defaultStyle = DefaultTextStyle.of(context);
    final base = defaultStyle.style;
    final scaler = MediaQuery.textScalerOf(context);
    final direction = Directionality.of(context);
    double measure(String text, TextStyle style) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: base.merge(style)),
        textDirection: direction,
        textScaler: scaler,
        maxLines: 1,
        textHeightBehavior: defaultStyle.textHeightBehavior,
      )..layout();
      final height = painter.height;
      painter.dispose();
      return height;
    }

    return measure(numberText, numberStyle) + measure('0', labelStyle);
  }

  @override
  Widget build(BuildContext context) {
    final card = widget.card;
    final cardInfo = widget.cardInfo;
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    // 演示模式：VIP 类型/等级读取覆盖值（无覆盖回退真实值）。
    final realVip = (card?.vip?.isVip ?? false)
        ? (card?.vip?.isAnnualVip ?? false ? 2 : 1)
        : 0;
    final vipOverride =
        Pref.demoMode ? DemoOverrides.choice('profile.vipType') : null;
    final isVip = (vipOverride ?? realVip) > 0;
    final vipColor = cs.primary;
    final realLevel = card?.level ?? cardInfo?.currentLevel ?? 0;
    final levelOverride =
        Pref.demoMode ? DemoOverrides.choice('profile.level') : null;
    final level = levelOverride ?? realLevel;
    final isSenior = card?.levelInfo?.isSeniorMember ?? false;
    final medal = card?.liveFansWearing?.detailV2;
    final followedUpper = card?.followingsFollowedUpper;
    final isOwner = widget.isOwner;

    if (widget.framed) {
      return _buildFramedCard(
        context,
        card: card,
        cardInfo: cardInfo,
        tokens: tokens,
        cs: cs,
        realVip: realVip,
        isVip: isVip,
        vipColor: vipColor,
        realLevel: realLevel,
        level: level,
        isSenior: isSenior,
        medal: medal,
        followedUpper: followedUpper,
        isOwner: isOwner,
      );
    }

    final content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        // 头像 + 关系操作按钮行
        Row(
          crossAxisAlignment: CrossAxisAlignment.end,
          children: [
            // 头像与认证标
            Stack(
              clipBehavior: Clip.none,
              children: [
                _buildAvatar(context, card, isOwner, cs),
                if (card?.officialVerify?.isOfficial ?? false)
                  Positioned(
                    right: 0,
                    bottom: 0,
                    child: Container(
                      padding: const EdgeInsets.all(2),
                      decoration: BoxDecoration(
                        color: cs.surface,
                        shape: BoxShape.circle,
                      ),
                      child: AppIcon(
                        AppIcons.officialBolt(),
                        size: 20,
                        color: card?.officialVerify?.type == 0
                            ? AppColors.amber600
                            : AppColors.blue600,
                      ),
                    ),
                  ),
              ],
            ),
            const Spacer(),
          ],
        ),
        const SizedBox(height: Style.md),
        // 用户昵称 + 会员标 + 等级标 + 粉丝牌
        if (card != null)
          Wrap(
            spacing: Style.sm,
            runSpacing: Style.xs,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              GestureDetector(
                onTap: () => _copyToClipboard(
                  Pref.demoMode ? kDemoDisplayName : (card.name ?? ''),
                  '昵称已复制',
                ),
                child: Text(
                  Pref.demoMode ? kDemoDisplayName : (card.name ?? '未知用户'),
                  style: tokens.ink.copyWith(
                    fontWeight: FontWeight.bold,
                    color: isVip ? vipColor : null,
                  ),
                ),
              ),
              if (Pref.demoMode && isOwner)
                DemoEditableChoice(
                  overrideKey: 'profile.vipType',
                  value: realVip,
                  options: _kVipOptions,
                  title: 'VIP 类型',
                  builder: (context, vip) {
                    final v = vip ?? realVip;
                    if (v <= 0) return const SizedBox(width: 30, height: 16);
                    return PBadge(
                      text: v == 2 ? '年度大会员' : '大会员',
                      type: PBadgeType.vip,
                    );
                  },
                )
              else if (isVip)
                PBadge(
                  text: card.vip?.labelText ??
                      (realVip == 2 ? '年度大会员' : '大会员'),
                  type: PBadgeType.vip,
                ),
              DemoEditableChoice(
                overrideKey: 'profile.level',
                value: realLevel,
                options: _kLevelOptions,
                title: '等级',
                builder: (context, lv) => LevelBadge(
                  level: lv ?? realLevel,
                  isSenior: isSenior,
                ),
              ),
              if (medal != null || (isOwner && Pref.demoMode))
                _DemoMedalEdit(
                  visible: medal != null,
                  medalName: medal?.medalName ?? '勋章',
                  level: medal?.level ?? 1,
                  backgroundColor: medal?.parsedBackgroundColor,
                  nameColor: medal?.parsedTextColor,
                ),
            ],
          )
        else
          const Row(
            children: [
              SkeletonLine(width: 130, height: 22),
              SizedBox(width: Style.sm),
              SkeletonLine(width: 44, height: 18),
            ],
          ),
        const SizedBox(height: Style.sm),
        // 等级经验进度条
        if (card != null)
          LevelExpBar(
            level: level,
            currentExp: cardInfo?.currentExp,
            nextExp: cardInfo?.nextExp,
            currentMin: cardInfo?.currentMin,
            isSenior: isSenior,
            currentExpOverrideKey: 'profile.exp',
            nextExpOverrideKey: 'profile.expNext',
          )
        else
          const Padding(
            padding: EdgeInsets.only(top: 4),
            child: SkeletonLine(width: 180, height: 8),
          ),
        // 官方认证描述
        if ((card?.officialVerify?.desc?.isNotEmpty ?? false) ||
            (card?.officialVerify?.spliceTitle?.isNotEmpty ?? false)) ...[
          const SizedBox(height: Style.sm),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: Style.sm, vertical: 3),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                AppIcon(
                  AppIcons.verifiedUser(),
                  size: 14,
                  color: AppColors.amber700,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    card?.officialVerify?.desc ??
                        card?.officialVerify?.spliceTitle ??
                        '',
                    style: TextStyle(
                      fontSize: AppFontSizes.bodySmall,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        // 用户个性签名
        if (card == null) ...[
          const SizedBox(height: Style.sm),
          const SkeletonLine(width: 220, height: 14),
        ] else if (card.sign?.isNotEmpty ?? false) ...[
          const SizedBox(height: Style.sm),
          AppSelectableText(
            card.sign!.trim(),
            style: tokens.ink.copyWith(
              color: cs.onSurface.withValues(alpha: 0.85),
              height: 1.4,
            ),
          ),
        ],
        // UID 与 空间标签
        const SizedBox(height: Style.sm),
        Wrap(
          spacing: Style.md,
          runSpacing: Style.xs,
          children: [
            if (Pref.demoMode && !isOwner)
              const SkeletonLine(width: 90, height: 12)
            else if (isOwner && Pref.demoMode)
              DemoEditableNumber(
                overrideKey: 'space.uid',
                value: widget.mid,
                title: 'UID',
                builder: (context, v) => Text(
                  'UID: ${v?.round() ?? widget.mid}',
                  style: TextStyle(
                    fontSize: AppFontSizes.bodySmall,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () =>
                    _copyToClipboard(widget.mid.toString(), 'UID 已复制'),
                child: Text(
                  'UID: ${widget.mid}',
                  style: TextStyle(
                    fontSize: AppFontSizes.bodySmall,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            if (card?.spaceTags.isNotEmpty ?? false)
              for (final tag in card!.spaceTags)
                Text(
                  tag.title ?? '',
                  style: TextStyle(
                    fontSize: AppFontSizes.bodySmall,
                    color: cs.onSurfaceVariant,
                  ),
                ),
          ],
        ),
        // “我关注的人也在关注”（演示模式：第三方内容隐藏）
        if (!Pref.demoMode &&
            followedUpper != null &&
            followedUpper.items.isNotEmpty) ...[
          const SizedBox(height: Style.sm),
          MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: () {
              showMemberRelationPage(
                context,
                type: RelationType.followings,
                vmid: widget.mid,
              );
            },
            borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: Style.sm, vertical: 4),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              ),
              child: Row(
                children: [
                  _buildOverlappingAvatars(
                    context,
                    followedUpper.items.take(3).toList(),
                  ),
                  const SizedBox(width: Style.sm),
                  Expanded(
                    child: Text(
                      '${followedUpper.items.map((e) => e.name ?? '').join('、')} 等人也关注了 TA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSizes.bodySmall,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AppIcon(AppIcons.chevronForward(),
                      size: 16, color: cs.onSurfaceVariant),
                ],
              ),
            ),
          ),
        ],
        // 封禁提示
        if (widget.silence == 1) ...[
          const SizedBox(height: Style.sm),
          Container(
            width: double.infinity,
            padding:
                const EdgeInsets.symmetric(horizontal: Style.md, vertical: Style.xs),
            decoration: BoxDecoration(
              color: AppColors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              border: Border.all(color: AppColors.red.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: [
                AppIcon(AppIcons.block(), size: 16, color: AppColors.red),
                SizedBox(width: Style.sm),
                Text('该账号当前处于封禁状态',
                    style: TextStyle(
                        color: AppColors.red,
                        fontSize: AppFontSizes.bodySmall)),
              ],
            ),
          ),
        ],
        // 统计行（关注 / 粉丝 / 额外项 / 获赞 + 关系操作）
        const SizedBox(height: Style.md),
        Row(
          children: [
            _statWithDemoEdit(
              context,
              icon: AppIcons.follow(),
              overrideKey: 'profile.following',
              title: '关注数',
              label: '关注',
              count: card?.following,
              onTap: card != null
                  ? () => showMemberRelationPage(
                        context,
                        type: RelationType.followings,
                        vmid: widget.mid,
                      )
                  : null,
            ),
            const SizedBox(width: Style.xxl),
            _statWithDemoEdit(
              context,
              icon: AppIcons.fans(),
              overrideKey: 'profile.follower',
              title: '粉丝数',
              label: '粉丝',
              count: card?.fans ?? cardInfo?.follower,
              onTap: card != null
                  ? () => showMemberRelationPage(
                        context,
                        type: RelationType.fans,
                        vmid: widget.mid,
                      )
                  : null,
            ),
            for (final stat in widget.extraStatsAfterFans) ...[
              const SizedBox(width: Style.xxl),
              _statWithDemoEdit(
                context,
                icon: stat.icon,
                overrideKey: stat.overrideKey,
                title: stat.title,
                label: stat.label,
                count: stat.count,
                onTap: stat.onTap,
              ),
            ],
            const SizedBox(width: Style.xxl),
            _statWithDemoEdit(
              context,
              icon: AppIcons.like(),
              overrideKey: 'profile.likes',
              title: '获赞数',
              label: '获赞',
              count: card?.likes?.likeNum ?? cardInfo?.likeNum,
            ),
            if (widget.relationActions != null) ...[
              const Spacer(),
              widget.relationActions!,
            ],
          ],
        ),
        const SizedBox(height: Style.md),
      ],
    );

    if (widget.onTap == null) return content;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: widget.onTap,
        child: content,
      ),
    );
  }

  // ════════════════════════════════════════════════════════════════
  // 我的页主卡形态（framed）
  // ════════════════════════════════════════════════════════════════

  /// 我的页主卡：白卡底 + 粉色渐变装饰 + 自适应「经验条 / 统计行」。
  ///
  /// 窄窗（内容宽 < MD）：经验条在上、四统计块另起一行；
  /// 宽窗（内容宽 ≥ MD，即窗口 ≥ 1280）：经验条压缩到左侧约 32%，
  /// 四个统计块并排嵌入右侧同一行（[AdaptiveInline]）。
  Widget _buildFramedCard(
    BuildContext context, {
    required MemberCard? card,
    required MemberCardInfoData? cardInfo,
    required TeakTokens tokens,
    required TeakColorScheme cs,
    required int realVip,
    required bool isVip,
    required Color vipColor,
    required int realLevel,
    required int level,
    required bool isSenior,
    required MemberFansMedalDetail? medal,
    required MemberFollowingsFollowedUpper? followedUpper,
    required bool isOwner,
  }) {
    final bool isDark = tokens.isDark;

    final Widget identity = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        if (card != null)
          Wrap(
            spacing: 6,
            runSpacing: 4,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: <Widget>[
              GestureDetector(
                onTap: () => _copyToClipboard(
                  Pref.demoMode ? kDemoDisplayName : (card.name ?? ''),
                  '昵称已复制',
                ),
                child: Text(
                  Pref.demoMode ? kDemoDisplayName : (card.name ?? '未知用户'),
                  style: tokens.ink.copyWith(
                    fontSize: AppFontSizes.headlineSmall,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                    color: isVip ? vipColor : null,
                  ),
                ),
              ),
              if (Pref.demoMode && isOwner)
                DemoEditableChoice(
                  overrideKey: 'profile.vipType',
                  value: realVip,
                  options: _kVipOptions,
                  title: 'VIP 类型',
                  builder: (BuildContext context, int? vip) {
                    final int v = vip ?? realVip;
                    if (v <= 0) return const SizedBox(width: 30, height: 16);
                    return PBadge(
                      text: v == 2 ? '年度大会员' : '大会员',
                      type: PBadgeType.vip,
                    );
                  },
                )
              else if (isVip)
                PBadge(
                  text: card.vip?.labelText ??
                      (realVip == 2 ? '年度大会员' : '大会员'),
                  type: PBadgeType.vip,
                ),
              DemoEditableChoice(
                overrideKey: 'profile.level',
                value: realLevel,
                options: _kLevelOptions,
                title: '等级',
                builder: (BuildContext context, int? lv) => LevelBadge(
                  level: lv ?? realLevel,
                  isSenior: isSenior,
                ),
              ),
              if (medal != null || (isOwner && Pref.demoMode))
                _DemoMedalEdit(
                  visible: medal != null,
                  medalName: medal?.medalName ?? '勋章',
                  level: medal?.level ?? 1,
                  backgroundColor: medal?.parsedBackgroundColor,
                  nameColor: medal?.parsedTextColor,
                ),
            ],
          )
        else
          const Row(
            children: <Widget>[
              SkeletonLine(width: 130, height: 22),
              SizedBox(width: Style.sm),
              SkeletonLine(width: 44, height: 18),
            ],
          ),
        if (card == null) ...<Widget>[
          const SizedBox(height: 6),
          const SkeletonLine(width: 220, height: 14),
        ] else if (card.sign?.isNotEmpty ?? false) ...<Widget>[
          const SizedBox(height: 6),
          AppSelectableText(
            card.sign!.trim(),
            style: tokens.ink.copyWith(
              fontSize: AppFontSizes.bodyMedium,
              color: cs.onSurface.withValues(alpha: 0.85),
              height: 1.45,
            ),
          ),
        ],
        const SizedBox(height: 6),
        Wrap(
          spacing: Style.md,
          runSpacing: Style.xs,
          children: <Widget>[
            if (Pref.demoMode && !isOwner)
              const SkeletonLine(width: 90, height: 12)
            else if (isOwner && Pref.demoMode)
              DemoEditableNumber(
                overrideKey: 'space.uid',
                value: widget.mid,
                title: 'UID',
                builder: (BuildContext context, num? v) => Text(
                  'UID: ${v?.round() ?? widget.mid}',
                  style: TextStyle(
                    fontSize: AppFontSizes.labelMedium,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              )
            else
              GestureDetector(
                onTap: () =>
                    _copyToClipboard(widget.mid.toString(), 'UID 已复制'),
                child: Text(
                  'UID: ${widget.mid}',
                  style: TextStyle(
                    fontSize: AppFontSizes.labelMedium,
                    color: cs.onSurfaceVariant,
                  ),
                ),
              ),
            if (card?.spaceTags.isNotEmpty ?? false)
              for (final MemberSpaceTag tag in card!.spaceTags)
                Text(
                  tag.title ?? '',
                  style: TextStyle(
                    fontSize: AppFontSizes.labelMedium,
                    color: cs.onSurfaceVariant,
                  ),
                ),
          ],
        ),
        if ((card?.officialVerify?.desc?.isNotEmpty ?? false) ||
            (card?.officialVerify?.spliceTitle?.isNotEmpty ?? false)) ...<Widget>[
          const SizedBox(height: Style.sm),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: Style.sm,
              vertical: 3,
            ),
            decoration: BoxDecoration(
              color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: <Widget>[
                AppIcon(
                  AppIcons.verifiedUser(),
                  size: 14,
                  color: AppColors.amber700,
                ),
                const SizedBox(width: 4),
                Flexible(
                  child: Text(
                    card?.officialVerify?.desc ??
                        card?.officialVerify?.spliceTitle ??
                        '',
                    style: TextStyle(
                      fontSize: AppFontSizes.bodySmall,
                      color: cs.onSurfaceVariant,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
        if (!Pref.demoMode &&
            followedUpper != null &&
            followedUpper.items.isNotEmpty) ...<Widget>[
          const SizedBox(height: Style.sm),
          MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: () {
              showMemberRelationPage(
                context,
                type: RelationType.followings,
                vmid: widget.mid,
              );
            },
            borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: Style.sm,
                vertical: 4,
              ),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              ),
              child: Row(
                children: <Widget>[
                  _buildOverlappingAvatars(
                    context,
                    followedUpper.items.take(3).toList(),
                  ),
                  const SizedBox(width: Style.sm),
                  Expanded(
                    child: Text(
                      '${followedUpper.items.map((e) => e.name ?? '').join('、')} 等人也关注了 TA',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: AppFontSizes.bodySmall,
                        color: cs.onSurfaceVariant,
                      ),
                    ),
                  ),
                  AppIcon(
                    AppIcons.chevronForward(),
                    size: 16,
                    color: cs.onSurfaceVariant,
                  ),
                ],
              ),
            ),
          ),
        ],
        if (widget.silence == 1) ...<Widget>[
          const SizedBox(height: Style.sm),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(
              horizontal: Style.md,
              vertical: Style.xs,
            ),
            decoration: BoxDecoration(
              color: AppColors.red.withValues(alpha: 0.15),
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              border: Border.all(color: AppColors.red.withValues(alpha: 0.3)),
            ),
            child: Row(
              children: <Widget>[
                AppIcon(AppIcons.block(), size: 16, color: AppColors.red),
                const SizedBox(width: Style.sm),
                Text(
                  '该账号当前处于封禁状态',
                  style: TextStyle(
                    color: AppColors.red,
                    fontSize: AppFontSizes.bodySmall,
                  ),
                ),
              ],
            ),
          ),
        ],
      ],
    );

    final Widget header = Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: <Widget>[
        Stack(
          clipBehavior: Clip.none,
          children: <Widget>[
            _buildAvatar(context, card, isOwner, cs),
            if (card?.officialVerify?.isOfficial ?? false)
              Positioned(
                right: 0,
                bottom: 0,
                child: Container(
                  padding: const EdgeInsets.all(2),
                  decoration: BoxDecoration(
                    color: cs.surface,
                    shape: BoxShape.circle,
                  ),
                  child: AppIcon(
                    AppIcons.officialBolt(),
                    size: 20,
                    color: card?.officialVerify?.type == 0
                        ? AppColors.amber600
                        : AppColors.blue600,
                  ),
                ),
              ),
          ],
        ),
        const SizedBox(width: Style.lg),
        Expanded(child: identity),
        if (widget.onOpenSpace != null) ...<Widget>[
          const SizedBox(width: Style.sm),
          MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: widget.onOpenSpace,
            borderRadius: BorderRadius.circular(100),
            child: Container(
              height: 32,
              padding: const EdgeInsets.symmetric(horizontal: 12),
              decoration: BoxDecoration(
                color: cs.primary.withValues(alpha: 0.08),
                borderRadius: BorderRadius.circular(100),
                border: Border.all(color: cs.primary.withValues(alpha: 0.28)),
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: <Widget>[
                  Text(
                    '个人空间',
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
          ),
        ],
      ],
    );

    final Widget metrics = AdaptiveInline(
      leading: LevelExpBar(
        level: level,
        currentExp: cardInfo?.currentExp,
        nextExp: cardInfo?.nextExp,
        currentMin: cardInfo?.currentMin,
        isSenior: isSenior,
        currentExpOverrideKey: 'profile.exp',
        nextExpOverrideKey: 'profile.expNext',
        barWidth: double.infinity,
        showLevelBadge: false,
        leadingLabel: '等级经验',
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      ),
      trailing: _buildFramedStats(context, card, cardInfo, cs),
      stackedDivider: Padding(
        padding: const EdgeInsets.only(top: 16, bottom: 4),
        child: Container(
          height: 1,
          color: cs.outlineVariant.withValues(alpha: 0.85),
        ),
      ),
      wideDivider: Container(
        width: 1,
        height: 32,
        color: cs.outlineVariant.withValues(alpha: 0.85),
      ),
    );

    return Container(
      decoration: BoxDecoration(
        color: cs.surfaceContainer,
        borderRadius: BorderRadius.circular(AppShapes.miuix.large.x),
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
          Positioned(
            right: -74,
            top: -96,
            child: IgnorePointer(
              child: Container(
                width: 200,
                height: 200,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  border: Border.all(
                    color: cs.primary.withValues(alpha: 0.07),
                    width: 34,
                  ),
                ),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: <Widget>[
                header,
                const SizedBox(height: 14),
                metrics,
              ],
            ),
          ),
        ],
      ),
    );
  }

  /// 我的页主卡统计行：四等分 + 发丝竖向分割线（宽/窄窗通用）。
  Widget _buildFramedStats(
    BuildContext context,
    MemberCard? card,
    MemberCardInfoData? cardInfo,
    TeakColorScheme cs,
  ) {
    final List<Widget> cells = <Widget>[
      _framedStatCell(
        context,
        icon: AppIcons.follow(),
        overrideKey: 'profile.following',
        title: '关注数',
        label: '关注',
        count: card?.following,
        onTap: card != null
            ? () => showMemberRelationPage(
                  context,
                  type: RelationType.followings,
                  vmid: widget.mid,
                )
            : null,
      ),
      _framedStatCell(
        context,
        icon: AppIcons.fans(),
        overrideKey: 'profile.follower',
        title: '粉丝数',
        label: '粉丝',
        count: card?.fans ?? cardInfo?.follower,
        onTap: card != null
            ? () => showMemberRelationPage(
                  context,
                  type: RelationType.fans,
                  vmid: widget.mid,
                )
            : null,
      ),
      for (final UserInfoStat stat in widget.extraStatsAfterFans)
        _framedStatCell(
          context,
          icon: stat.icon,
          overrideKey: stat.overrideKey,
          title: stat.title,
          label: stat.label,
          count: stat.count,
          onTap: stat.onTap,
        ),
      _framedStatCell(
        context,
        icon: AppIcons.like(),
        overrideKey: 'profile.likes',
        title: '获赞数',
        label: '获赞',
        count: card?.likes?.likeNum ?? cardInfo?.likeNum,
      ),
    ];

    final Widget divider = Container(
      width: 1,
      height: 22,
      color: cs.outlineVariant.withValues(alpha: 0.85),
    );

    return Row(
      children: <Widget>[
        for (int i = 0; i < cells.length; i++) ...<Widget>[
          if (i > 0) divider,
          Expanded(child: cells[i]),
        ],
      ],
    );
  }

  Widget _framedStatCell(
    BuildContext context, {
    required IconData icon,
    required String overrideKey,
    required String title,
    required String label,
    required int? count,
    VoidCallback? onTap,
  }) {
    Widget buildCell(BuildContext ctx, int? value) {
      final Widget content = Padding(
        padding: const EdgeInsets.fromLTRB(6, 10, 6, 12),
        child: Center(
          child: _framedStatItem(
            ctx,
            icon: icon,
            label: label,
            count: value,
          ),
        ),
      );
      if (onTap == null) return content;
      return MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: onTap,
        borderRadius: BorderRadius.circular(12),
        child: content,
      );
    }

    if (!widget.isOwner) return buildCell(context, count);
    return DemoEditableNumber(
      overrideKey: overrideKey,
      value: count,
      title: title,
      builder: (BuildContext ctx, num? v) => buildCell(ctx, v?.toInt()),
    );
  }

  /// 我的页主卡统计项美术（对齐设计稿 v5）：
  /// 图标固定 20dp、与两行文本垂直居中；数字 17sp 粗体（行高 1.15），
  /// 标签 11sp（行高 1.3，上间距 1dp）；图标与文本间距 8dp。
  Widget _framedStatItem(
    BuildContext context, {
    required IconData icon,
    required String label,
    int? count,
  }) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    final numberStyle = tokens.ink.copyWith(
      fontSize: AppFontSizes.titleLarge,
      fontWeight: FontWeight.w700,
      height: 1.15,
      color: cs.onSurface,
    );
    final labelStyle = TextStyle(
      fontSize: AppFontSizes.labelMedium,
      height: 1.3,
      color: cs.onSurfaceVariant,
    );
    final numberText = count != null ? NumUtils.formatNum(count) : '0';
    return Row(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.center,
      children: <Widget>[
        AppIcon(icon, size: 20, color: cs.onSurfaceVariant),
        const SizedBox(width: 8),
        Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: <Widget>[
            if (count != null)
              Text(numberText, style: numberStyle)
            else
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 2),
                child: SkeletonLine(width: 36, height: 16),
              ),
            const SizedBox(height: 1),
            Text(label, style: labelStyle),
          ],
        ),
      ],
    );
  }
}
