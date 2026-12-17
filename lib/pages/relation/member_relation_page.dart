import 'package:flutter/widgets.dart';
import 'package:teak_ui/teak_ui.dart' show MiuixCard, MiuixPressFeedbackType, MiuixPressable, MiuixButton;

import 'package:winwin/common/widgets/app_scroll_controller.dart';
import 'package:winwin/common/widgets/list_load_footer.dart';
import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/core/account/accounts.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/fan.dart';
import 'package:winwin/http/follow.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/grid.dart';
import 'package:winwin/utils/load_more_gate.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_components.dart';
import 'package:winwin/theme/app_shapes.dart';

/// 关系列表类型：关注列表 / 粉丝列表。
enum RelationType { followings, fans }

/// 推送关系列表页（关注或粉丝）。
void showMemberRelationPage(
  BuildContext context, {
  required RelationType type,
  required int vmid,
}) {
  Navigator.of(context).push(
    AppRoute<void>(
      builder: (_) => MemberRelationPage(type: type, vmid: vmid),
    ),
  );
}

/// 用户关系列表页（关注 / 粉丝）。
///
/// 复用 [FollowHttp.followings] 与 [FanHttp.fans]，二者响应结构一致：
/// `data.list`（每项含 mid/uname/face/sign）+ `data.total`。页码分页。
/// 点击成员跳转 [MemberSpacePage]。
class MemberRelationPage extends StatefulWidget {
  const MemberRelationPage({
    super.key,
    required this.type,
    required this.vmid,
  });

  final RelationType type;
  final int vmid;

  @override
  State<MemberRelationPage> createState() => _MemberRelationPageState();
}

class _MemberRelationPageState extends State<MemberRelationPage> {
  final ScrollController _scrollController = AppScrollController();

  /// 滚动补货门闩：跨过「距底 1 屏」只触发一次。
  final LoadMoreGate _loadGate = LoadMoreGate();
  final List<_RelationMember> _items = [];
  int _page = 1;
  int? _total;
  bool _hasMore = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _scrollController.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  /// 首屏 / 补批后：不足「视口 + 1 屏」时主动补齐下一批（无需等滚动）。
  void _checkAutoLoad() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_hasMore || _loading) return;
      if (!_scrollController.hasClients ||
          !_scrollController.position.hasContentDimensions) {
        return;
      }
      if (!_loadGate.shouldTrigger(_scrollController.position)) return;
      _load();
    });
  }

  void _onScroll() {
    if (!_hasMore || _loading) return;
    if (!_scrollController.hasClients ||
        !_scrollController.position.hasContentDimensions) {
      return;
    }
    if (!_loadGate.shouldTrigger(_scrollController.position)) return;
    _load();
  }

  Future<LoadingState<Map<String, dynamic>>> _fetch() {
    if (widget.type == RelationType.followings) {
      return FollowHttp.followings(vmid: widget.vmid, pn: _page);
    }
    return FanHttp.fans(vmid: widget.vmid, pn: _page);
  }

  Future<void> _load({bool refresh = false}) async {
    if (refresh) {
      _loadGate.reset();
      _page = 1;
      _hasMore = true;
      _items.clear();
    }
    if (!_hasMore) return;

    if (!Accounts.main.isLogin) {
      setState(() {
        _loading = false;
        _error = '请先登录';
      });
      return;
    }

    final res = await _fetch();
    if (!mounted) return;

    switch (res) {
      case Success(:final response):
        final list = (response['list'] as List?) ?? const [];
        final total = response['total'];
        setState(() {
          _loading = false;
          _error = null;
          _items.addAll(
            list.map((e) => _RelationMember.fromJson(e as Map)),
          );
          if (total is int) _total = total;
          _hasMore = _items.length < (_total ?? 0) && list.isNotEmpty;
          _page++;
        });
        _checkAutoLoad();
      case Error(:final errMsg):
        setState(() {
          _loading = false;
          _error = errMsg ?? '加载失败';
        });
      case Loading():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Pref.demoMode
          ? const DemoListSkeleton(coverWidth: 44, coverHeight: 44)
          : _loading && _items.isEmpty
          ? const Center(child: AppProgressIndicator(color: biliPink))
          : _error != null && _items.isEmpty
              ? _buildErrorView()
              : _items.isEmpty
                  ? _buildEmptyView()
                  : AppRefreshIndicator(
                      displacement: 40.0,
                      strokeWidth: 2.5,
                      color: biliPink,
                      onRefresh: () => _load(refresh: true),
                      child: CustomScrollView(
                        controller: _scrollController,
                        physics: const AlwaysScrollableScrollPhysics(),
                        slivers: [
                          SliverPadding(
                            padding: const EdgeInsets.all(Style.safeSpace),
                            sliver: SliverGrid.builder(
                              gridDelegate: Grid.userCardDelegate(
                                maxCrossAxisExtent: 440.0,
                                mainAxisExtent: 76.0,
                              ),
                              itemCount: _items.length,
                              itemBuilder: (context, index) => _RelationCard(
                                member: _items[index],
                                onTap: () => _gotoMember(_items[index]),
                              ),
                            ),
                          ),
                          // 恒高槽位：加载 / 没有更多 / 空白 切换不改变内容总长。
                          SliverToBoxAdapter(
                            child: ListLoadFooter(
                              loading: _hasMore,
                              hasMore: _hasMore,
                            ),
                          ),
                        ],
                      ),
                    ),
    );
  }

  Widget _buildEmptyView() {
    final tokens = AppThemeHost.of(context);
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          AppIcon(AppIcons.people(),
            size: 48,
            color: tokens.colors.onSurfaceVariant,
          ),
          const SizedBox(height: Style.sm),
          Text(
            widget.type == RelationType.followings ? '暂无关注' : '暂无粉丝',
            style: TextStyle(color: tokens.colors.onSurfaceVariant),
          ),
          const SizedBox(height: Style.md),
          MiuixButton(onPressed: () => _load(refresh: true), child: const Text('刷新')),
        ],
      ),
    );
  }

  Widget _buildErrorView() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Text(_error ?? '加载失败'),
          const SizedBox(height: Style.md),
          AppPrimaryButton(onPressed: () => _load(refresh: true), child: const Text('重试')),
        ],
      ),
    );
  }

  void _gotoMember(_RelationMember m) {
    final mid = m.mid;
    if (mid == null || mid <= 0) return;
    Navigator.push(
      context,
      AppRoute(builder: (_) => MemberSpacePage(mid: mid)),
    );
  }
}

/// 单个关系成员卡片（宫格视图：圆角卡片 + 头像 + 名字 + 签名）。
class _RelationCard extends StatelessWidget {
  const _RelationCard({required this.member, required this.onTap});

  final _RelationMember member;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    const shapes = AppShapes.miuix;
    final radius = shapes.medium;

    return MiuixCard(
      child: MiuixPressable(
        feedbackType: MiuixPressFeedbackType.sink,
        sinkAmount: 0.98,
        onPressed: onTap,
        borderRadius: BorderRadius.all(radius),
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
            children: [
              NetworkImgLayer(
                src: member.face,
                width: 48,
                height: 48,
                type: 'avatar',
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      member.uname ?? '未知用户',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.titleSmall?.copyWith(
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      (member.sign?.isNotEmpty ?? false)
                          ? member.sign!
                          : '这个人很神秘',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: tokens.text.bodySmall?.copyWith(
                        color: tokens.colors.onSurfaceVariant,
                      ),
                    ),
                  ],
                ),
              ),
              AppIcon(AppIcons.chevronForward(),
                size: 18,
                color: tokens.colors.onSurfaceVariant.withValues(alpha: 0.6),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// 关系成员数据（关注/粉丝列表项的精简模型）。
///
/// bilibili `/x/relation/followings` 与 `/x/relation/fans` 返回的 list 项
/// 字段名一致：mid / uname / face / sign，但数字字段可能为 String，需安全转换。
class _RelationMember {
  final int? mid;
  final String? uname;
  final String? face;
  final String? sign;

  _RelationMember({this.mid, this.uname, this.face, this.sign});

  factory _RelationMember.fromJson(Map json) {
    int? toInt(dynamic v) {
      if (v == null) return null;
      if (v is int) return v;
      if (v is double) return v.toInt();
      if (v is String) return int.tryParse(v);
      return null;
    }

    String? toStr(dynamic v) {
      if (v == null) return null;
      if (v is String) return v;
      return v.toString();
    }

    return _RelationMember(
      mid: toInt(json['mid'] ?? json['vmid']),
      uname: toStr(json['uname'] ?? json['name']),
      face: toStr(json['face']),
      sign: toStr(json['sign']),
    );
  }
}
