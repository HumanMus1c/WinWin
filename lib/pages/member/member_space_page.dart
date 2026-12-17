import 'dart:async';

import 'dart:math' as math;

import 'package:cached_network_image_ce/cached_network_image.dart';
import 'package:flutter/gestures.dart'
    show GestureBinding, PointerScrollEvent, PointerSignalEvent;
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';

import 'package:winwin/common/widgets/app_chip.dart';
import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/app_sliver_header.dart';
import 'package:winwin/ui/components/app_selectable_text.dart';
import 'package:winwin/ui/components/app_tab_view.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_data_colors.dart';
import 'package:winwin/theme/app_shapes.dart';
import 'package:winwin/common/skeleton/skeleton.dart';
import 'package:winwin/common/skeleton/video_card_h.dart';
import 'package:winwin/common/skeleton/video_card_v.dart';
import 'package:winwin/common/widgets/dyn/dyn_action_bar.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/level_badge.dart';
import 'package:winwin/common/widgets/medal_widget.dart';
import 'package:winwin/common/widgets/app_top_bar_surface.dart';
import 'package:winwin/common/widgets/miuix_frosted_surface.dart';
import 'package:winwin/common/widgets/miuix_popup_menu.dart';
import 'package:winwin/common/widgets/p_badge.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/video_card/video_card_adapter.dart';
import 'package:winwin/common/widgets/video_card/video_card_v.dart';
import 'package:winwin/common/widgets/demo_editable.dart';
import 'package:winwin/common/widgets/follow_cancel_menu.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/demo/demo_overrides.dart';
import 'package:winwin/core/event/event_bus.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/shell/global_back_button.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/dyn.dart';
import 'package:winwin/http/fav.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/member.dart';
import 'package:winwin/models/fav/fav_models.dart';
import 'package:winwin/common/widgets/image/image_gallery_viewer.dart';
import 'package:winwin/utils/image_utils.dart';
import 'package:winwin/pages/article/article_page.dart';
import 'package:winwin/pages/bangumi/bangumi_detail_page.dart';
import 'package:winwin/pages/dynamics/detail_page.dart';
import 'package:winwin/pages/fav/fav_page.dart';
import 'package:winwin/pages/live/live_room_page.dart';
import 'package:winwin/pages/member/season_series_detail_page.dart';
import 'package:winwin/pages/relation/member_relation_page.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/pages/video/detail_page.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/date_utils.dart';
import 'package:winwin/utils/grid.dart';
import 'package:winwin/utils/num_utils.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';
import 'package:winwin/theme/app_typography.dart';

/// 动态类型筛选枚举。
enum _DynFilterType {
  all('全部'),
  video('视频'),
  drawArticle('图文与专栏'),
  forward('转发');

  final String label;
  const _DynFilterType(this.label);
}

/// 空间板块类型枚举。
enum _SpaceTabType {
  video('投稿'),
  seasons('合集'),
  dynamics('动态'),
  fav('收藏'),
  bangumi('追番'),
  liked('点赞'),
  about('详细资料');

  final String label;
  const _SpaceTabType(this.label);
}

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
    final cs = AppThemeHost.of(context).colors;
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
                  label: Text(label, style: const TextStyle(fontSize: AppFontSizes.bodySmall)),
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

/// 用户空间页（对齐 PiliPlus 与 BiliPai 全面设计规范）。
///
/// 包含：
/// - 沉浸式顶部背景横幅（双通道与自动协议补全）。
/// - 完备的用户信息头部（头像+挂件+官方认证标、大会员高亮与徽标、Lv0~Lv6与硬核等级徽标、详细经验进度条、粉丝牌、我关注的人也在关注、签名、UID与空间标签、封禁提示）。
/// - 交互操作：关注/取关/互关状态切换、私信入口、分享与更多菜单。
/// - 关系统计入口：关注数、粉丝数、获赞数（点击直达关系列表）。
/// - 动态板块标签栏（TabBar）：根据公开状态自适应呈现（未公开隐私板块自动隐藏）。
class MemberSpacePage extends StatefulWidget {
  const MemberSpacePage({super.key, required this.mid});

  final int mid;

  @override
  State<MemberSpacePage> createState() => _MemberSpacePageState();
}

class _MemberSpacePageState extends State<MemberSpacePage>
    with TickerProviderStateMixin {
  late AppTabController _tabController;
  final ScrollController _scrollController = AppScrollController();

  /// 当前 Tab（单滚动视图下只拼装该 Tab 的内容 slivers）。
  _SpaceTabType? _activeTab;

  /// 卡片顶栏是否已吸顶（仅用于滚动滞回与诊断日志，不再驱动顶栏材质）。
  bool _headerCollapsed = false;

  /// 用户卡测量锚点：吸顶偏移 = 封面折叠量 + 用户卡高度。
  final GlobalKey _userCardKey = GlobalKey();

  /// 吸顶状态下的信息流横向位移（0 = 当前页；±视口宽 = 相邻页占满）。
  late final AnimationController _feedShiftCtrl = AnimationController.unbounded(
    vsync: this,
    value: 0,
  );

  /// 跟手翻页是否已激活（仅 TAB 条吸顶后允许）。
  bool _swipeActive = false;

  /// 当前手势的目标 Tab。
  _SpaceTabType? _swipeTarget;

  /// 手势方向：+1 = 向左拖（切下一个 Tab），-1 = 向右拖（切上一个）。
  int _swipeSign = 0;

  /// 拖拽期间承载目标 Tab 信息流的临时控制器。
  ScrollController? _swipeFeedController;

  /// 手势开始时的视口宽度与吸顶偏移。
  double _swipeViewportWidth = 0;
  double _swipePinOffset = 0;

  /// 本次手势累计的横向位移。
  double _swipeDx = 0;

  /// 内容不足时的兜底滚动长度：保证 `maxScrollExtent ≥ 吸顶偏移`，
  /// 让「内容很少的 Tab」也能把 TAB 条撑到顶栏（吸顶翻页的前提）。
  double _fillerExtent = 0;
  bool _fillerUpdateScheduled = false;

  /// 所有 Tab 共享的最大滚动距离（各 Tab 实测自然滚动距离取最大值）。
  ///
  /// 各 Tab 内容长度不同，短内容 Tab 直接沿用当前滚动位置会被夹回，
  /// 表现为切页时页面上下跳动。这里把各 Tab 的滚动距离统一到同一最大值
  /// （不足的用卡片内兜底空白补齐），切页时整体高度与位置都保持不变。
  double _unifiedMaxScrollExtent = 0;

  /// 切页后要维持的**整体滚动高度**（无论是否吸顶）。
  ///
  /// 新 Tab 内容的首帧可能还没有足够长度（max=0），此时任何 clamp 都会把
  /// 位置压到 0；因此这里保留目标值并逐帧重试，直到内容（含兜底空白）撑够。
  double? _keepHeightTarget;
  int _keepHeightRetries = 0;

  void _applyKeepHeight() {
    final target = _keepHeightTarget;
    if (target == null || !mounted) return;
    final p = _scrollPosition;
    if (p == null || !p.hasContentDimensions) return;
    final want = target.clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((p.pixels - want).abs() >= 0.5) {
      _scrollController.jumpTo(want);
    }
    if (p.maxScrollExtent >= target - 0.5) {
      _keepHeightTarget = null;
      return;
    }
    if (++_keepHeightRetries > 10) {
      _keepHeightTarget = null;
      return;
    }
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyKeepHeight());
  }

  /// 下一帧按实测内容长度重算兜底空白（一次性调度，避免每帧重复）。
  ///
  /// 兜底目标不是「刚好够吸顶」，而是把当前 Tab 的滚动距离补齐到
  /// [_unifiedMaxScrollExtent]：这样任何 Tab 的 `maxScrollExtent` 都相同，
  /// 切换时当前滚动位置永远有效，不会因短内容被夹回而上下跳动。
  void _scheduleFillerUpdate() {
    if (_fillerUpdateScheduled) return;
    _fillerUpdateScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _fillerUpdateScheduled = false;
      if (!mounted) return;
      final p = _scrollPosition;
      if (p == null || !p.hasContentDimensions) return;
      final viewport = p.viewportDimension;
      if (viewport <= 0) return;
      // 去掉当前兜底后的「自然滚动距离」（内容总长 − 视口；短内容可为负）。
      final naturalMax = p.maxScrollExtent - _fillerExtent;
      // 统一滚动距离：各 Tab 取最大，且至少能吸顶 + 一屏 + 余量。
      final floor = _pinOffset + 160;
      final unified = math.max(
        math.max(_unifiedMaxScrollExtent, naturalMax),
        floor,
      );
      if ((unified - _unifiedMaxScrollExtent).abs() > 0.5) {
        _unifiedMaxScrollExtent = unified;
      }
      final needed = (unified - naturalMax).clamp(0.0, double.infinity);
      // 切页续高目标未落定时，兜底至少要容纳它，避免目标被夹。
      final keep = _keepHeightTarget;
      final keepNeeded =
          keep == null ? 0.0 : (keep - naturalMax).clamp(0.0, double.infinity);
      final target = math.max(needed, keepNeeded);
      if ((target - _fillerExtent).abs() > 0.5) {
        setState(() => _fillerExtent = target);
        // 兜底长度改变可用滚动范围：若切页后高度尚未落到位，补长后重试。
        if (_keepHeightTarget != null) {
          WidgetsBinding.instance.addPostFrameCallback((_) => _applyKeepHeight());
        }
      }
    });
  }

  /// 滚动位置变化：判定卡片顶栏是否吸顶（仅用于滞回与诊断日志）。
  ///
  /// 用「吸顶偏移」做**滞回**判定（收起阈值 < 展开阈值 8px）：切页/内容变化
  /// 造成的瞬时度量抖动不会把已经吸顶的标签条弹回原位。
  void _onScroll() {
    final p = _scrollPosition;
    if (p == null || !p.hasContentDimensions) return;
    final pin = _pinOffset;
    final collapsed = _headerCollapsed
        ? p.pixels >= pin - 8
        : p.pixels >= pin - 0.5;
    if (collapsed == _headerCollapsed || !mounted) return;
    _headerCollapsed = collapsed;
    AppLogger.w(
      'SpaceSwipe',
      'collapse=$collapsed px=${p.pixels.toStringAsFixed(1)} '
      'pin=${pin.toStringAsFixed(1)}',
    );
  }

  /// Tab 切换：**始终保持当前整体纵向滚动高度**（无论是否吸顶）。
  ///
  /// 切页只替换信息流内容，视图整体定位不变；各 Tab 的滚动距离已由
  /// [_unifiedMaxScrollExtent] 统一，当前位置在目标 Tab 中同样有效。
  /// 目标首帧长度未知时，先把兜底拉到「当前偏移 + 一屏」，再由
  /// [_applyKeepHeight] 逐帧重试落到目标高度，避免先夹回再回弹的跳动。
  void _onTabControllerChanged() {
    if (_isDisposed || !mounted) return;
    final tabs = _availableTabs;
    if (tabs.isEmpty) return;
    final scrollPosition = _scrollPosition;
    final oldOffset = scrollPosition?.pixels ?? 0.0;
    final next = tabs[_tabController.index.clamp(0, tabs.length - 1)];
    if (next == _activeTab) return;
    final viewport = scrollPosition?.viewportDimension ?? 0.0;
    setState(() {
      _activeTab = next;
      // 目标 Tab 首帧内容长度未知：兜底至少容纳当前偏移（自然滚动距离
      // 最坏为 −一屏），保证切换首帧不会被短内容夹回。
      final guard = oldOffset + viewport;
      if (guard > _fillerExtent) _fillerExtent = guard;
    });
    AppLogger.w(
      'SpaceSwipe',
      'switch keep px=${oldOffset.toStringAsFixed(1)} '
      'pin=${_pinOffset.toStringAsFixed(1)} '
      'unified=${_unifiedMaxScrollExtent.toStringAsFixed(1)}',
    );
    _keepHeightTarget = oldOffset;
    _keepHeightRetries = 0;
    WidgetsBinding.instance.addPostFrameCallback((_) => _applyKeepHeight());
  }

  /// 吸顶偏移：滚动超过它，卡片顶栏（TAB 条）贴合页面顶栏、信息流开始上滑。
  ///
  /// 卡片与用户卡之间保留 [_cardGap] 的页面间距，故吸顶偏移需计入该间距。
  double get _pinOffset {
    if (!mounted) return 0;
    final maxCover = _expandedCoverHeight(context);
    final liveCover =
        _coverHeight + _expandCtrl.value * (maxCover - _coverHeight);
    return (liveCover - _topBarHeight) + _userCardHeight + _cardGap;
  }

  /// 用户卡高度实测缓存。
  ///
  /// 不能在 build/布局期读 `_userCardKey.currentContext.size`：该读法会抛
  /// `Cannot get size during build`（Debug 断言），所抛错误的 ErrorWidget
  /// 会顶替 TAB 条/吸顶浮层所在子树——即“进入用户空间瞬间整页白蒙版”。
  double _userCardHeight = 0;
  bool _userCardMeasureScheduled = false;

  void _scheduleUserCardMeasure() {
    if (_userCardMeasureScheduled) return;
    _userCardMeasureScheduled = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _userCardMeasureScheduled = false;
      if (!mounted) return;
      final size = _userCardKey.currentContext?.size;
      if (size == null) return;
      if ((size.height - _userCardHeight).abs() <= 0.5) return;
      _userCardHeight = size.height;
      // 吸顶阈值随卡片高度变化：重算临时兜底长度。
      _scheduleFillerUpdate();
    });
  }

  /// 当前唯一有效的滚动位置。
  ///
  /// Loading→Success 换树/滚动视图重建的瞬间，同一个控制器可能短暂同时
  /// 挂着新旧两个位置（或 0 个）。此时 `_scrollController.position` 内部的
  /// `_positions.single` 会抛错；而吸顶 TAB 的 builder 在**布局期**读取该值，
  /// 布局期抛错会让 Flutter 用 `ErrorWidget` 顶替该子树——Release 下即整页
  /// #C0C0C0 半透明“白蒙版/闪一下”。所有滚动位置读取统一走本 getter。
  ScrollPosition? get _scrollPosition {
    final positions = _scrollController.positions;
    return positions.length == 1 ? positions.first : null;
  }

  /// 是否已吸顶（卡片顶栏到达吸附线）：翻页手势只在此后生效。
  ///
  /// 不要求 TAB 胶囊完全并入顶栏行：吸顶翻页只依赖卡片已固定；且提交后的
  /// 落点恰在 `_pinOffset`，若再等 60px 才允许滑动会出现「只能滑一次」。
  bool get _isPinned {
    final p = _scrollPosition;
    return p != null && p.pixels >= _pinOffset - 0.5;
  }

  /// 卡片顶栏 TAB → 页面顶栏行的吸顶进度（0 = 仍在卡片顶栏，1 = 已到顶栏行）。
  ///
  /// 滚动距离 1:1 映射到 [_tabMergeRise]（胶囊顶部从 64 连续上移到 4），
  /// 未到吸附线前保持原位，不提前吸附、不做淡入淡出。
  double _tabMergeProgress() {
    if (!mounted) return 0;
    final p = _scrollPosition;
    if (p == null || !p.hasContentDimensions) return 0;
    return ((p.pixels - _pinOffset) / _tabMergeRise).clamp(0.0, 1.0);
  }

  void _onSwipeStart(DragStartDetails details) {
    // 仅在 TAB 条吸顶后启用（未吸顶阶段保持原有滚动/折叠路径不动）。
    AppLogger.w(
      'SpaceSwipe',
      'dragStart pinned=$_isPinned '
      'px=${_scrollPosition?.pixels.toStringAsFixed(1) ?? '-'}',
    );
    if (!_isPinned) return;
    _swipeDx = 0;
    _swipeSign = 0;
    _swipeActive = false;
    _swipeViewportWidth = MediaQuery.sizeOf(context).width;
    _feedShiftCtrl.value = 0;
  }

  void _onSwipeUpdate(DragUpdateDetails details) {
    if (!_isPinned) return;
    _swipeDx += details.delta.dx;
    if (!_swipeActive) {
      if (_swipeDx.abs() < 12) return;
      final dir = _swipeDx < 0 ? 1 : -1;
      final tabs = _availableTabs;
      final targetIndex = _tabController.index + dir;
      if (targetIndex < 0 || targetIndex >= tabs.length) return;
      _swipePinOffset = _pinOffset;
      AppLogger.w(
        'SpaceSwipe',
        'activate pin=${_swipePinOffset.toStringAsFixed(1)} '
        'px=${_scrollPosition?.pixels.toStringAsFixed(1) ?? '-'}',
      );
      _swipeSign = dir;
      _swipeTarget = tabs[targetIndex];
      // 预览层采用**当前页的页内偏移**：各 Tab 滚动距离已统一，提交后整体
      // 滚动高度保持不变，视觉连续且不会把 TAB 条拉离吸顶位置。
      final currentOwn = (_scrollPosition?.pixels ?? 0.0) - _swipePinOffset;
      final feedOwn = currentOwn.clamp(0.0, double.infinity);
      final controller = AppScrollController(initialScrollOffset: feedOwn);
      _swipeFeedController = controller;
      _swipeActive = true;
      setState(() {});
      // 目标页内容首帧后再收敛一次边界（内容长度可能短于记忆偏移）。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted || !identical(_swipeFeedController, controller)) return;
        if (!controller.hasClients) return;
        final p = controller.position;
        if (!p.hasContentDimensions) return;
        controller.jumpTo(
          p.pixels.clamp(p.minScrollExtent, p.maxScrollExtent),
        );
      });
    }
    // 位移跟随手指：向右拖为正值；只允许朝目标方向拖动。
    final limit = _swipeViewportWidth;
    final shift = _swipeSign > 0
        ? _swipeDx.clamp(-limit, 0.0)
        : _swipeDx.clamp(0.0, limit);
    _feedShiftCtrl.value = shift;
  }

  /// 松手：位移 ≥ 25% 视口或速度足够则提交切页，否则回弹。
  void _onSwipeEnd(DragEndDetails details) {
    AppLogger.w(
      'SpaceSwipe',
      'dragEnd active=$_swipeActive dx=${_swipeDx.toStringAsFixed(1)} '
      'shift=${_feedShiftCtrl.value.toStringAsFixed(1)}',
    );
    if (!_swipeActive) {
      _swipeDx = 0;
      return;
    }
    final width = _swipeViewportWidth;
    final shift = _feedShiftCtrl.value.abs();
    final velocity = details.primaryVelocity ?? 0;
    final commit = shift >= width * 0.25 || velocity.abs() >= 450;
    final target = commit ? -_swipeSign * width : 0.0;
    _swipeDx = 0;
    _feedShiftCtrl
        .animateTo(
          target,
          duration: const Duration(milliseconds: 200),
          curve: Curves.easeOutCubic,
        )
        .whenComplete(() {
          if (!mounted) return;
          if (commit && _swipeSign != 0 && _swipeTarget != null) {
            _commitSwipe();
          } else {
            _cancelSwipe();
          }
        });
  }

  void _commitSwipe() {
    final target = _swipeTarget!;
    final controller = _swipeFeedController;
    // 覆盖层 controller 的偏移已经是「页内偏移」（不含头部），直接使用。
    final targetOffset = controller != null && controller.hasClients
        ? controller.offset.clamp(0.0, double.infinity)
        : 0.0;
    _swipeTarget = null;
    _swipeFeedController = null;
    _swipeActive = false;
    _swipeSign = 0;
    _swipeDx = 0;
    // 覆盖层在本帧末移除后，再释放临时 controller。
    if (controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    }
    // 提交瞬间先抬高兜底长度：目标 Tab 首帧内容长度未知，兜底至少要容纳
    // 落点（自然滚动距离最坏为 −一屏），避免位置被夹回、TAB 条回落。
    final aim = _swipePinOffset + targetOffset;
    final scrollPosition = _scrollPosition;
    if (scrollPosition != null) {
      final guard = aim + scrollPosition.viewportDimension;
      if (guard > _fillerExtent) _fillerExtent = guard;
    }
    final tabs = _availableTabs;
    final index = tabs.indexOf(target);
    // 先切内容，再把主滚动位置落到目标页偏移（同一帧内完成，视觉连续）。
    _tabController.animateTo(index);
    if (scrollPosition != null) {
      _scrollController.jumpTo(
        aim.clamp(
          scrollPosition.minScrollExtent,
          scrollPosition.hasContentDimensions
              ? scrollPosition.maxScrollExtent
              : double.infinity,
        ),
      );
    }
    _feedShiftCtrl.value = 0;
    setState(() {});
    // 保持整体滚动高度（逐帧重试，直到新内容撑出足够范围）。
    _keepHeightTarget = aim;
    _keepHeightRetries = 0;
    AppLogger.w(
      'SpaceSwipe',
      'commit pin=${_swipePinOffset.toStringAsFixed(1)} '
      'own=${targetOffset.toStringAsFixed(1)} '
      'aim=${_keepHeightTarget!.toStringAsFixed(1)} '
      'filler=${_fillerExtent.toStringAsFixed(1)}',
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _applyKeepHeight();
      if (!mounted) return;
      final p = _scrollPosition;
      if (p == null || !p.hasContentDimensions) return;
      AppLogger.w(
        'SpaceSwipe',
        'settle px=${p.pixels.toStringAsFixed(1)} '
        'max=${p.maxScrollExtent.toStringAsFixed(1)} '
        'collapsed=$_headerCollapsed',
      );
    });
  }

  void _cancelSwipe() {
    _swipeTarget = null;
    _swipeActive = false;
    _swipeDx = 0;
    _swipeSign = 0;
    final controller = _swipeFeedController;
    _swipeFeedController = null;
    if (controller != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) => controller.dispose());
    }
    _feedShiftCtrl.value = 0;
    if (mounted) setState(() {});
  }


  /// 顶栏（返回/分享/更多）高度，= `SliverAppBar` 默认 `toolbarHeight`。
  static const double _topBarHeight = 56;

  /// 头图（封面）初始容器高度。
  static const double _coverHeight = 330;

  /// 页面内容（用户卡 / 信息流卡片）的左右外部边距。
  ///
  /// 取「顶栏悬浮按钮距屏幕边 8 + 按钮宽 42 + 同距 8」= 58：按钮到屏幕
  /// 边缘、按钮到卡片边缘的间距保持一致；用户卡与信息流卡片共用同一
  /// 外部边距，共享一条内容对齐轴（按钮投影会自然叠到卡片边缘上）。
  static const double _pageSideMargin = 58;

  /// 信息流卡片：用户卡与卡片顶部之间的页面间距。
  static const double _cardGap = Style.safeSpace;

  /// 信息流卡片：卡片圆角（= AppShapes.miuix.small，12）。
  static final double _cardRadius = AppShapes.miuix.small.x;

  /// 信息流卡片：卡片顶栏高度 = 上 8 + AppTabBar 42 + 下 8。
  static const double _cardTabExtent = 58;

  /// 页面顶栏行内 TAB 胶囊的顶部位置（与返回/分享/更多按钮同带）。
  static const double _tabTopInTopBar = 4;

  /// 卡片顶栏 TAB 顶部（顶栏底 56 + 内距 8）到顶栏行顶部（4）的距离。
  static const double _tabMergeRise =
      _topBarHeight + Style.sm - _tabTopInTopBar;

  /// 卡片内 TAB 与页面级浮层的交接进度。
  ///
  /// 胶囊顶部随滚动上移到顶栏底（y = [_topBarHeight]）之前，整颗胶囊仍在
  /// `SliverPersistentHeader` 的命中区内，由卡片内实例负责点击；越过该点后
  /// 卡片内实例只剩绘制（pinned 命中区固定在卡片顶栏），改由页面级浮层
  /// 接管——两处位置公式完全一致，交接时视觉零跳变。
  static const double _tabDockHandoff =
      1 - (_topBarHeight - _tabTopInTopBar) / _tabMergeRise;

  /// 信息流卡片：卡片内底部留白（内容末尾与卡片底边）。
  static const double _cardBottomPad = Style.safeSpace;

  /// 头图展开进度：`0` = 初始尺寸，`1` = 全尺寸。仅由"页面最顶端 + 悬停头图"
  /// 时的一次性滚轮展开 / 收回驱动（**不分档**）。
  double _expandTarget = 0;

  /// 头图展开 / 收回动画（一次性到位）。
  late final AnimationController _expandCtrl;

  /// 指针是否悬停在头图上——**只有悬停时滚轮才用于展开**，避免误触（防误触口径）。
  bool _headerHovered = false;

  /// 头图来源诊断日志去重签名（来源 + URL）；仅在选用结果变化时落一次日志。
  String? _headerSourceSignature;

  /// 数字藏品头图（多张时）横向轮播当前页；用于页码条与标题角标。
  int _collectionPage = 0;

  /// 数字藏品头图横向轮播控制器（懒创建，仅多张藏品时使用）。
  PageController? _collectionPageCtrl;

  final List<AppTabController> _pendingDisposeControllers = [];
  bool _isDisposed = false;

  LoadingState<MemberSpaceData> _spaceState = LoadingState.loading();

  MemberCardInfoData? _cardInfo;
  MemberImages? _extraTopPhoto;
  SpaceNavNumData? _navNum;

  // 投稿视频列表数据与排序
  final List<MemberVideoItem> _videos = [];
  bool _loadingVideos = false;
  bool _videoEnd = false;
  bool _videoFailed = false;
  int _videoPage = 1;
  ArchiveOrderType _videoOrder = ArchiveOrderType.pubdate;

  // 合集与系列数据
  final List<SpaceSsModel> _seasonsSeries = [];
  bool _loadingSeasons = false;
  bool _seasonEnd = false;
  bool _seasonFailed = false;
  int _seasonPage = 1;

  // 用户动态数据
  final List<DynItemModel> _dynamics = [];
  bool _loadingDynamics = false;

  /// 点赞状态记忆（跨瀑布流滚动重建保留）。
  final Map<String, bool> _likedState = {};
  final Map<String, int> _likeCountState = {};
  bool _dynamicEnd = false;
  bool _dynamicFailed = false;
  String? _dynamicOffset;
  _DynFilterType _selectedDynFilter = _DynFilterType.all;

  // 收藏夹列表数据
  final List<FavFolderInfo> _favFolders = [];
  bool _loadingFav = false;
  bool _favFailed = false;
  String? _favError;

  // 追番与追剧列表数据
  final List<SpaceBangumiItem> _bangumiList = [];
  bool _loadingBangumi = false;
  bool _bangumiFailed = false;
  String? _bangumiError;
  int _bangumiType = 1; // 1=追番, 2=追剧
  int _bangumiPage = 1;
  bool _bangumiEnd = false;

  // 点赞视频数据
  final List<MemberVideoItem> _likedVideos = [];
  bool _loadingLiked = false;
  bool _likedFailed = false;
  String? _likedError;

  // 关系状态 (0=未关注, 1=悄关, 2=已关注, 4/6=互关, 128=拉黑, -10=特关)
  int _relationStatus = 0;
  bool _isFollowingUpdating = false;
  StreamSubscription<FollowEvent>? _followSubscription;

  /// 计算当前对外开放可见的 Tab 列表（未公开或私密板块保留 Tab 并展示隐私状态）。
  List<_SpaceTabType> get _availableTabs {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    final tabs = <_SpaceTabType>[_SpaceTabType.video];

    // 合集与系列：本人可见，或者有公开合集数据/合集计数
    if (isOwner || _seasonsSeries.isNotEmpty || (_navNum != null && _navNum!.channel > 0)) {
      tabs.add(_SpaceTabType.seasons);
    }

    // 动态：公开基础板块
    tabs.add(_SpaceTabType.dynamics);

    // 收藏夹：本人可见，或者有收藏夹数据/收藏计数（隐私设置未公开时在 Tab 内展示隐私提示）
    if (isOwner || _favFolders.isNotEmpty || (_navNum != null && _navNum!.favourite > 0)) {
      tabs.add(_SpaceTabType.fav);
    }

    // 追番追剧：本人可见，或者有追番数据/追番计数（隐私设置未公开时在 Tab 内展示隐私提示）
    final bangumiCount = _navNum != null ? (_navNum!.bangumi + _navNum!.cinema) : _bangumiList.length;
    if (isOwner || _bangumiList.isNotEmpty || (_navNum != null && bangumiCount > 0)) {
      tabs.add(_SpaceTabType.bangumi);
    }

    // 点赞视频：本人可见，或者有公开点赞视频/点赞计数
    if (isOwner || _likedVideos.isNotEmpty || (_navNum != null && _navNum!.like > 0)) {
      tabs.add(_SpaceTabType.liked);
    }

    // 详细资料
    tabs.add(_SpaceTabType.about);
    return tabs;
  }

  void _syncTabController() {
    if (_isDisposed || !mounted) return;
    final tabs = _availableTabs;
    if (_tabController.length != tabs.length) {
      final oldController = _tabController;
      final oldIndex = oldController.index;
      oldController.removeListener(_onTabControllerChanged);
      _tabController = AppTabController(
        length: tabs.length,
        initialIndex: oldIndex.clamp(0, tabs.length - 1),
      );
      _tabController.addListener(_onTabControllerChanged);
      _activeTab = tabs[_tabController.index.clamp(0, tabs.length - 1)];
      _pendingDisposeControllers.add(oldController);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (_isDisposed) return;
        for (final c in _pendingDisposeControllers) {
          c.dispose();
        }
        _pendingDisposeControllers.clear();
      });
    }
  }

  @override
  void initState() {
    super.initState();
    _expandCtrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 260),
      value: 0,
    );
    _tabController = AppTabController(length: _availableTabs.length);
    _tabController.addListener(_onTabControllerChanged);
    _activeTab = _availableTabs.isEmpty ? null : _availableTabs.first;
    _scrollController.addListener(_onScroll);
    _initFollowSubscription();
    _loadAll();
    // 演示模式/自定义覆盖变更时重建（遮罩与替换值即时生效）。
    Pref.demoModeNotifier.addListener(_onDemoChanged);
    DemoOverrides.revision.addListener(_onDemoChanged);
  }

  void _initFollowSubscription() {
    _followSubscription = EventBus().on<FollowEvent>().listen((event) {
      if (!mounted) return;
      if (event.mid == widget.mid) {
        final isCurrentlyFollowed = _relationStatus == 1 ||
            _relationStatus == 2 ||
            _relationStatus == 4 ||
            _relationStatus == 6 ||
            _relationStatus == -10;
        if (isCurrentlyFollowed != event.isFollowing) {
          setState(() {
            _relationStatus = event.isFollowing ? 2 : 0;
          });
        }
      }
    });
  }

  void _onDemoChanged() {
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _isDisposed = true;
    Pref.demoModeNotifier.removeListener(_onDemoChanged);
    DemoOverrides.revision.removeListener(_onDemoChanged);
    _followSubscription?.cancel();
    _followSubscription = null;
    for (final c in _pendingDisposeControllers) {
      c.dispose();
    }
    _pendingDisposeControllers.clear();
    _expandCtrl.dispose();
    _collectionPageCtrl?.dispose();
    _tabController.dispose();
    _swipeFeedController?.dispose();
    _feedShiftCtrl.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  Future<void> _loadAll() async {
    await Future.wait([
      _loadSpace(),
      _loadCardInfo(),
      _loadNavNum(),
      _loadTopPhoto(),
      _loadInitialVideos(),
      _loadInitialSeasons(),
      _loadInitialDynamics(),
      _loadFavFolders(),
      _loadInitialBangumi(),
      _loadLikedVideos(),
    ]);
  }

  /// 诊断日志：记录一次加载失败（来源 + mid + 错误文案）。用于「进入某用户
  /// 空间数据无法加载」类偶发问题在实机复跑时留痕取证（2026-10-16 用户未能
  /// 再次复现，先打诊断）。
  void _logLoad(String scope, String? msg) {
    AppLogger.w(
      'MemberSpace',
      '$scope 加载失败 mid=${widget.mid} err=${msg ?? 'unknown'}',
    );
  }

  Future<void> _loadSpace() async {
    setState(() => _spaceState = LoadingState.loading());
    final res = await MemberHttp.space(mid: widget.mid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      final card = response.card;
      if (card != null) {
        _relationStatus = card.relation ?? 0;
      }
    } else if (res case Error(:final errMsg)) {
      _logLoad('space', errMsg);
    }
    _syncTabController();
    setState(() => _spaceState = res);
  }

  Future<void> _loadCardInfo() async {
    final res = await MemberHttp.memberCardInfo(mid: widget.mid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      setState(() => _cardInfo = response);
    } else if (res case Error(:final errMsg)) {
      _logLoad('cardInfo', errMsg);
    }
  }

  Future<void> _loadNavNum() async {
    final res = await MemberHttp.spaceNavNum(mid: widget.mid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      _navNum = response;
      _syncTabController();
      setState(() {});
    } else if (res case Error(:final errMsg)) {
      _logLoad('navNum', errMsg);
    }
  }

  Future<void> _loadTopPhoto() async {
    final res = await MemberHttp.topPhoto(mid: widget.mid);
    if (!mounted) return;
    if (res case Success(:final response)) {
      setState(() => _extraTopPhoto = response);
    } else if (res case Error(:final errMsg)) {
      _logLoad('topPhoto', errMsg);
    }
  }

  Future<void> _loadInitialVideos() async {
    _videos.clear();
    _videoPage = 1;
    _videoEnd = false;
    _videoFailed = false;
    await _loadMoreVideos();
  }

  Future<void> _loadMoreVideos() async {
    if (_loadingVideos || _videoEnd || _videoFailed) return;
    setState(() => _loadingVideos = true);
    // 视口预算：投稿视频宫格，冷启动首批最多 2 屏、滚动补批最多 1 屏。
    final ps = ViewportLoadBudget.capRequestItems(
      fallback: 30,
      visibleItems: ViewportLoadBudget.visibleGridItems(
        viewportExtent: ViewportLoadBudget.windowLogicalHeight - 260,
        viewportWidth: ViewportLoadBudget.windowLogicalWidth - 24,
        rowExtent: 118,
        maxCrossAxisExtent: 440,
      ),
      firstPage: _videoPage <= 1,
    );
    final res = await MemberHttp.spaceArchive(
      mid: widget.mid,
      pageNum: _videoPage,
      ps: ps,
      order: _videoOrder,
    );
    if (!mounted) return;
    _loadingVideos = false;
    switch (res) {
      case Success(:final response):
        _videos.addAll(response.list);
        _videoEnd = response.isEnd ?? response.list.isEmpty;
        _videoPage++;
        _videoFailed = false;
        _syncTabController();
        setState(() {});
      case Error(:final errMsg):
        _logLoad('videos', errMsg);
        _videoFailed = true;
        _syncTabController();
        setState(() {});
      case Loading():
        break;
    }
  }

  void _switchVideoOrder(ArchiveOrderType newOrder) {
    if (_videoOrder == newOrder) return;
    setState(() {
      _videoOrder = newOrder;
    });
    _loadInitialVideos();
  }

  Future<void> _loadFavFolders() async {
    if (_loadingFav) return;
    setState(() {
      _loadingFav = true;
      _favFailed = false;
      _favError = null;
    });
    final res = await FavHttp.allFavFolders(widget.mid);
    if (!mounted) return;
    _loadingFav = false;
    switch (res) {
      case Success(:final response):
        _favFolders.clear();
        _favFolders.addAll(response.list ?? []);
        _favFailed = false;
        _favError = null;
        _syncTabController();
        setState(() {});
      case Error(:final errMsg):
        _logLoad('fav', errMsg);
        _favFailed = true;
        _favError = errMsg;
        _syncTabController();
        setState(() {});
      case Loading():
        break;
    }
  }

  Future<void> _loadInitialBangumi() async {
    _bangumiList.clear();
    _bangumiPage = 1;
    _bangumiEnd = false;
    _bangumiFailed = false;
    _bangumiError = null;
    await _loadMoreBangumi();
  }

  Future<void> _loadMoreBangumi() async {
    if (_loadingBangumi || _bangumiEnd || _bangumiFailed) return;
    setState(() => _loadingBangumi = true);
    final res = await MemberHttp.spaceBangumi(
      mid: widget.mid,
      type: _bangumiType,
      pn: _bangumiPage,
    );
    if (!mounted) return;
    _loadingBangumi = false;
    switch (res) {
      case Success(:final response):
        _bangumiList.addAll(response.list);
        _bangumiEnd = response.isEnd || response.list.isEmpty;
        _bangumiPage++;
        _bangumiFailed = false;
        _bangumiError = null;
        _syncTabController();
        setState(() {});
      case Error(:final errMsg):
        _logLoad('bangumi', errMsg);
        _bangumiFailed = true;
        _bangumiError = errMsg;
        _syncTabController();
        setState(() {});
      case Loading():
        break;
    }
  }

  void _switchBangumiType(int newType) {
    if (_bangumiType == newType) return;
    setState(() {
      _bangumiType = newType;
    });
    _loadInitialBangumi();
  }

  Future<void> _loadLikedVideos() async {
    if (_loadingLiked) return;
    setState(() {
      _loadingLiked = true;
      _likedFailed = false;
      _likedError = null;
    });
    final res = await MemberHttp.likedVideos(mid: widget.mid);
    if (!mounted) return;
    _loadingLiked = false;
    switch (res) {
      case Success(:final response):
        _likedVideos.clear();
        _likedVideos.addAll(response);
        _likedFailed = false;
        _likedError = null;
        _syncTabController();
        setState(() {});
      case Error(:final errMsg):
        _logLoad('liked', errMsg);
        _likedFailed = true;
        _likedError = errMsg;
        _syncTabController();
        setState(() {});
      case Loading():
        break;
    }
  }

  Future<void> _loadInitialSeasons() async {
    _seasonsSeries.clear();
    _seasonPage = 1;
    _seasonEnd = false;
    _seasonFailed = false;
    await _loadMoreSeasons();
  }

  Future<void> _loadMoreSeasons() async {
    if (_loadingSeasons || _seasonEnd || _seasonFailed) return;
    setState(() => _loadingSeasons = true);
    final res = await MemberHttp.seasonSeriesList(
      mid: widget.mid,
      pn: _seasonPage,
    );
    if (!mounted) return;
    _loadingSeasons = false;
    switch (res) {
      case Success(:final response):
        final items = response.allItems;
        _seasonsSeries.addAll(items);
        final total = response.page?.total ?? 0;
        _seasonEnd = items.isEmpty || _seasonsSeries.length >= total;
        _seasonPage++;
        _seasonFailed = false;
        _syncTabController();
        setState(() {});
      case Error(:final errMsg):
        _logLoad('seasons', errMsg);
        _seasonFailed = true;
        _syncTabController();
        setState(() {});
      case Loading():
        break;
    }
  }

  Future<void> _loadInitialDynamics() async {
    _dynamics.clear();
    _dynamicOffset = null;
    _dynamicEnd = false;
    _dynamicFailed = false;
    _loadMoreDynamics();
  }

  Future<void> _loadMoreDynamics() async {
    if (_loadingDynamics || _dynamicEnd || _dynamicFailed) return;
    setState(() => _loadingDynamics = true);
    final res = await DynHttp.memberDynamic(
      hostMid: widget.mid,
      offset: _dynamicOffset,
    );
    if (!mounted) return;
    _loadingDynamics = false;
    switch (res) {
      case Success(:final response):
        _dynamics.addAll(response.items);
        _dynamicOffset = response.hasMore ? response.offset : null;
        _dynamicEnd = !response.hasMore;
        _dynamicFailed = false;
        setState(() {});
      case Error(:final errMsg):
        _logLoad('dynamics', errMsg);
        _dynamicFailed = true;
        setState(() {});
      case Loading():
        break;
    }
  }

  /// 当前关系是否属于「已关注」类状态（含悄悄关注 / 互关 / 特关）。
  bool get _isFollowingNow =>
      _relationStatus == 1 ||
      _relationStatus == 2 ||
      _relationStatus == 4 ||
      _relationStatus == 6 ||
      _relationStatus == -10;

  /// 关注按钮点击入口：未关注直接关注；已关注先在按钮下方弹出取消确认。
  Future<void> _handleFollowTap(BuildContext triggerContext) async {
    if (!Accounts.main.isLogin) {
      showToast(context, '请先登录');
      return;
    }
    if (_isFollowingUpdating) return;
    if (_isFollowingNow) {
      showFollowCancelMenu(
        triggerContext: triggerContext,
        cancelLabel: '取消关注',
        onConfirm: _toggleFollow,
      );
    } else {
      await _toggleFollow();
    }
  }

  Future<void> _toggleFollow() async {
    if (!Accounts.main.isLogin) {
      showToast(context, '请先登录');
      return;
    }
    if (_isFollowingUpdating) return;

    final isCurrentlyFollowed = _isFollowingNow;

    final act = isCurrentlyFollowed ? 2 : 1; // 1: 关注, 2: 取消关注
    setState(() => _isFollowingUpdating = true);

    final res = await MemberHttp.relationMod(mid: widget.mid, act: act);
    if (!mounted) return;
    setState(() => _isFollowingUpdating = false);

    switch (res) {
      case Success():
        final newFollowing = !isCurrentlyFollowed;
        setState(() {
          _relationStatus = newFollowing ? 2 : 0;
        });
        EventBus().emit(FollowEvent(
          mid: widget.mid,
          isFollowing: newFollowing,
        ));
        showToast(context, isCurrentlyFollowed ? '已取消关注' : '关注成功');
      case Error(:final errMsg):
        showToast(context, errMsg ?? '操作失败');
      case Loading():
        break;
    }
  }

  List<DynItemModel> get _filteredDynamics {
    switch (_selectedDynFilter) {
      case _DynFilterType.all:
        return _dynamics;
      case _DynFilterType.video:
        return _dynamics.where((d) => d.isVideo).toList();
      case _DynFilterType.drawArticle:
        return _dynamics.where((d) => d.isDraw || d.isArticle || d.isOpus).toList();
      case _DynFilterType.forward:
        return _dynamics.where((d) => d.isForward).toList();
    }
  }

  @override
  Widget build(BuildContext context) {
    // AppScaffold 不再预留顶部安全行与悬浮返回，避免双顶栏（50px 空白 +
    // 双返回按钮）挤压头图。
    final content = switch (_spaceState) {
      Loading() => _buildSpaceContent(null),
      Error(:final errMsg) => _buildError(errMsg, _loadAll),
      Success(:final response) => _buildSpaceContent(response),
    };
    // 顶栏（返回/分享/更多）是**页面级覆盖层**，与封面容器、滚动视图解耦：
    // 常态透明，仅当分类标签条吸附并入本栏（`_tabBandMerged`）时才亮通栏毛玻璃带。
    // 用 Stack 叠加而非布局槽，是为让头图能**铺到屏幕最顶端**（不被顶栏下推）。
    final scaffold = AppScaffold(
      reserveTopStrip: false,
      body: _spaceState is Success
          ? Stack(
              fit: StackFit.expand,
              children: [
                content,
                // 吸顶合并段的 TAB：卡片内实例越过交接点后由本浮层接管，
                // 保证「并入顶栏行」的那段仍然可点击。
                _buildDockedTabOverlay(),
                _buildTopBarOverlay(),
              ],
            )
          : content,
    );
    // 返回按钮由壳层单实例承担，本页**不再声明外观覆盖**——走壳层默认
    // （首页顶栏同源毛玻璃圆底 + 主题可读字形 + 伪粗体），与视频/番剧等页一致。
    // 布局完成后缓存用户卡高度（供吸顶阈值使用，避免 build 期读 size）。
    _scheduleUserCardMeasure();
    return scaffold;
  }

  Widget _buildSpaceContent(MemberSpaceData? data) {
    final card = data?.card;
    final images = data?.images;

    final tabs = _availableTabs;
    _syncTabController();

    // 单滚动视图：封面 / 用户卡 / TAB 条 / 当前 Tab 内容由**同一个**
    // ScrollPosition 驱动（2026-11-16 重构，保持一套滚轮补间 / 一条滚动条 /
    // 一个速度口径）。
    _activeTab ??= tabs[_tabController.index.clamp(0, tabs.length - 1)];
    final type = _activeTab ?? tabs.first;

    return AppRefreshIndicator(
      onRefresh: _loadAll,
      child: Stack(
        fit: StackFit.expand,
        children: [
          // 主滚动视图：吸顶翻页时整体横向位移（TAB 条在其内部做反向补偿）。
          ValueListenableBuilder<double>(
            valueListenable: _feedShiftCtrl,
            child: GestureDetector(
              // 左右滑动切 Tab：仅在 TAB 条吸顶后生效（未吸顶阶段不干扰滚动）。
              behavior: HitTestBehavior.translucent,
              onHorizontalDragStart: _onSwipeStart,
              onHorizontalDragUpdate: _onSwipeUpdate,
              onHorizontalDragEnd: _onSwipeEnd,
              onHorizontalDragCancel: _cancelSwipe,
              child: NotificationListener<ScrollMetricsNotification>(
                // 内容不足的 Tab 需要补齐滚动长度（见 [_fillerExtent]）。
                onNotification: (_) {
                  _scheduleFillerUpdate();
                  return false;
                },
                child: CustomScrollView(
                  controller: _scrollController,
                  slivers: [
                    ..._buildHeaderSlivers(context, card, images, data?.silence),
                    // 信息流卡片：TAB 栏作为卡片顶栏（pinned 吸附在页面顶栏
                    // 下方），卡片内信息流与卡片外视图由**同一个**
                    // ScrollPosition 驱动，滚动无级衔接、无内嵌独立滚动区。
                    SliverPadding(
                      padding: const EdgeInsets.fromLTRB(
                        _pageSideMargin,
                        _cardGap,
                        _pageSideMargin,
                        0,
                      ),
                      sliver: DecoratedSliver(
                        decoration: BoxDecoration(
                          color: AppThemeHost.of(context).colors.surfaceContainer,
                          borderRadius: BorderRadius.circular(_cardRadius),
                          border: Border.all(
                            color: AppThemeHost.of(context)
                                .colors
                                .outlineVariant
                                .withValues(alpha: 0.35),
                          ),
                        ),
                        sliver: SliverMainAxisGroup(
                          slivers: [
                            _buildCardTabSliver(tabs),
                            ..._buildFeedSlivers(type, card),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            builder: (context, shift, child) => Transform.translate(
              offset: Offset(shift, 0),
              child: child,
            ),
          ),
          // 吸顶翻页：目标 Tab 的信息流从侧边跟手滑入（仅在吸顶后出现）。
          if (_swipeActive && _swipeTarget != null)
            Positioned.fill(
              child: IgnorePointer(
                child: ClipRect(child: _buildSwipeOverlay(context, card)),
              ),
            ),
        ],
      ),
    );
  }

  /// 吸顶翻页的覆盖层：只渲染目标 Tab 的信息流，纵向位置与主视图对齐。
  ///
  /// 顶部空出「页面顶栏 + 卡片顶栏」高度：卡片顶栏由主视图绘制并做反向
  /// 补偿，视觉上始终固定在卡片顶部；覆盖层只负责卡片内容区。
  Widget _buildSwipeOverlay(BuildContext context, MemberCard? card) {
    final target = _swipeTarget!;
    final controller = _swipeFeedController;
    if (controller == null) return const SizedBox.shrink();
    final cs = AppThemeHost.of(context).colors;
    final width = MediaQuery.sizeOf(context).width;
    return ValueListenableBuilder<double>(
      valueListenable: _feedShiftCtrl,
      child: SizedBox(
        width: width,
        child: Column(
          children: [
            const SizedBox(height: _topBarHeight + _cardTabExtent),
            Expanded(
              child: CustomScrollView(
                controller: controller,
                slivers: [
                  SliverPadding(
                    padding: const EdgeInsets.symmetric(horizontal: _pageSideMargin),
                    sliver: DecoratedSliver(
                      decoration: BoxDecoration(
                        color: cs.surface,
                        // 顶部直角（卡片顶栏由主视图承担），底部圆角收口。
                        borderRadius: BorderRadius.vertical(
                          bottom: Radius.circular(_cardRadius),
                        ),
                        border: Border(
                          left: BorderSide(
                            color: cs.outlineVariant.withValues(alpha: 0.35),
                          ),
                          right: BorderSide(
                            color: cs.outlineVariant.withValues(alpha: 0.35),
                          ),
                          bottom: BorderSide(
                            color: cs.outlineVariant.withValues(alpha: 0.35),
                          ),
                        ),
                      ),
                      sliver: SliverMainAxisGroup(
                        slivers: _buildFeedSlivers(target, card),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
      builder: (context, shift, child) {
        // 下一个 Tab 从右侧滑入（shift 为负），上一个从左侧滑入（shift 为正）。
        final left = _swipeSign > 0 ? width + shift : -width + shift;
        return Transform.translate(offset: Offset(left, 0), child: child);
      },
    );
  }

  /// 头部 slivers（单页共享：封面 + 用户卡）。
  List<Widget> _buildHeaderSlivers(
    BuildContext context,
    MemberCard? card,
    MemberImages? images,
    int? silence,
  ) {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    return [
      // 封面 sliver：**只承载头图**，替代原 Material `SliverAppBar` +
      // `FlexibleSpaceBar` 的组合（折叠语义由自建 `AppSliverHeader` 1:1 复刻）。
      // 头图铺满 [0, _coverHeight)，且从屏幕最顶端开始；返回/分享/更多
      // 与按需毛玻璃带见 `_buildTopBarOverlay`。
      AnimatedBuilder(
        animation: _expandCtrl,
        builder: (context, _) {
          // 展开进度：把 [0,1] 映射到 [初始, 全尺寸] 高度。
          final maxCover = _expandedCoverHeight(context);
          final liveCover =
              _coverHeight + _expandCtrl.value * (maxCover - _coverHeight);
          return AppSliverHeader(
            pinned: true,
            expandedHeight: liveCover,
            toolbarHeight: _topBarHeight,
            background: _buildExpandableHeader(context, card, images),
          );
        },
      ),
      // 用户卡（高度自适应，随字号/内容行数变化；高度用于吸顶偏移换算）。
      SliverToBoxAdapter(
        // 演示模式：他人空间整块头部用加载态骨架替代（含头像/昵称/签名等）。
        child: KeyedSubtree(
          key: _userCardKey,
          child: _buildUserDetailCard(
            context,
            (Pref.demoMode && !isOwner) ? null : card,
            silence,
          ),
        ),
      ),
    ];
  }

  /// 卡片顶栏（TAB 栏作为卡片顶栏，pinned 吸附在页面顶栏下方）。
  ///
  /// 顶栏本身不画底色与圆角：卡片底色/描边由外层 `DecoratedSliver` 统一
  /// 承担。吸顶过渡由滚动位置**连续驱动**：TAB 胶囊从卡片顶栏内位置
  /// （顶部 y = 56 + 8）随滚动 1:1 上移到页面顶栏行（顶部 y = 4），到达后
  /// 才固定；不做淡入淡出/瞬间跳位。吸顶翻页时整体横移由本页承担，顶栏做
  /// 反向补偿保持不动。
  Widget _buildCardTabSliver(List<_SpaceTabType> tabs) {
    return SliverPersistentHeader(
      pinned: true,
      delegate: _SliverTabBarDelegate(
        extent: _cardTabExtent,
        child: ValueListenableBuilder<double>(
          valueListenable: _feedShiftCtrl,
          builder: (context, shift, child) => Transform.translate(
            offset: Offset(-shift, 0),
            child: child,
          ),
          child: AnimatedBuilder(
            animation: _scrollController,
            // 胶囊本体只构建一次，滚动时仅重算 Transform。
            child: Padding(
              padding: const EdgeInsets.symmetric(
                horizontal: Style.sm,
                vertical: Style.sm,
              ),
              // SliverPersistentHeader 对子级是**宽度紧约束**；实色胶囊的
              // DecoratedBox 在紧约束下会铺满整行（旧 AppTabBar 内部自带
              // Align 左对齐收敛）。此处补同款左对齐，让胶囊按标签内容收缩，
              // 与吸顶浮层（Positioned 松约束）宽度一致。
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: ConstrainedBox(
                  // 与吸顶浮层共用宽度上限，交接瞬间宽度不跳变。
                  constraints: BoxConstraints(maxWidth: _tabPanelMaxWidth()),
                  // 与排序/吸顶共用悬浮毛玻璃胶囊（与顶栏圆形按钮同材质）。
                  child: _buildFrostedTabCapsule(
                    tabs: tabs.map((t) => _tabTitle(t)).toList(),
                    selectedIndex:
                        _tabController.index.clamp(0, tabs.length - 1),
                    onSelected: _tabController.animateTo,
                  ),
                ),
              ),
            ),
            builder: (context, child) {
              final t = _tabMergeProgress();
              // 越过交接点后本实例已移出 pinned 命中区（看得见、点不到）：
              // 隐藏并让位给页面级浮层，同一位置同一外观，视觉无缝。
              final docked = t > _tabDockHandoff;
              return Opacity(
                opacity: docked ? 0 : 1,
                child: IgnorePointer(
                  ignoring: docked,
                  child: Transform.translate(
                    offset: Offset(-Style.sm * t, -_tabMergeRise * t),
                    child: child,
                  ),
                ),
              );
            },
          ),
        ),
      ),
    );
  }

  /// 吸顶合并段的 TAB 浮层：与卡片内实例同位置公式，仅在**真正吸顶**
  /// （`t > _tabDockHandoff` 且 `_isPinned`）时接管绘制与点击。
  ///
  /// 胶囊与卡片内实例共用**悬浮毛玻璃材质**（顶栏圆形动作按钮同口径）：
  /// 浮于滚动内容之上时可看到 backdrop 模糊，观感与悬浮按钮统一。
  ///
  /// 右侧按顶栏动作按钮避让（本人空间无分享/更多，无需避让）：窄窗口下
  /// 标签轨道超宽时在浮层内横向滚动，不会钻到按钮下方。
  Widget _buildDockedTabOverlay() {
    final tabs = _availableTabs;
    if (tabs.isEmpty) return const SizedBox.shrink();
    final maxWidth = _tabPanelMaxWidth();
    final capsule = _buildFrostedTabCapsule(
      tabs: tabs.map((t) => _tabTitle(t)).toList(),
      selectedIndex: _tabController.index.clamp(0, tabs.length - 1),
      onSelected: _tabController.animateTo,
    );
    return AnimatedBuilder(
      animation: Listenable.merge([_scrollController, _expandCtrl]),
      child: Listener(
        // 浮层不在滚动视图内：轨道未溢出时把滚轮转回页面平滑滚动，
        // 溢出时由轨道自身的 PointerSignal 先注册（滚轮用于横滚标签）。
        onPointerSignal: _handleDockPointerSignal,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: maxWidth),
          child: capsule,
        ),
      ),
      builder: (context, child) {
        final t = _tabMergeProgress();
        // 入口/未吸顶帧一律不挂载：`_isPinned` 兜底拦截 `_pinOffset`
        // 尚未测量（用户卡未布局）时的异常进度。
        if (t <= _tabDockHandoff || !_isPinned) {
          return const SizedBox.shrink();
        }
        return Positioned(
          // 与卡片内实例同式：顶部 y=64 → 4、左缘 66 → 58。
          left: _pageSideMargin + Style.sm * (1 - t),
          top: _tabTopInTopBar + _tabMergeRise * (1 - t),
          child: child!,
        );
      },
    );
  }

  /// 吸顶 TAB 面板的宽度上限：右侧按顶栏动作按钮避让。
  ///
  /// 他人空间有分享/更多两枚按钮（宽 42 ×2 + 间距 8 + 距边 8），右缘上限
  /// 108；本人空间无动作按钮，与卡片同边距 58。卡片内实例与吸顶浮层共用
  /// 本上限，交接瞬间宽度不跳变。
  double _tabPanelMaxWidth() {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    return (MediaQuery.sizeOf(context).width -
            _pageSideMargin -
            (isOwner ? _pageSideMargin : 108.0))
        .clamp(0.0, double.infinity);
  }

  /// 浮层 TAB 的滚轮转发：轨道未接管时按页面滚轮口径平滑滚动。
  void _handleDockPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent) return;
    final p = _scrollPosition;
    if (p == null) return;
    final delta = event.scrollDelta.dy;
    if (delta == 0) return;
    final target = (p.pixels + delta).clamp(p.minScrollExtent, p.maxScrollExtent);
    if ((target - p.pixels).abs() < 0.5) return;
    GestureBinding.instance.pointerSignalResolver.register(event, (_) {
      _scrollPosition?.pointerScroll(delta);
    });
  }

  /// 卡片内信息流 slivers（主视图与吸顶翻页覆盖层共用，保证两处内容
  /// 总长与 maxScrollExtent 口径一致）。
  List<Widget> _buildFeedSlivers(_SpaceTabType type, MemberCard? card) {
    return [
      ..._buildTabSlivers(type, card),
      // 卡片内底部留白：让内容末尾与卡片底部圆角之间留出呼吸空间。
      const SliverToBoxAdapter(child: SizedBox(height: _cardBottomPad)),
      // 兜底空白：保证任何 Tab 都能滚到吸顶（否则短内容 Tab 无法把卡片
      // 顶栏撑到页面顶栏，吸顶翻页也就无法触发）。放在卡片内，让卡片
      // 背景一直延伸到滚动范围末尾。
      if (_fillerExtent > 0)
        SliverToBoxAdapter(child: SizedBox(height: _fillerExtent)),
    ];
  }

  /// 顶栏覆盖层（页面级、固定 [_topBarHeight] 高、不随内容滚动）。
  ///
  /// 本层只承载返回/分享/更多按钮，**不画毛玻璃/纯色底带**：按钮自带毛玻璃
  /// 圆底（[FrostedCircleIconButton] / 壳层返回键），滚动内容从其后方经过时
  /// 保持透明，避免出现一条突兀的顶栏色带。
  ///
  /// 本层与封面 sliver 完全解耦：因此头图可以铺到屏幕最顶端，而按钮与之无关。
  Widget _buildTopBarOverlay() {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    return Positioned(
      top: 0,
      left: 0,
      right: 0,
      height: _topBarHeight,
      child: Stack(
        fit: StackFit.expand,
        clipBehavior: Clip.none,
        children: [
          Padding(
            // 上下 4/10：按钮行实际高 42，行中心 = 4 + 21 = 25，与壳层返回
            // 按钮（top 4、外框 42）严格同高；左右 8 与页面留白一致。
            padding: const EdgeInsets.fromLTRB(Style.sm, 4, Style.sm, 10),
            child: Row(
              children: [
                // 返回键由壳层单实例承担（默认毛玻璃圆底）；本行右侧动作按钮
                // 复用同一外观（FrostedCircleIconButton），不再各画黑圆底。
                const Spacer(),
                if (!isOwner)
                  FrostedCircleIconButton(
                    icon: AppIcons.share(),
                    tooltip: '分享主页',
                    onPressed: () => _copyToClipboard(
                      'https://space.bilibili.com/${widget.mid}',
                      '主页链接已复制',
                    ),
                  ),
                if (!isOwner) const SizedBox(width: Style.sm),
                // 阶段5d-L1：M3 冻结分支已移除
                MiuixPopupMenu(
                  title: '更多选项',
                  entries: [
                    MiuixDropdownEntry(
                      items: [
                        MiuixDropdownItem(
                          text: '复制 UID',
                          onClick: () => _copyToClipboard(
                            widget.mid.toString(),
                            'UID 已复制',
                          ),
                        ),
                        MiuixDropdownItem(
                          text: '复制主页链接',
                          onClick: () => _copyToClipboard(
                            'https://space.bilibili.com/${widget.mid}',
                            '主页链接已复制',
                          ),
                        ),
                        if (!isOwner)
                          MiuixDropdownItem(
                            text: '举报该用户',
                            onClick: () => showToast(context, '已收到举报请求'),
                          ),
                      ],
                    ),
                  ],
                  // 触发控件仅是视觉载体（点击由外层 MiuixPopupMenu 手势处理）：
                  // 不传 onPressed，外观仍与返回按钮同一毛玻璃圆底。
                  child: FrostedCircleIconButton(
                    icon: AppIcons.more(),
                    tooltip: '更多选项',
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  String _tabTitle(_SpaceTabType type) {
    switch (type) {
      case _SpaceTabType.video:
        return '投稿 (${_navNum?.video ?? _videos.length})';
      case _SpaceTabType.seasons:
        return '合集 (${_navNum?.channel ?? _seasonsSeries.length})';
      case _SpaceTabType.dynamics:
        return '动态 (${_dynamics.length})';
      case _SpaceTabType.fav:
        return '收藏 (${_navNum?.favourite ?? _favFolders.length})';
      case _SpaceTabType.bangumi:
        final count = _navNum != null ? (_navNum!.bangumi + _navNum!.cinema) : _bangumiList.length;
        return '追番 ($count)';
      case _SpaceTabType.liked:
        return '点赞 (${_likedVideos.length})';
      case _SpaceTabType.about:
        return '详细资料';
    }
  }

  /// 当前 Tab 的内容 slivers（单滚动视图下拼接在头部 slivers 之后）。
  List<Widget> _buildTabSlivers(_SpaceTabType type, MemberCard? card) {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    // 演示模式：除「自己的空间·详细资料」外，页签内容一律以骨架显示。
    if (Pref.demoMode && !(isOwner && type == _SpaceTabType.about)) {
      return _buildSpaceTabSkeletonSlivers();
    }
    return switch (type) {
      _SpaceTabType.video => _buildVideosSlivers(),
      _SpaceTabType.seasons => _buildSeasonsSlivers(),
      _SpaceTabType.dynamics => _buildDynamicsSlivers(),
      _SpaceTabType.fav => _buildFavSlivers(),
      _SpaceTabType.bangumi => _buildBangumiSlivers(),
      _SpaceTabType.liked => _buildLikedSlivers(),
      _SpaceTabType.about => _buildAboutSlivers(card),
    };
  }

  /// 空间页签通用骨架（演示模式占位）。
  List<Widget> _buildSpaceTabSkeletonSlivers() {
    return [
      SliverPadding(
        padding: const EdgeInsets.all(Style.safeSpace),
        sliver: SliverList.builder(
          itemCount: 6,
          itemBuilder: (context, index) => const Padding(
            padding: EdgeInsets.only(bottom: Style.md),
            child: Skeleton(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SkeletonBox(width: 150, height: 84),
                  SizedBox(width: Style.md),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        SkeletonLine(width: double.infinity, height: 14),
                        SizedBox(height: 8),
                        SkeletonLine(width: 120, height: 12),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ];
  }

  /// 头图外层：**仅当指针悬停在头图上**时，滚轮才用于展开/收回（防误触）。
  ///
  /// 悬停时用 `Listener.onPointerSignal` + `pointerSignalResolver` 抢占滚轮信号，
  /// 使 `NestedScrollView` 不再同时滚动（展开时页面内容不跟着动）。
  Widget _buildExpandableHeader(
    BuildContext context,
    MemberCard? card,
    MemberImages? images,
  ) {
    return MouseRegion(
      onEnter: (_) => _headerHovered = true,
      onExit: (_) => _headerHovered = false,
      child: Listener(
        onPointerSignal: _onHeaderPointerSignal,
        child: _buildHeaderBackground(context, card, images),
      ),
    );
  }

  /// 滚轮信号：**仅在"页面处于最顶端 + 指针悬停头图"时**接管滚轮。
  ///
  /// 方向口径（修正后）：滚轮**向上**（`dy < 0`）→ 头图**一次性展开**；
  /// 滚轮**向下**（`dy > 0`）→ **一次性收回**。不满足条件时**不注册**信号，
  /// 交还给页面正常滚动，避免误触。
  void _onHeaderPointerSignal(PointerSignalEvent event) {
    if (event is! PointerScrollEvent || !_headerHovered) return;
    final dy = event.scrollDelta.dy;
    if (dy == 0) return;
    // 只在页面最顶端接管：滚到内容区后头图已收成细条，不再响应滚轮。
    final p = _scrollPosition;
    if (p == null || p.pixels > 0.5) return;
    if (dy < 0 && _expandTarget < 1) {
      // 向上滚动 → 一次性展开。
      GestureBinding.instance.pointerSignalResolver
          .register(event, (_) => _setExpand(true));
    } else if (dy > 0 && _expandTarget > 0) {
      // 向下滚动 → 一次性收回。
      GestureBinding.instance.pointerSignalResolver
          .register(event, (_) => _setExpand(false));
    }
  }

  /// 一次性展开 / 收回：目标直接取 `1` / `0`（不分档、不跟随滚动连续变化）。
  void _setExpand(bool expand) {
    final next = expand ? 1.0 : 0.0;
    if ((next - _expandTarget).abs() < 1e-6) return;
    setState(() => _expandTarget = next);
    _expandCtrl.animateTo(
      _expandTarget,
      duration: const Duration(milliseconds: 260),
      curve: Curves.easeOutCubic,
    );
  }

  /// 头图"全尺寸"目标高度。
  ///
  /// 口径（2026-10-18 修正）：**沉浸式满屏 = 视口高 × 0.92**。
  ///
  /// 早前按"背景图自然宽高比"折算，而 B站空间头图天然是**超宽横幅**（实测 `l_img`
  /// 为 1280×200，约 6.4:1），满宽折算出的高度比初始 [_coverHeight] 还矮，被下限抬到
  /// 410 —— 一次展开只涨 80px，实机反馈"无法一步完全展开"。改为与图片比例无关的
  /// 满屏目标后，任何用户的"一步展开"幅度都一致且显著。
  double _expandedCoverHeight(BuildContext context) {
    final target = MediaQuery.sizeOf(context).height * 0.92;
    final lower = _coverHeight + 80;
    return target < lower ? lower : target;
  }

  /// 按来源优先级挑选"普通单张背景图"，返回 `(来源名, URL)`；全部为空则返回 `null`。
  ///
  /// 取**首个非空**而非首个非 null：早期实现用 `??` 串联，任一环节返回**空串**即截断
  /// 后续兜底（`hasPhoto` 为 false → 直接落到默认渐变），是 2026-10-18 实机反馈
  /// "高级头图加载失败、自动降级到默认"的一条可能路径。
  ///
  /// 抽成列表是为了诊断日志能如实记录"最终选用了哪一级来源"。
  (String, String?)? _pickHeaderPhoto(MemberImages? images) {
    final candidates = <(String, String?)>[
      ('images.topPhoto', images?.topPhoto),
      ('images.imgUrl', images?.imgUrl),
      ('topPhotoApi.topPhoto', _extraTopPhoto?.topPhoto),
      ('topPhotoApi.imgUrl', _extraTopPhoto?.imgUrl),
      ('cardInfo.spaceLImg', _cardInfo?.spaceLImg),
      ('cardInfo.spaceSImg', _cardInfo?.spaceSImg),
    ];
    for (final c in candidates) {
      final v = c.$2;
      if (v != null && v.isNotEmpty) return c;
    }
    return null;
  }

  /// 诊断日志：记录头图**最终选用来源 + 解析后 URL**（同一结果只落一次，避免刷屏）。
  ///
  /// 用 [AppLogger.i] 而非 `w`：这是取证信息，不是失败。
  void _logHeaderSource(String source, String? url) {
    final signature = '$source|${url ?? 'null'}';
    if (signature == _headerSourceSignature) return;
    _headerSourceSignature = signature;
    AppLogger.i(
      'MemberSpace',
      '头图选用 mid=${widget.mid} source=$source url=${url ?? 'null'}',
    );
  }

  /// 顶部横幅与头像背景
  ///
  /// 取图优先级（对齐上游 PiliPlus）：
  /// 1. **数字藏品头图**（`collection_top_simple`）——非空即优先渲染（1 张对齐 / 多张轮播）；
  /// 2. 普通**单张背景图**（`topPhoto` 等，原口径）。
  ///
  /// 单张图统一启用 `useOldImageOnUrlChange`（本仓 `cached_network_image_ce` 中等价于
  /// `gaplessPlayback`）：切换 URL 时**保留旧图**直到新图加载完成，避免"先显示真实头图、
  /// 后被空间接口兜底默认图覆盖"时**闪一帧默认渐变**（即"进入瞬间跳变为默认头图"）。
  ///
  /// 结构对齐 PiliPlus `_buildHeader`：**单层 `CachedNetworkImage`** + `ClipRect` 收边，
  /// 规避 DPR 非整数（1.25）下 330×1.25=412.5 半像素边界两层取整不一致产生的底缘亮线。
  Widget _buildHeaderBackground(
    BuildContext context,
    MemberCard? card,
    MemberImages? images,
  ) {
    final tokens = AppThemeHost.of(context);
    // 演示模式：横幅图片（云端内容）替换为默认渐变占位。
    if (Pref.demoMode) return _defaultHeaderGradient(tokens);
    final width = MediaQuery.sizeOf(context).width;

    // 1) 数字藏品头图（最高优先级）。避免藏品用户被空间接口兜底的默认背景图覆盖。
    final collection = images?.collectionTopSimple?.images;
    if (collection != null && collection.isNotEmpty) {
      _logHeaderSource(
        'collection_top_simple',
        ImageUtils.thumbnailUrl(collection.first.headerUrl, type: 'background'),
      );
      return ClipRect(
        child: Stack(
          clipBehavior: Clip.hardEdge,
          fit: StackFit.expand,
          children: [
            collection.length == 1
                ? _buildCollectionImage(context, tokens, collection.first, width)
                : _buildCollectionCarousel(context, tokens, collection, width),
            _headerScrim(tokens),
          ],
        ),
      );
    }

    // 2) 普通单张背景图（原口径）：按来源逐级回落取**首个非空**值。
    final picked = _pickHeaderPhoto(images);
    String? topPhoto = picked?.$2;
    if (picked != null && topPhoto != null) {
      _logHeaderSource(picked.$1, topPhoto);
    }

    if (topPhoto != null && topPhoto.isNotEmpty) {
      if (topPhoto.startsWith('//')) {
        topPhoto = 'https:$topPhoto';
      } else if (topPhoto.startsWith('http://')) {
        topPhoto = topPhoto.replaceFirst('http://', 'https://');
      }
    }
    final hasPhoto = topPhoto != null && topPhoto.isNotEmpty;

    return ClipRect(
      child: Stack(
        clipBehavior: Clip.hardEdge,
        fit: StackFit.expand,
        children: [
          if (hasPhoto)
            CachedNetworkImage(
              imageUrl: ImageUtils.thumbnailUrl(topPhoto, type: 'background'),
              fit: BoxFit.cover,
              width: width,
              memCacheWidth: ImageUtils.decodeClamp(width, context, max: 2048),
              fadeInDuration: const Duration(milliseconds: 120),
              fadeOutDuration: const Duration(milliseconds: 120),
              // 等价于 gaplessPlayback：URL 切换时保留旧图，避免闪默认渐变。
              useOldImageOnUrlChange: true,
              imageBuilder: (context, imageProvider) => Image(
                image: imageProvider,
                fit: BoxFit.cover,
                width: width,
              ),
              placeholder: (_, _) => _defaultHeaderGradient(tokens),
              errorBuilder: (_, _, _) => _defaultHeaderGradient(tokens),
            )
          else
            _defaultHeaderGradient(tokens),
          _headerScrim(tokens),
        ],
      ),
    );
  }

  /// 底部渐隐遮罩：`Positioned.fill` 与头图严格同框，避免层间子像素缝。
  Widget _headerScrim(AppTokens tokens) {
    return Positioned.fill(
      child: DecoratedBox(
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [
              AppColors.black.withValues(alpha: 0.4),
              AppColors.transparent,
              tokens.colors.background.withValues(alpha: 0.8),
              tokens.colors.background,
            ],
            stops: const [0.0, 0.4, 0.85, 1.0],
          ),
        ),
      ),
    );
  }

  /// 单张数字藏品头图：按 `dy` 垂直取景对齐（对齐 PiliPlus `Alignment(0.0, dy)`），
  /// `useOldImageOnUrlChange` 防切换闪跳。
  Widget _buildCollectionImage(
    BuildContext context,
    AppTokens tokens,
    MemberCollectionImage item,
    double width,
  ) {
    final url = ImageUtils.thumbnailUrl(item.headerUrl, type: 'background');
    if (url.isEmpty) return _defaultHeaderGradient(tokens);
    return CachedNetworkImage(
      imageUrl: url,
      fit: BoxFit.cover,
      alignment: Alignment(0.0, item.dy.clamp(-1.0, 1.0)),
      width: width,
      memCacheWidth: ImageUtils.decodeClamp(width, context, max: 2048),
      fadeInDuration: const Duration(milliseconds: 120),
      fadeOutDuration: const Duration(milliseconds: 120),
      useOldImageOnUrlChange: true,
      placeholder: (_, _) => _defaultHeaderGradient(tokens),
      errorBuilder: (_, _, _) => _defaultHeaderGradient(tokens),
    );
  }

  /// 多张数字藏品头图：横向轮播 + 底部页码条 + 标题角标（对齐 PiliPlus `_buildCollectionHeader`）。
  Widget _buildCollectionCarousel(
    BuildContext context,
    AppTokens tokens,
    List<MemberCollectionImage> items,
    double width,
  ) {
    final ctrl = _collectionPageCtrl ??= PageController();
    final current = _collectionPage.clamp(0, items.length - 1);
    final title = items[current].title;
    return Stack(
      fit: StackFit.expand,
      children: [
        PageView.builder(
          controller: ctrl,
          itemCount: items.length,
          onPageChanged: (i) => setState(() => _collectionPage = i),
          itemBuilder: (context, i) =>
              _buildCollectionImage(context, tokens, items[i], width),
        ),
        if (title != null && title.isNotEmpty)
          Positioned(
            right: 0,
            bottom: 3.5,
            child: _collectionTitleBadge(items[current]),
          ),
        Positioned(
          left: 0,
          right: 0,
          bottom: 0,
          child: _collectionIndicator(tokens, items.length, current),
        ),
      ],
    );
  }

  /// 藏品页码条：右侧为主色已读进度、左侧为灰底（自定义实现，替代 Material `LinearProgressIndicator`）。
  Widget _collectionIndicator(AppTokens tokens, int length, int current) {
    final progress = length <= 1 ? 1.0 : (current + 1) / length;
    final filled = (progress * 1000).round().clamp(0, 1000);
    final rest = 1000 - filled;
    return SizedBox(
      height: 3.5,
      child: Row(
        children: [
          if (filled > 0)
            Expanded(flex: filled, child: ColoredBox(color: tokens.colors.primary)),
          if (rest > 0)
            Expanded(
              flex: rest,
              child: ColoredBox(color: tokens.colors.surfaceContainerHighest),
            ),
        ],
      ),
    );
  }

  /// 藏品标题角标：右侧渐隐底 + 标题/副标题（对齐 PiliPlus `_headerWrapper` / `_headerTitle`）。
  Widget _collectionTitleBadge(MemberCollectionImage item) {
    return IgnorePointer(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 125),
        child: DecoratedBox(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.centerLeft,
              end: Alignment.centerRight,
              colors: [
                AppColors.transparent,
                AppColors.black12,
                AppColors.black38,
                AppColors.black45,
              ],
            ),
          ),
          child: Padding(
            padding: const EdgeInsets.only(left: 15, right: 5, bottom: 2),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  item.title ?? '',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontSize: AppFontSizes.bodySmall, color: AppColors.white),
                ),
                if (item.subTitle != null && item.subTitle!.isNotEmpty)
                  Text(
                    item.subTitle!,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontSize: AppFontSizes.bodySmall, color: AppColors.white),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  /// 头图占位/失败兜底：**中性表面渐变**（不再用品牌粉蓝亮色）。
  ///
  /// 进入页面时数据与头图尚未就绪，亮色占位会在深色页面上形成一次明显闪光；
  /// 改为与页面同源的中性渐变后，加载→真实头图的过渡是暗色内的平滑淡入。
  Widget _defaultHeaderGradient(AppTokens tokens) {
    final cs = tokens.colors;
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [cs.surfaceContainerHigh, cs.surfaceContainer, cs.background],
        ),
      ),
    );
  }

  /// 用户空间头像（78×78 圆形）。
  ///
  /// 裁切改用显式 [ClipOval]：不再依赖 `Container` 的装饰裁切（圆形装饰 +
  /// `Clip.antiAlias` 会把头像边缘裁成八边形观感）。外圈描边与投影画在
  /// 图像之外（2px 内距），不覆盖头像像素。真实头像可点击，复用评论/
  /// 动态/专栏同款 [showImageGallery] 查看原图（缩略图秒显）。
  Widget _buildSpaceAvatar(
    BuildContext context,
    MemberCard? card,
    bool isOwner,
    AppPalette cs,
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

  /// 用户详细信息卡片（头像、名字、会员、等级经验、粉丝牌、认证、签名、关注TA的人等）
  Widget _buildUserDetailCard(BuildContext context, MemberCard? card, int? silence) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    // 演示模式：VIP 类型/等级读取覆盖值（无覆盖回退真实值）。
    final realVip = (card?.vip?.isVip ?? false) ? 1 : 0;
    final isVip = (DemoOverrides.choice('profile.vipType') ?? realVip) > 0;
    final vipColor = cs.primary;
    final level = DemoOverrides.choice('profile.level') ??
        card?.level ??
        _cardInfo?.currentLevel ??
        0;
    final isSenior = card?.levelInfo?.isSeniorMember ?? false;
    final medal = card?.liveFansWearing?.detailV2;
    final followedUpper = card?.followingsFollowedUpper;
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;

    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: _pageSideMargin),
      child: Column(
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
                  _buildSpaceAvatar(context, card, isOwner, cs),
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
                    style: tokens.text.titleLarge?.copyWith(
                      fontWeight: FontWeight.bold,
                      color: isVip ? vipColor : null,
                    ),
                  ),
                ),
                if (isVip)
                  PBadge(
                    text: card.vip?.labelText ?? '大会员',
                    type: PBadgeType.vip,
                  ),
                LevelBadge(level: level, isSenior: isSenior),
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
              currentExp: _cardInfo?.currentExp,
              nextExp: _cardInfo?.nextExp,
              currentMin: _cardInfo?.currentMin,
              isSenior: isSenior,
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
                      card?.officialVerify?.desc ?? card?.officialVerify?.spliceTitle ?? '',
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
              style: tokens.text.bodyMedium?.copyWith(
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
                    style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
                  ),
                )
              else
                GestureDetector(
                  onTap: () => _copyToClipboard(widget.mid.toString(), 'UID 已复制'),
                  child: Text(
                    'UID: ${widget.mid}',
                    style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
                  ),
                ),
              if (card?.spaceTags.isNotEmpty ?? false)
                for (final tag in card!.spaceTags)
                  Text(
                    tag.title ?? '',
                    style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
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
                    _buildOverlappingAvatars(followedUpper.items.take(3).toList()),
                    const SizedBox(width: Style.sm),
                    Expanded(
                      child: Text(
                        '${followedUpper.items.map((e) => e.name ?? '').join('、')} 等人也关注了 TA',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
                      ),
                    ),
                    AppIcon(AppIcons.chevronForward(), size: 16, color: cs.onSurfaceVariant),
                  ],
                ),
              ),
            ),
          ],
          // 封禁提示
          if (silence == 1) ...[
            const SizedBox(height: Style.sm),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.symmetric(horizontal: Style.md, vertical: Style.xs),
              decoration: BoxDecoration(
                color: AppColors.red.withValues(alpha: 0.15),
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                border: Border.all(color: AppColors.red.withValues(alpha: 0.3)),
              ),
              child: Row(
                children: [
                  AppIcon(AppIcons.block(), size: 16, color: AppColors.red),
                  SizedBox(width: Style.sm),
                  Text('该账号当前处于封禁状态', style: TextStyle(color: AppColors.red, fontSize: AppFontSizes.bodySmall)),
                ],
              ),
            ),
          ],
          // 统计行（关注 / 粉丝 / 获赞）
          const SizedBox(height: Style.md),
          Row(
            children: [
              _statWithDemoEdit(
                context,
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
                overrideKey: 'profile.follower',
                title: '粉丝数',
                label: '粉丝',
                count: card?.fans ?? _cardInfo?.follower,
                onTap: card != null
                    ? () => showMemberRelationPage(
                          context,
                          type: RelationType.fans,
                          vmid: widget.mid,
                        )
                    : null,
              ),
              const SizedBox(width: Style.xxl),
              _statWithDemoEdit(
                context,
                overrideKey: 'profile.likes',
                title: '获赞数',
                label: '获赞',
                count: card?.likes?.likeNum ?? _cardInfo?.likeNum,
              ),
              // 关系操作（私信 / 关注）移至获赞控件右侧：与统计行同高同排，
              // 靠右对齐；样式见 [_buildRelationActionButtons]。
              if (!isOwner) ...[
                const Spacer(),
                _buildRelationActionButtons(context),
              ],
            ],
          ),
          const SizedBox(height: Style.md),
        ],
      ),
    );
  }

  /// 用户卡关系操作：私信（圆形玻璃）+ 关注/取关（胶囊玻璃）。
  ///
  /// 材质与顶栏悬浮动作按钮（`FrostedCircleIconButton`）同口径：
  /// `MiuixFrostedSurface`（深浅分档玻璃底 × `floatingSurfaceAlpha` + σ20
  /// backdrop 模糊）+ 外置 `AppTopBarSurface.floatingShadow`；控件本体使用
  /// Miuix 按钮（按压反馈与命中区域一致）。
  ///
  /// - 强调色统一取 MD3 退役前的哔哩哔哩官方主题粉 [biliPink]；
  /// - 两按钮同高（[GlobalBackButton.boxSize] = 42）；
  /// - 私信图标字号与关注按钮文本字号一致
  ///   （均取 `MiuixTheme.textStyles.button.fontSize`）。
  Widget _buildRelationActionButtons(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final isDark = tokens.isDark;
    final fontSize = MiuixTheme.of(context).textStyles.button.fontSize ?? 17;
    const height = GlobalBackButton.boxSize;
    const radius = height / 2;

    Widget frost(Widget child) {
      return DecoratedBox(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(radius),
          boxShadow: [AppTopBarSurface.floatingShadow(isDark: isDark)],
        ),
        child: MiuixFrostedSurface(
          color: AppTopBarSurface.floatingBarColor(
            tokens.colors,
            isDark: isDark,
          ),
          blurSigma: AppTopBarSurface.blurSigma,
          surfaceAlpha: AppTopBarSurface.floatingSurfaceAlpha(isDark: isDark),
          borderRadius: radius,
          outline: false,
          shadow: false,
          child: child,
        ),
      );
    }

    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        frost(
          MiuixIconButton(
            backgroundColor: AppColors.transparent,
            minWidth: height,
            minHeight: height,
            onPressed: () {
              _copyToClipboard('UID: ${widget.mid}', '用户已选择');
            },
            child: AppTooltip(
              message: '私信',
              child: AppIcon(
                AppIcons.mail(),
                size: fontSize,
                color: biliPink,
              ),
            ),
          ),
        ),
        const SizedBox(width: Style.sm),
        frost(
          // Builder 取关注按钮自身 context：取消关注确认 droplist 锚定到
          // 按钮下方展示。
          Builder(
            builder: (btnContext) => MiuixButton(
              onPressed: _isFollowingUpdating
                  ? null
                  : () => _handleFollowTap(btnContext),
              minWidth: 0,
              minHeight: height,
              cornerRadius: radius,
              insideMargin: const EdgeInsets.symmetric(horizontal: 16),
              // 玻璃胶囊自成底：按钮本体透明，内容统一用官方主题粉。
              colors: const MiuixButtonColors(
                color: AppColors.transparent,
                disabledColor: AppColors.transparent,
                contentColor: biliPink,
                disabledContentColor: AppColors.grey,
              ),
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isFollowingUpdating)
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: AppProgressIndicator(strokeWidth: 2),
                    )
                  else ...[
                    AppIcon(
                      _relationStatus != 0 ? AppIcons.check() : AppIcons.add(),
                      size: fontSize,
                      color: biliPink,
                    ),
                    const SizedBox(width: 4),
                    Text(
                      switch (_relationStatus) {
                        0 => '关注',
                        1 => '悄悄关注',
                        2 => '已关注',
                        4 || 6 => '已互关',
                        128 => '移除黑名单',
                        -10 => '特别关注',
                        _ => '已关注',
                      },
                      style: const TextStyle(fontWeight: FontWeight.w600),
                    ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _buildOverlappingAvatars(List<MemberFollowedUpperItem> items) {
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
                        errorBuilder: (_, _, _) => const ColoredBox(color: AppColors.grey),
                      )
                    : const ColoredBox(color: AppColors.grey),
              ),
            ),
        ],
      ),
    );
  }

  /// 演示模式：自己的空间统计项接入即时编辑（他人空间保持原样）。
  Widget _statWithDemoEdit(
    BuildContext context, {
    required String overrideKey,
    required String title,
    required String label,
    required int? count,
    VoidCallback? onTap,
  }) {
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    if (!isOwner) {
      return _statItem(context, label: label, count: count, onTap: onTap);
    }
    return DemoEditableNumber(
      overrideKey: overrideKey,
      value: count,
      title: title,
      builder: (context, v) => _statItem(
        context,
        label: label,
        count: v?.toInt(),
        onTap: onTap,
      ),
    );
  }

  Widget _statItem(
    BuildContext context, {
    required String label,
    int? count,
    VoidCallback? onTap,
  }) {
    final tokens = AppThemeHost.of(context);
    Widget content = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (count != null)
          Text(
            NumUtils.formatNum(count),
            style: tokens.text.titleMedium?.copyWith(
              fontWeight: FontWeight.bold,
            ),
          )
        else
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 2),
            child: SkeletonLine(width: 36, height: 16),
          ),
        Text(
          label,
          style: TextStyle(
            fontSize: AppFontSizes.bodySmall,
            color: tokens.colors.onSurfaceVariant,
          ),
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

  /// 悬浮毛玻璃胶囊 TAB（与顶栏圆形动作按钮**同一材质口径**）。
  ///
  /// 深浅分档玻璃底（`AppTopBarSurface.floatingBarColor`）×
  /// `floatingSurfaceAlpha` + σ20 backdrop 模糊 + 外置四向悬浮投影；
  /// 外框 42、全圆胶囊，卡片内 / 吸顶浮层 / 稿件排序三处共用，宽度按内容收缩。
  ///
  /// 注：此前一轮曾改为实色底，是把“进入闪屏”误判为 `BackdropFilter`
  /// 首帧采样所致；实际根因是 `ErrorWidget`（见复盘第八节），已在
  /// `_scrollPosition` / `_userCardHeight` 收口修复，故恢复悬浮玻璃材质。
  Widget _buildFrostedTabCapsule({
    required List<String> tabs,
    required int selectedIndex,
    required ValueChanged<int> onSelected,
  }) {
    final tokens = AppThemeHost.of(context);
    final radius = AppTabBar.defaultHeight / 2;
    return DecoratedBox(
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(radius),
        // 与 `FrostedCircleIconButton` 同口径：投影画在毛玻璃裁剪层之外
        // （画在 BackdropFilter 之前会被模糊核采成边缘浸润带）。
        boxShadow: [AppTopBarSurface.floatingShadow(isDark: tokens.isDark)],
      ),
      child: MiuixFrostedSurface(
        color: AppTopBarSurface.floatingBarColor(
          tokens.colors,
          isDark: tokens.isDark,
        ),
        blurSigma: AppTopBarSurface.blurSigma,
        surfaceAlpha: AppTopBarSurface.floatingSurfaceAlpha(
          isDark: tokens.isDark,
        ),
        borderRadius: radius,
        outline: false,
        shadow: false,
        child: Padding(
          padding: const EdgeInsets.symmetric(
            horizontal: Style.sm,
            vertical: Style.xs,
          ),
          child: AppTabStrip(
            tabs: tabs,
            selectedIndex: selectedIndex,
            onSelected: onSelected,
            // 行高 34 + 上下内距 4×2 = 外框 42，与页面 TAB 栏同高。
            railHeight: AppTabBar.defaultHeight - Style.xs * 2,
            wideHeight: AppTabBar.defaultHeight - Style.xs * 2,
            surface: false,
          ),
        ),
      ),
    );
  }

  /// 稿件排序 TAB（最新发布 / 最多播放）。
  Widget _buildVideoOrderTab() {
    return _buildFrostedTabCapsule(
      tabs: [for (final order in ArchiveOrderType.values) order.label],
      selectedIndex: _videoOrder.index,
      onSelected: (index) =>
          _switchVideoOrder(ArchiveOrderType.values[index]),
    );
  }

  /// 投稿视频 Tab（齐次网格排版，支持最新/热门排序切换）
  List<Widget> _buildVideosSlivers() {
    final gridDelegate = Grid.videoCardVDelegate(
      mainAxisExtent: MediaQuery.textScalerOf(context).scale(86),
    );

    return [
        // 排序切换栏 (最新发布 / 最多播放热门)
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Style.safeSpace, Style.sm, Style.safeSpace, 0),
            child: Row(
              children: [
                Text(
                  _navNum?.video != null
                      ? '共 ${_navNum!.video} 支视频'
                      : (_videos.isNotEmpty
                          ? '共 ${_videos.length} 支视频'
                          : '共 -- 支视频'),
                  style: TextStyle(
                    fontSize: AppFontSizes.bodySmall,
                    color: AppThemeHost.of(context).colors.onSurfaceVariant,
                  ),
                ),
                const Spacer(),
                // 排序切换：与页面 TAB 栏同款悬浮毛玻璃胶囊轨道
                // （历史/直播页同口径，与顶栏圆形动作按钮同材质）。
                _buildVideoOrderTab(),
              ],
            ),
          ),
        ),
        if (_videos.isEmpty && _loadingVideos)
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid(
              gridDelegate: gridDelegate,
              delegate: SliverChildBuilderDelegate(
                (context, index) => const VideoCardVSkeleton(),
                childCount: 6,
              ),
            ),
          )
        else if (_videos.isEmpty && !_loadingVideos)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: Text('暂无投稿视频')),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid(
              gridDelegate: gridDelegate,
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index >= _videos.length) return null;
                  if (index == _videos.length - 1) {
                    // 加载更多 - 使用 addPostFrameCallback 避免在 build 中调用 _loadMoreVideos
                    // （同 session_list_section 范式）：_loadMoreVideos 首行即 setState，
                    // 而 SliverChildBuilderDelegate 的 builder 在 layout 阶段被调用，
                    // 直接调用会触发「setState() called during build」断言（Debug 才暴露）。
                    if (!_loadingVideos && !_videoEnd && !_videoFailed) {
                      WidgetsBinding.instance.addPostFrameCallback((_) {
                        if (mounted && !_loadingVideos && !_videoEnd && !_videoFailed) {
                          _loadMoreVideos();
                        }
                      });
                    }
                  }
                  return _buildVideoCard(_videos[index]);
                },
                childCount: _videos.length,
              ),
            ),
          ),
        if (_loadingVideos && _videos.isNotEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: Style.lg),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: AppProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        if (_videoFailed)
          SliverToBoxAdapter(
            child: Center(
              child: MiuixTextButton('加载失败，点击重试', onPressed: () {
                  setState(() => _videoFailed = false);
                  _loadMoreVideos();
                }),
            ),
          ),
    ];
  }

  Widget _buildVideoCard(MemberVideoItem item) {
    final bvid = item.bvid;
    return VideoCardV(
      videoItem: VideoCardData(
        bvid: bvid,
        cover: item.pic,
        title: item.title ?? '',
        duration: item.duration ?? 0,
        playCount: item.play,
        danmakuCount: item.danmaku,
        publishedAt: item.pubdate,
        aid: item.aid,
      ),
      showOwner: false,
      showMenu: false,
      showPublishTime: true,
      enableContextMenu: false,
      onTap: bvid == null
          ? null
          : () => Navigator.push(
                context,
                AppRoute(
                  builder: (_) => VideoDetailPage(bvid: bvid, cover: item.pic),
                ),
              ),
    );
  }

  /// 合集与系列 Tab
  List<Widget> _buildSeasonsSlivers() {
    if (_seasonsSeries.isEmpty && _loadingSeasons) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverList.builder(
            itemCount: 4,
            itemBuilder: (_, _) => const Padding(
              padding: EdgeInsets.only(bottom: Style.md),
              child: VideoCardHSkeleton(
                  coverWidth: 120, coverHeight: 75, inCard: true),
            ),
          ),
        ),
      ];
    }
    if (_seasonsSeries.isEmpty && !_loadingSeasons) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text('暂无创建的合集或系列')),
        ),
      ];
    }

    return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverList.builder(
            itemCount: _seasonsSeries.length,
            itemBuilder: (context, index) {
              if (index == _seasonsSeries.length - 1) {
                _loadMoreSeasons();
              }
              final model = _seasonsSeries[index];
              return _buildSeasonSeriesCard(model);
            },
          ),
        ),
        if (_loadingSeasons && _seasonsSeries.isNotEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: Style.lg),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: AppProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        if (_seasonFailed)
          SliverToBoxAdapter(
            child: Center(
              child: MiuixTextButton('加载失败，点击重试', onPressed: () {
                  setState(() => _seasonFailed = false);
                  _loadMoreSeasons();
                }),
            ),
          ),
    ];
  }

  Widget _buildSeasonSeriesCard(SpaceSsModel model) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final meta = model.meta;
    if (meta == null) return const SizedBox.shrink();

    final isSeason = meta.isSeason;
    final total = meta.total ?? 0;

    return Container(
      margin: const EdgeInsets.only(bottom: Style.md),
      decoration: ShapeDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.25)),
        ),
      ),
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => SeasonSeriesDetailPage(
                mid: widget.mid,
                seasonId: meta.seasonId,
                seriesId: meta.seriesId,
                title: meta.name ?? '合集列表',
                cover: meta.cover,
                description: meta.description,
                total: meta.total,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
        child: Padding(
          padding: const EdgeInsets.all(Style.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // 封面图与角标
              ClipRRect(
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                child: Stack(
                  children: [
                    SizedBox(
                      width: 120,
                      height: 75,
                      child: NetworkImgLayer(
                        src: meta.cover,
                        width: 120,
                        height: 75,
                        borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                      ),
                    ),
                    Positioned(
                      right: 4,
                      bottom: 4,
                      child: PBadge(
                        text: '${isSeason ? '合集' : '系列'}: $total',
                        type: PBadgeType.badge,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(width: Style.md),
              // 标题、更新时间、简介
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meta.name ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    if (meta.ptime != null)
                      Text(
                        '更新于 ${DateFormatUtils.dateFormat(meta.ptime!)}',
                        style: TextStyle(fontSize: AppFontSizes.labelMedium, color: cs.onSurfaceVariant),
                      ),
                    if (meta.description?.isNotEmpty ?? false) ...[
                      const SizedBox(height: 4),
                      Text(
                        meta.description!,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: AppFontSizes.labelMedium, color: cs.onSurfaceVariant),
                      ),
                    ],
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronForward(), size: 20, color: AppColors.grey),
            ],
          ),
        ),
      ),
    );
  }

  /// 动态 Tab（类型筛选条 + 自适应高度瀑布流排版）
  List<Widget> _buildDynamicsSlivers() {
    final filtered = _filteredDynamics;

    return [
        // 动态类型筛选器
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Style.safeSpace, Style.sm, Style.safeSpace, 0),
            child: SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: _DynFilterType.values.map((filter) {
                  final isSelected = _selectedDynFilter == filter;
                  return Padding(
                    padding: const EdgeInsets.only(right: Style.sm),
                    child: AppFilterChip(
                      label: Text(filter.label),
                      selected: isSelected,
                      onSelected: (selected) {
                        if (selected) {
                          setState(() => _selectedDynFilter = filter);
                        }
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
          ),
        ),
        if (filtered.isEmpty && _loadingDynamics)
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverMasonryGrid.extent(
              maxCrossAxisExtent: 440.0,
              mainAxisSpacing: Style.cardSpace,
              crossAxisSpacing: Style.cardSpace,
              childCount: 4,
              itemBuilder: (context, index) => _buildDynamicCardSkeleton(),
            ),
          )
        else if (filtered.isEmpty && !_loadingDynamics)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: 80),
              child: Center(child: Text('暂无该类型动态')),
            ),
          )
        else
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverMasonryGrid.extent(
              maxCrossAxisExtent: 440.0,
              mainAxisSpacing: Style.cardSpace,
              crossAxisSpacing: Style.cardSpace,
              childCount: filtered.length,
              itemBuilder: (context, index) {
                if (index == filtered.length - 1) {
                  _loadMoreDynamics();
                }
                return _buildSpaceDynamicCard(filtered[index]);
              },
            ),
          ),
        if (_loadingDynamics && filtered.isNotEmpty)
          const SliverToBoxAdapter(
            child: Padding(
              padding: EdgeInsets.symmetric(vertical: Style.lg),
              child: Center(
                child: SizedBox(
                  width: 24,
                  height: 24,
                  child: AppProgressIndicator(strokeWidth: 2),
                ),
              ),
            ),
          ),
        if (_dynamicFailed)
          SliverToBoxAdapter(
            child: Center(
              child: MiuixTextButton('动态加载失败，点击重试', onPressed: () {
                  setState(() => _dynamicFailed = false);
                  _loadMoreDynamics();
                }),
            ),
          ),
    ];
  }

  Widget _buildDynamicCardSkeleton() {
    return const MiuixCard(
      child: Padding(
        padding: EdgeInsets.all(Style.md),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          mainAxisSize: MainAxisSize.min,
          children: [
            Row(
              children: [
                SkeletonCircle(radius: 19),
                SizedBox(width: Style.sm),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SkeletonLine(width: 80, height: 14),
                    SizedBox(height: 4),
                    SkeletonLine(width: 50, height: 10),
                  ],
                ),
              ],
            ),
            SizedBox(height: Style.md),
            SkeletonLine(width: double.infinity, height: 14),
            SizedBox(height: 6),
            SkeletonLine(width: 200, height: 14),
          ],
        ),
      ),
    );
  }

  /// 用户空间动态卡片（自适应不同动态类型的高度和内部结构）
  Widget _buildSpaceDynamicCard(DynItemModel item) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final author = item.author;

    return ClipPath(clipper: ShapeBorderClipper(shape: MiuixSquircleBorder(cornerRadius: MiuixCardDefaults.cornerRadius)), child: MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => DynamicDetailPage(item: item),
            ),
          );
        },
        child: Padding(
          padding: const EdgeInsets.all(Style.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisSize: MainAxisSize.min,
            children: [
              // 头部作者与时间
              Row(
                children: [
                  NetworkImgLayer(
                    src: author?.face,
                    width: 38,
                    height: 38,
                    type: 'avatar',
                  ),
                  const SizedBox(width: Style.sm),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Flexible(
                              child: Text(
                                author?.name ?? '',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: tokens.text.titleSmall?.copyWith(
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            if (author?.pubAction?.isNotEmpty ?? false) ...[
                              const SizedBox(width: 4),
                              Text(
                                author!.pubAction!,
                                style: TextStyle(fontSize: AppFontSizes.labelMedium, color: cs.onSurfaceVariant),
                              ),
                            ],
                          ],
                        ),
                        if (item.pubTs != null)
                          Text(
                            DateFormatUtils.dateFormat(item.pubTs!),
                            style: TextStyle(fontSize: AppFontSizes.labelMedium, color: cs.onSurfaceVariant),
                          ),
                      ],
                    ),
                  ),
                ],
              ),
              // 正文富文本
              if (item.text?.isNotEmpty ?? false) ...[
                const SizedBox(height: Style.sm),
                if (item.richTextNodes.isNotEmpty)
                  Text.rich(
                    TextSpan(children: _buildRichSpans(context, item.richTextNodes, cs.primary)),
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.text.bodyMedium,
                  )
                else
                  Text(
                    item.text!,
                    maxLines: 6,
                    overflow: TextOverflow.ellipsis,
                    style: tokens.text.bodyMedium,
                  ),
              ],
              // 动态主体：视频 / 追番 / 图文 / 专栏 / 直播 / 转发
              if (item.isForward && item.orig != null) ...[
                const SizedBox(height: Style.sm),
                _buildForwardContent(context, item.orig!),
              ] else if (item.isVideo && item.archive?.bvid != null) ...[
                const SizedBox(height: Style.sm),
                _buildVideoPreview(context, item.archive!),
              ] else if (item.isPgc && item.pgc != null) ...[
                const SizedBox(height: Style.sm),
                _buildPgcPreview(context, item.pgc!),
              ] else if (item.draw != null && item.draw!.items.isNotEmpty) ...[
                const SizedBox(height: Style.sm),
                _buildDrawGrid(context, item.draw!.items),
              ] else if (item.opus != null) ...[
                const SizedBox(height: Style.sm),
                _buildOpusCard(context, item.opus!),
              ] else if (item.article != null) ...[
                const SizedBox(height: Style.sm),
                _buildArticleCard(context, item.article!),
              ] else if (item.liveRcmd != null) ...[
                const SizedBox(height: Style.sm),
                _buildLiveCard(context, item.liveRcmd!),
              ],
              // 附加商品卡
              if (item.additional?.goodsItems.isNotEmpty ?? false) ...[
                const SizedBox(height: Style.sm),
                _buildGoodsCard(context, item.additional!),
              ],
              // 底部互动行（转发/评论/点赞，均可交互）
              if (item.stat != null) ...[
                const SizedBox(height: Style.sm),
                const MiuixHorizontalDivider(thickness: 0.5),
                const SizedBox(height: Style.xs),
                DynActionBar(
                  item: item,
                  liked: _likedState[item.id],
                  likeCount: _likeCountState[item.id],
                  onChanged: (liked, count) {
                    _likedState[item.id] = liked;
                    _likeCountState[item.id] = count;
                  },
                  onComment: () {
                    Navigator.push(
                      context,
                      AppRoute(
                        builder: (_) => DynamicDetailPage(
                          item: item,
                          focusComment: true,
                        ),
                      ),
                    );
                  },
                ),
              ],
            ],
          ),
        ),
      ),
    ),
      );
  }

  Widget _buildForwardContent(BuildContext context, DynItemModel orig) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final origAuthor = orig.author;

    return MiuixPressable(
      feedbackType: MiuixPressFeedbackType.sink,
      sinkAmount: 0.98,
      onPressed: () {
        Navigator.push(
          context,
          AppRoute(
            builder: (_) => DynamicDetailPage(item: orig),
          ),
        );
      },
      borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
      child: Container(
        width: double.infinity,
        padding: const EdgeInsets.all(Style.md),
        decoration: BoxDecoration(
          color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
          borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
          border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.25)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (origAuthor?.name != null)
              GestureDetector(
                onTap: () {
                  final authorMid = origAuthor?.mid;
                  if (authorMid != null) {
                    Navigator.push(
                      context,
                      AppRoute(builder: (_) => MemberSpacePage(mid: authorMid)),
                    );
                  }
                },
                child: Text(
                  '@${origAuthor?.name}',
                  style: TextStyle(color: cs.primary, fontWeight: FontWeight.w600, fontSize: AppFontSizes.bodyMedium),
                ),
              ),
            if (orig.text?.isNotEmpty ?? false) ...[
              const SizedBox(height: 4),
              Text(
                orig.text!,
                maxLines: 3,
                overflow: TextOverflow.ellipsis,
                style: tokens.text.bodyMedium,
              ),
            ],
            if (orig.isVideo && orig.archive?.bvid != null) ...[
              const SizedBox(height: Style.sm),
              _buildVideoPreview(context, orig.archive!),
            ] else if (orig.draw != null && orig.draw!.items.isNotEmpty) ...[
              const SizedBox(height: Style.sm),
              _buildDrawGrid(context, orig.draw!.items),
            ] else if (orig.opus != null) ...[
              const SizedBox(height: Style.sm),
              _buildOpusCard(context, orig.opus!),
            ],
          ],
        ),
      ),
    );
  }

  Widget _buildVideoPreview(BuildContext context, DynArchive archive) {
    return GestureDetector(
      onTap: () {
        final bvid = archive.bvid;
        if (bvid == null) return;
        Navigator.push(
          context,
          AppRoute(builder: (_) => VideoDetailPage(bvid: bvid, cover: archive.cover)),
        );
      },
      child: ClipRRect(
        borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
        child: Stack(
          children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: NetworkImgLayer(
                src: archive.cover,
                width: double.infinity,
                height: double.infinity,
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              ),
            ),
            Positioned.fill(
              child: Container(
                alignment: Alignment.bottomLeft,
                padding: const EdgeInsets.all(Style.sm),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topCenter,
                    end: Alignment.bottomCenter,
                    colors: [AppColors.transparent, AppColors.black.withValues(alpha: 0.65)],
                  ),
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      archive.title ?? '',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        color: AppColors.white,
                        fontSize: AppFontSizes.bodyMedium,
                        fontWeight: FontWeight.w500,
                      ),
                    ),
                    if (archive.durationText != null || archive.play != null) ...[
                      const SizedBox(height: 4),
                      Row(
                        children: [
                          if (archive.durationText != null)
                            PBadge(text: archive.durationText, type: PBadgeType.duration),
                          if (archive.play != null) ...[
                            const SizedBox(width: 6),
                            AppIcon(AppIcons.viewCount(), size: 12, color: AppColors.white70),
                            const SizedBox(width: 2),
                            Text(
                              NumUtils.formatNum(archive.play),
                              style: const TextStyle(fontSize: AppFontSizes.labelMedium, color: AppColors.white70),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawGrid(BuildContext context, List<DynDrawItem> pics) {
    if (pics.isEmpty) return const SizedBox.shrink();
    final imageUrls = [
      for (final p in pics)
        if (p.src != null && p.src!.isNotEmpty) p.src!,
    ];

    if (pics.length == 1) {
      final item = pics.first;
      final w = item.width ?? 16;
      final h = item.height ?? 9;
      final aspect = (w > 0 && h > 0) ? (w / h).clamp(0.7, 2.0) : 16 / 9;
      return ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 380, maxHeight: 240),
        child: AspectRatio(
          aspectRatio: aspect,
          child: GestureDetector(
            onTap: () {
              if (imageUrls.isNotEmpty) {
                showImageGallery(
                  context,
                  imageUrls: imageUrls,
                  thumbnailUrls: imageUrls,
                  initialIndex: 0,
                );
              }
            },
            child: ClipRRect(
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              child: NetworkImgLayer(
                src: item.src,
                width: double.infinity,
                height: double.infinity,
                borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              ),
            ),
          ),
        ),
      );
    }

    final crossAxisCount = pics.length == 4 ? 2 : (pics.length >= 3 ? 3 : 2);
    final displayPics = pics.take(9).toList();

    return LayoutBuilder(
      builder: (context, constraints) {
        final totalWidth = constraints.maxWidth.isFinite ? constraints.maxWidth : 380.0;
        const spacing = 4.0;
        final rawItemWidth = (totalWidth - spacing * (crossAxisCount - 1)) / crossAxisCount;
        final itemWidth = rawItemWidth.clamp(50.0, 130.0);

        return Wrap(
          spacing: spacing,
          runSpacing: spacing,
          children: displayPics.asMap().entries.map((entry) {
            final idx = entry.key;
            final pic = entry.value;
            return GestureDetector(
              onTap: () {
                if (imageUrls.isNotEmpty) {
                  showImageGallery(
                    context,
                    imageUrls: imageUrls,
                    thumbnailUrls: imageUrls,
                    initialIndex: idx,
                  );
                }
              },
              child: SizedBox(
                width: itemWidth,
                height: itemWidth,
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                  child: NetworkImgLayer(
                    src: pic.src,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                  ),
                ),
              ),
            );
          }).toList(),
        );
      },
    );
  }

  Widget _buildOpusCard(BuildContext context, DynOpus opus) {
    final tokens = AppThemeHost.of(context);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (opus.title?.isNotEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(bottom: 4),
            child: Text(
              opus.title!,
              style: tokens.text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
            ),
          ),
        if (opus.summaryText?.isNotEmpty ?? false)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: Text(
              opus.summaryText!,
              maxLines: 4,
              overflow: TextOverflow.ellipsis,
              style: tokens.text.bodyMedium,
            ),
          ),
        if (opus.pics.isNotEmpty) _buildDrawGrid(context, opus.pics),
        if (opus.video?.bvid != null) ...[
          const SizedBox(height: Style.sm),
          _buildVideoPreview(context, opus.video!),
        ],
      ],
    );
  }

  Widget _buildArticleCard(BuildContext context, DynArticle article) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final cover = article.covers.isNotEmpty ? article.covers.first : null;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
        ),
      ),
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          final id = article.id;
          if (id != null && id > 0) {
            Navigator.push(
              context,
              AppRoute(
                builder: (_) => ArticlePage(
                  id: id.toString(),
                  title: article.title,
                  cover: cover,
                  desc: article.desc,
                ),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(Style.md),
          child: Row(
            children: [
              if (cover?.isNotEmpty ?? false) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                  child: SizedBox(
                    width: 100,
                    height: 70,
                    child: NetworkImgLayer(src: cover, width: 100, height: 70),
                  ),
                ),
                const SizedBox(width: Style.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (article.label?.isNotEmpty ?? false)
                      Padding(
                        padding: const EdgeInsets.only(bottom: 2),
                        child: PBadge(text: article.label!, type: PBadgeType.badge),
                      ),
                    Text(
                      article.title ?? '专栏文章',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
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

  Widget _buildLiveCard(BuildContext context, DynLiveRcmd live) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;

    return Container(
      clipBehavior: Clip.antiAlias,
      decoration: ShapeDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.4),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
          side: BorderSide(color: cs.outlineVariant.withValues(alpha: 0.3)),
        ),
      ),
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          final roomId = live.roomId;
          if (roomId != null && roomId > 0) {
            Navigator.push(
              context,
              AppRoute(
                builder: (_) => LiveRoomPage(
                  roomId: roomId,
                  title: live.title,
                  uname: live.uname,
                  cover: live.cover,
                ),
              ),
            );
          }
        },
        child: Padding(
          padding: const EdgeInsets.all(Style.md),
          child: Row(
            children: [
              if (live.cover?.isNotEmpty ?? false) ...[
                ClipRRect(
                  borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
                  child: Stack(
                    children: [
                      SizedBox(
                        width: 110,
                        height: 70,
                        child: NetworkImgLayer(src: live.cover, width: 110, height: 70),
                      ),
                      Positioned(
                        top: 4,
                        left: 4,
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                          decoration: BoxDecoration(
                            color: AppColors.redAccent,
                            borderRadius: BorderRadius.circular(3),
                          ),
                          child: const Text(
                            'LIVE',
                            style: TextStyle(color: AppColors.white, fontSize: AppFontSizes.caption, fontWeight: FontWeight.bold),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: Style.md),
              ],
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      live.title ?? '正在直播',
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                    ),
                    const SizedBox(height: 4),
                    if (live.watchedShow?.isNotEmpty ?? false)
                      Text(
                        live.watchedShow!,
                        style: TextStyle(fontSize: AppFontSizes.labelMedium, color: cs.onSurfaceVariant),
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

  Widget _buildPgcPreview(BuildContext context, DynPgc pgc) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    final cover = pgc.cover;

    return Container(
      padding: const EdgeInsets.all(Style.sm),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (cover?.isNotEmpty ?? false) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              child: SizedBox(
                width: 90,
                height: 60,
                child: NetworkImgLayer(src: cover, width: 90, height: 60),
              ),
            ),
            const SizedBox(width: Style.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  pgc.title ?? '剧集更新',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.text.titleSmall?.copyWith(fontWeight: FontWeight.w600),
                ),
                if (pgc.badge?.isNotEmpty ?? false)
                  PBadge(text: pgc.badge!, type: PBadgeType.badge),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildGoodsCard(BuildContext context, DynAdditional additional) {
    final item = additional.goodsItems.first;
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;

    return Container(
      padding: const EdgeInsets.all(Style.sm),
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
        border: Border.all(color: cs.outlineVariant.withValues(alpha: 0.25)),
      ),
      child: Row(
        children: [
          if (item.cover?.isNotEmpty ?? false) ...[
            ClipRRect(
              borderRadius: BorderRadius.circular(AppShapes.miuix.tiny.x),
              child: NetworkImgLayer(src: item.cover, width: 36, height: 36),
            ),
            const SizedBox(width: Style.sm),
          ],
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  item.name ?? '商品推荐',
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: tokens.text.bodySmall?.copyWith(fontWeight: FontWeight.w500),
                ),
                if (item.price?.isNotEmpty ?? false)
                  Text(
                    item.price!,
                    style: TextStyle(
                      fontSize: AppFontSizes.labelMedium,
                      color: AppColors.orange700,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  List<InlineSpan> _buildRichSpans(
    BuildContext context,
    List<DynRichTextNode> nodes,
    Color primaryColor,
  ) {
    final spans = <InlineSpan>[];
    for (final node in nodes) {
      final type = node.type ?? '';
      final text = node.text ?? node.origText ?? '';
      if (text.isEmpty) continue;

      if (node.emojiUrl?.isNotEmpty ?? false) {
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 2),
            child: Image.network(
              ImageUtils.thumbnailUrl(node.emojiUrl, type: 'emote'),
              width: 20,
              height: 20,
              cacheWidth: ImageUtils.decodeClamp(20, context, max: 128),
              cacheHeight: ImageUtils.decodeClamp(20, context, max: 128),
              errorBuilder: (_, _, _) => Text(text),
            ),
          ),
        ));
      } else if (type.contains('BV') || (node.rid?.startsWith('BV') ?? false)) {
        final bvid = node.rid ?? (text.startsWith('BV') ? text : null);
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: () {
              if (bvid != null) {
                Navigator.push(context, AppRoute(builder: (_) => VideoDetailPage(bvid: bvid)));
              }
            },
            child: Text(text, style: TextStyle(color: primaryColor, fontWeight: FontWeight.w500)),
          ),
        ));
      } else if (type.contains('AT') || text.startsWith('@')) {
        final mid = int.tryParse(node.rid ?? '');
        spans.add(WidgetSpan(
          alignment: PlaceholderAlignment.middle,
          child: MiuixPressable(
            feedbackType: MiuixPressFeedbackType.sink,
            sinkAmount: 0.98,
            onPressed: () {
              if (mid != null && mid > 0) {
                Navigator.push(context, AppRoute(builder: (_) => MemberSpacePage(mid: mid)));
              }
            },
            child: Text(text, style: TextStyle(color: primaryColor, fontWeight: FontWeight.w500)),
          ),
        ));
      } else {
        spans.add(TextSpan(text: text));
      }
    }
    return spans;
  }

  /// 收藏夹 Tab
  List<Widget> _buildFavSlivers() {
    final gridDelegate = Grid.videoCardVDelegate(
      mainAxisExtent: MediaQuery.textScalerOf(context).scale(76),
    );

    if (_loadingFav && _favFolders.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverGrid(
            gridDelegate: gridDelegate,
            delegate: SliverChildBuilderDelegate(
              (context, index) => const VideoCardVSkeleton(),
              childCount: 4,
            ),
          ),
        ),
      ];
    }
    if (_favFailed) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildPrivacyNotice(_favError ?? '用户未公开收藏夹或暂无收藏',
              onRetry: _loadFavFolders),
        ),
      ];
    }
    if (_favFolders.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text('暂无公开收藏夹')),
        ),
      ];
    }

    return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverGrid(
            gridDelegate: gridDelegate,
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index >= _favFolders.length) return null;
                final item = _favFolders[index];
                return _buildFavFolderCard(item);
              },
              childCount: _favFolders.length,
            ),
          ),
        ),
    ];
  }

  Widget _buildFavFolderCard(FavFolderInfo item) {
    final tokens = AppThemeHost.of(context);
    const shapes = AppShapes.miuix;
    final radius = shapes.medium;

    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => FavDetailPage(folder: item),
            ),
          );
        },
        borderRadius: BorderRadius.all(radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetworkImgLayer(
                    src: item.cover,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: BorderRadius.vertical(top: radius),
                  ),
                  Positioned(
                    right: 6,
                    bottom: 6,
                    child: PBadge(
                      text: '${item.mediaCount} 支内容',
                      type: PBadgeType.duration,
                    ),
                  ),
                  if (!item.isPublic)
                    Positioned(
                      left: 6,
                      top: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.black.withValues(alpha: 0.6),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(AppIcons.lock(), size: 10, color: AppColors.white),
                            SizedBox(width: 2),
                            Text('私密', style: TextStyle(color: AppColors.white, fontSize: AppFontSizes.labelSmall)),
                          ],
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.intro?.isNotEmpty == true
                        ? item.intro!
                        : '创建者: ${item.upper?.name ?? ""}',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSizes.labelMedium,
                      color: tokens.colors.onSurfaceVariant,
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

  /// 追番追剧 Tab
  List<Widget> _buildBangumiSlivers() {
    return [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(Style.safeSpace, Style.sm, Style.safeSpace, 0),
            child: Row(
              children: [
                AppChoiceChip(
                  label: Text('追番 (${_navNum?.bangumi ?? (_bangumiType == 1 ? _bangumiList.length : '')})'),
                  selected: _bangumiType == 1,
                  onSelected: (val) {
                    if (val) _switchBangumiType(1);
                  },
                ),
                const SizedBox(width: Style.sm),
                AppChoiceChip(
                  label: Text('追剧 (${_navNum?.cinema ?? (_bangumiType == 2 ? _bangumiList.length : '')})'),
                  selected: _bangumiType == 2,
                  onSelected: (val) {
                    if (val) _switchBangumiType(2);
                  },
                ),
              ],
            ),
          ),
        ),
        if (_loadingBangumi && _bangumiList.isEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid(
              gridDelegate: Grid.videoCardVDelegate(
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(76),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) => const VideoCardVSkeleton(),
                childCount: 6,
              ),
            ),
          )
        else if (_bangumiFailed)
          SliverToBoxAdapter(
            child: _buildPrivacyNotice(
              _bangumiError ?? '用户隐私设置未公开追番追剧',
              onRetry: _loadInitialBangumi,
            ),
          )
        else if (_bangumiList.isEmpty)
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(vertical: 80),
              child: Center(child: Text(_bangumiType == 1 ? '暂无追番' : '暂无追剧')),
            ),
          )
        else ...[
          SliverPadding(
            padding: const EdgeInsets.all(Style.safeSpace),
            sliver: SliverGrid(
              gridDelegate: Grid.videoCardVDelegate(
                mainAxisExtent: MediaQuery.textScalerOf(context).scale(76),
              ),
              delegate: SliverChildBuilderDelegate(
                (context, index) {
                  if (index >= _bangumiList.length) return null;
                  if (index == _bangumiList.length - 1) {
                    _loadMoreBangumi();
                  }
                  final item = _bangumiList[index];
                  return _buildBangumiCard(item);
                },
                childCount: _bangumiList.length,
              ),
            ),
          ),
          if (_loadingBangumi)
            const SliverToBoxAdapter(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: Style.md),
                child: Center(
                  child: SizedBox(
                    width: 24,
                    height: 24,
                    child: AppProgressIndicator(strokeWidth: 2),
                  ),
                ),
              ),
            ),
        ],
    ];
  }

  Widget _buildBangumiCard(SpaceBangumiItem item) {
    final tokens = AppThemeHost.of(context);
    const shapes = AppShapes.miuix;
    final radius = shapes.medium;

    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: () {
          Navigator.push(
            context,
            AppRoute(
              builder: (_) => BangumiDetailPage(
                seasonId: item.seasonId,
                mediaId: item.mediaId,
              ),
            ),
          );
        },
        borderRadius: BorderRadius.all(radius),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AspectRatio(
              aspectRatio: 16 / 10,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  NetworkImgLayer(
                    src: item.cover,
                    width: double.infinity,
                    height: double.infinity,
                    borderRadius: BorderRadius.vertical(top: radius),
                  ),
                  if (item.badge?.isNotEmpty == true)
                    Positioned(
                      right: 6,
                      top: 6,
                      child: PBadge(
                        text: item.badge!,
                        type: PBadgeType.badge,
                      ),
                    ),
                  if (item.indexShow?.isNotEmpty == true)
                    Positioned(
                      left: 6,
                      bottom: 6,
                      child: PBadge(
                        text: item.indexShow!,
                        type: PBadgeType.duration,
                      ),
                    ),
                ],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(8, 6, 8, 6),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    item.title ?? '',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(fontWeight: FontWeight.w600),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    item.progress?.isNotEmpty == true
                        ? item.progress!
                        : (item.follow != null ? '${NumUtils.formatNum(item.follow)} 系列追番' : ''),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: AppFontSizes.labelMedium,
                      color: tokens.colors.onSurfaceVariant,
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

  /// 已点赞 Tab
  List<Widget> _buildLikedSlivers() {
    final gridDelegate = Grid.videoCardVDelegate(
      mainAxisExtent: MediaQuery.textScalerOf(context).scale(86),
    );

    if (_loadingLiked && _likedVideos.isEmpty) {
      return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverGrid(
            gridDelegate: gridDelegate,
            delegate: SliverChildBuilderDelegate(
              (context, index) => const VideoCardVSkeleton(),
              childCount: 6,
            ),
          ),
        ),
      ];
    }
    if (_likedFailed) {
      return [
        SliverFillRemaining(
          hasScrollBody: false,
          child: _buildPrivacyNotice(
            _likedError ?? 'UP主已设置点赞视频不公开',
            onRetry: _loadLikedVideos,
          ),
        ),
      ];
    }
    if (_likedVideos.isEmpty) {
      return const [
        SliverFillRemaining(
          hasScrollBody: false,
          child: Center(child: Text('暂无公开点赞视频')),
        ),
      ];
    }

    return [
        SliverPadding(
          padding: const EdgeInsets.all(Style.safeSpace),
          sliver: SliverGrid(
            gridDelegate: gridDelegate,
            delegate: SliverChildBuilderDelegate(
              (context, index) {
                if (index >= _likedVideos.length) return null;
                return _buildVideoCard(_likedVideos[index]);
              },
              childCount: _likedVideos.length,
            ),
          ),
        ),
    ];
  }

  /// 隐私保护或受限占位展示卡片
  Widget _buildPrivacyNotice(String message, {VoidCallback? onRetry}) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: Style.xl, vertical: Style.xxl),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(Style.lg),
              decoration: BoxDecoration(
                color: cs.surfaceContainerHighest.withValues(alpha: 0.5),
                shape: BoxShape.circle,
              ),
              child: AppIcon(AppIcons.lockOutline(),
                size: 48,
                color: cs.onSurfaceVariant,
              ),
            ),
            const SizedBox(height: Style.md),
            Text(
              message,
              style: tokens.text.titleSmall?.copyWith(
                color: cs.onSurfaceVariant,
                fontWeight: FontWeight.w600,
              ),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: Style.xs),
            Text(
              '因用户隐私设置，该内容仅空间主人可见',
              style: tokens.text.bodySmall?.copyWith(
                color: cs.onSurfaceVariant,
              ),
              textAlign: TextAlign.center,
            ),
            if (onRetry != null) ...[
              const SizedBox(height: Style.md),
              MiuixButton(onPressed: onRetry, child: Row(mainAxisSize: MainAxisSize.min, children: [AppIcon(AppIcons.refresh(), size: 16), const SizedBox(width: 6), const Text('重试')])),
            ],
          ],
        ),
      ),
    );
  }

  /// 详细资料 Tab
  List<Widget> _buildAboutSlivers(MemberCard? card) {
    final tokens = AppThemeHost.of(context);
    final isOwner = Accounts.main.isLogin && Accounts.main.mid == widget.mid;
    final level = DemoOverrides.choice('profile.level') ??
        card?.level ??
        _cardInfo?.currentLevel;
    final isSenior = card?.levelInfo?.isSeniorMember ?? false;

    return [
      SliverPadding(
        padding: const EdgeInsets.all(Style.safeSpace),
        sliver: SliverList(
          delegate: SliverChildListDelegate.fixed([
        MiuixCard(
          child: Padding(
            padding: const EdgeInsets.all(Style.lg),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('基本信息', style: tokens.text.titleMedium?.copyWith(fontWeight: FontWeight.bold)),
                const SizedBox(height: Style.md),
                _infoRow(
                  'UID',
                  '${widget.mid}',
                  customValue: (isOwner && Pref.demoMode)
                      ? DemoEditableNumber(
                          overrideKey: 'space.uid',
                          value: widget.mid,
                          title: 'UID',
                          builder: (context, v) => AppSelectableText(
                            '${v?.round() ?? widget.mid}',
                            style: const TextStyle(
                                fontSize: AppFontSizes.bodyMedium, fontWeight: FontWeight.w500),
                          ),
                        )
                      : null,
                ),
                _infoRow(
                  '昵称',
                  (isOwner && Pref.demoMode) ? kDemoDisplayName : card?.name,
                ),
                _infoRow('等级', level != null ? 'Lv.$level ${isSenior ? '(硬核会员)' : ''}' : null),
                if (_cardInfo?.currentExp != null)
                  _infoRow('当前经验', '${_cardInfo!.currentExp} / ${_cardInfo!.nextExp ?? 'MAX'}'),
                if (card?.vip?.isVip ?? false)
                  _infoRow('会员状态', card?.vip?.labelText ?? '大会员'),
                if (card?.officialVerify?.isOfficial ?? false)
                  _infoRow('官方认证', card?.officialVerify?.desc ?? card?.officialVerify?.spliceTitle ?? '已认证'),
                if (card?.sign?.isNotEmpty ?? false)
                  _infoRow('个性签名', card!.sign!),
                if (_cardInfo?.archiveCount != null)
                  _infoRow('稿件总数', '${_cardInfo!.archiveCount}'),
                if (_cardInfo?.likeNum != null)
                  _infoRow('获赞总数', NumUtils.formatNum(_cardInfo!.likeNum)),
              ],
            ),
          ),
        ),
          ]),
        ),
      ),
    ];
  }

  Widget _infoRow(String label, String? value, {Widget? customValue}) {
    final tokens = AppThemeHost.of(context);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: Style.xs),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 80,
            child: Text(
              label,
              style: TextStyle(color: tokens.colors.onSurfaceVariant, fontSize: AppFontSizes.bodyMedium),
            ),
          ),
          Expanded(
            child: customValue ??
                (value != null
                    ? AppSelectableText(
                        value,
                        style: const TextStyle(fontSize: AppFontSizes.bodyMedium, fontWeight: FontWeight.w500),
                      )
                    : const Padding(
                        padding: EdgeInsets.only(top: 2),
                        child: SkeletonLine(width: 100, height: 12),
                      )),
          ),
        ],
      ),
    );
  }

  void _copyToClipboard(String text, String tip) {
    Clipboard.setData(ClipboardData(text: text));
    showToast(context, tip);
  }

  Widget _buildError(String? errMsg, VoidCallback onRetry) {
    final tokens = AppThemeHost.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(AppIcons.spaceOffline(), size: 48, color: tokens.colors.onSurfaceVariant),
          const SizedBox(height: Style.lg),
          Text(errMsg ?? '加载失败', style: TextStyle(color: tokens.colors.onSurfaceVariant)),
          const SizedBox(height: Style.xl),
          MiuixButton(onPressed: onRetry, child: const Text('点击重试')),
        ],
      ),
    );
  }
}

/// 空间页分类标签条的吸顶委托：`minExtent == maxExtent == [extent]`。
///
/// 背景不由本委托承担（旧实现用实色 `Container`，会把吸顶处的毛玻璃垫死、
/// 滚动内容从栏后经过时看不到模糊）；改由 [child] 自带的通栏毛玻璃带负责。
class _SliverTabBarDelegate extends SliverPersistentHeaderDelegate {
  _SliverTabBarDelegate({required this.child, required this.extent});

  final Widget child;
  final double extent;

  @override
  double get minExtent => extent;

  @override
  double get maxExtent => extent;

  @override
  Widget build(
    BuildContext context,
    double shrinkOffset,
    bool overlapsContent,
  ) {
    return child;
  }

  @override
  bool shouldRebuild(_SliverTabBarDelegate oldDelegate) {
    return child != oldDelegate.child || extent != oldDelegate.extent;
  }
}
