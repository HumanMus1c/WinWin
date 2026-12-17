import 'package:teak_ui/teak_ui.dart' show MiuixHorizontalDivider, MiuixIconButton, MiuixButton;
import 'package:cupertino_ui/cupertino_ui.dart'
    show cupertinoDesktopTextSelectionHandleControls;
import 'package:flutter/widgets.dart';

import 'package:winwin/theme/app_shapes.dart';
import 'package:flutter/services.dart';

import 'package:winwin/common/widgets/comment/comment_input_bar.dart';
import 'package:winwin/common/widgets/comment/reply_content_view.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/common/widgets/image/image_gallery_viewer.dart';
import 'package:winwin/common/widgets/image/network_img_layer.dart';
import 'package:winwin/common/widgets/miuix_context_menu.dart';
import 'package:winwin/core/account/login_guard.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/article.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/video.dart';
import 'package:winwin/models/video/reply_item.dart';
import 'package:winwin/pages/member/member_space_page.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/num_utils.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';
import 'package:winwin/theme/app_typography.dart';

/// 专栏文章阅读页面。
///
/// 特性：
/// - 展示专栏封面、标题、UP 主信息与阅读互动统计；
/// - 正文文本自由选中文本、小标题排版、插图渲染；
/// - 点击任意正文插图直接唤起 [showImageGallery] 多图画廊并支持左右滑动切换；
/// - 底部内嵌加载专栏专属评论流（B站 type: 12 专栏评论）。
class ArticlePage extends StatefulWidget {
  const ArticlePage({
    super.key,
    required this.id,
    this.title,
    this.cover,
    this.desc,
  });

  /// 专栏文章 ID（支持带 'cv' 或纯数字）。
  final String id;
  final String? title;
  final String? cover;
  final String? desc;

  @override
  State<ArticlePage> createState() => _ArticlePageState();
}

class _ArticlePageState extends State<ArticlePage> {
  LoadingState<ArticleDetailModel> _state = LoadingState.loading();
  final List<ReplyItemModel> _replies = [];
  bool _loadingReplies = false;
  bool _repliesLoaded = false;

  final TextEditingController _commentCtrl = TextEditingController();
  final FocusNode _commentFocus = FocusNode();
  bool _sendingComment = false;

  String get _cleanId =>
      widget.id.toLowerCase().replaceAll(RegExp(r'^cv'), '');

  @override
  void initState() {
    super.initState();
    _loadArticle();
  }

  @override
  void dispose() {
    _commentCtrl.dispose();
    _commentFocus.dispose();
    super.dispose();
  }

  Future<void> _loadArticle() async {
    setState(() => _state = LoadingState.loading());
    await ensureBootstrap();

    final res = await ArticleHttp.articleView(cvId: _cleanId);
    if (!mounted) return;

    setState(() => _state = res);
    if (res is Success) {
      _loadReplies();
    }
  }

  Future<void> _loadReplies() async {
    final numericId = int.tryParse(_cleanId);
    if (numericId == null || numericId <= 0) return;

    setState(() => _loadingReplies = true);
    final res = await VideoHttp.replyMain(
      oid: numericId,
      type: 12, // 12 为 B站专栏评论区业务类型
      ps: ViewportLoadBudget.pageSizeFor(
        fallback: 20,
        rowExtent: 96,
        reservedHeight: 220,
        firstPage: true,
      ),
    );

    if (!mounted) return;
    if (res case Success(:final response)) {
      setState(() {
        _replies.addAll(response.replies);
        _repliesLoaded = true;
        _loadingReplies = false;
      });
    } else {
      setState(() {
        _repliesLoaded = true;
        _loadingReplies = false;
      });
    }
  }

  /// 发送一级评论（type=12 专栏评论）。
  Future<void> _sendComment() async {
    final message = _commentCtrl.text.trim();
    if (message.isEmpty || _sendingComment) return;
    final numericId = int.tryParse(_cleanId);
    if (numericId == null || numericId <= 0) return;
    if (!await LoginGuard.requireLogin(context)) return;
    if (!mounted) return;

    setState(() => _sendingComment = true);
    final res = await VideoHttp.replyAdd(
      oid: numericId,
      message: message,
      type: 12,
    );
    if (!mounted) return;
    setState(() => _sendingComment = false);
    switch (res) {
      case Success(:final response):
        setState(() {
          _replies.insert(0, response);
          _repliesLoaded = true;
        });
        _commentCtrl.clear();
        _toast('发送成功');
      case Error(:final errMsg):
        _toast(errMsg ?? '发送失败');
      case Loading():
        break;
    }
  }

  void _toast(String msg) {
    showToast(context, msg, duration: const Duration(seconds: 2));
  }

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final cs = tokens.colors;

    return AppScaffold(
      actions: [
        MiuixIconButton(

          onPressed: _loadArticle,

          child: AppTooltip(message: '重新加载', child: AppIcon(AppIcons.refresh())),
        ),
        MiuixIconButton(

          onPressed: () {
            Clipboard.setData(
              ClipboardData(text: 'https://www.bilibili.com/read/cv$_cleanId'),
            );
            showToast(
              context,
              '已复制专栏文章链接',
              duration: const Duration(seconds: 1),
            );
          },

          child: AppTooltip(message: '复制专栏链接', child: AppIcon(AppIcons.copy())),
        ),
        const SizedBox(width: 8),
      ], 
      body: Pref.demoMode
          ? const DemoListSkeleton()
          : switch (_state) {
        Loading() => Center(
              child: AppProgressIndicator(color: cs.primary),
            ),
        Error(:final errMsg) => Center(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(errMsg ?? '专栏内容加载失败'),
                const SizedBox(height: Style.md),
                MiuixButton(onPressed: _loadArticle, child: const Text('重试')),
              ],
            ),
          ),
        Success(:final response) => Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(child: _buildArticleContent(response, cs, tokens)),
              // 输入栏与正文居中列（maxWidth 860）对齐，不再横向撑满全屏。
              Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 860),
                  child: CommentInputBar(
                    controller: _commentCtrl,
                    focusNode: _commentFocus,
                    sending: _sendingComment,
                    onSend: _sendComment,
                  ),
                ),
              ),
            ],
          ),
      },
    );
  }

  Widget _buildArticleContent(
    ArticleDetailModel article,
    AppPalette cs,
    AppTokens tokens,
  ) {
    final allImages = article.imageUrls;

    return LayoutBuilder(
      builder: (context, constraints) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 860),
          // Center/ConstrainedBox 只提供宽松高度约束，CustomScrollView 会因
          // 高度无界而空白/溢出；以 SizedBox 锁紧可用高度，保证滚动视口有界。
          child: SizedBox(
            height: constraints.hasBoundedHeight
                ? constraints.maxHeight
                : null,
            child: SelectableRegion(
              // Handle 版控件（混入 TextSelectionHandleControls）：右键菜单
              // 走 contextMenuBuilder（Miuix 化）；非 Handle 版会绕过构建器、
              // 回退到控件自带默认工具栏（迁移机制，见补丁#2 复盘）。
              selectionControls: cupertinoDesktopTextSelectionHandleControls,
              contextMenuBuilder: buildMiuixTextSelectionContextMenu,
          child: Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: Style.lg,
              vertical: Style.md,
            ),
            child: CustomScrollView(
              slivers: [
              // 封面大图（若有）
              if (article.bannerUrl != null && article.bannerUrl!.isNotEmpty)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: const EdgeInsets.only(bottom: Style.lg),
                    child: ClipRRect(
                      borderRadius: BorderRadius.circular(AppShapes.miuix.small.x),
                      child: AspectRatio(
                        aspectRatio: 16 / 9,
                        child: NetworkImgLayer(
                          src: article.bannerUrl,
                          width: double.infinity,
                          height: double.infinity,
                        ),
                      ),
                    ),
                  ),
                ),

              // 文章大标题
              SliverToBoxAdapter(
                child: Text(
                  article.title ?? widget.title ?? '',
                  style: tokens.text.headlineSmall?.copyWith(
                    fontWeight: FontWeight.bold,
                    height: 1.35,
                  ),
                ),
              ),

              // UP 主信息与发表时间
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.symmetric(vertical: Style.md),
                  child: Row(
                    children: [
                      GestureDetector(
                        onTap: () {
                          if (article.authorMid != null) {
                            Navigator.push(
                              context,
                              AppRoute(
                                builder: (_) =>
                                    MemberSpacePage(mid: article.authorMid!),
                              ),
                            );
                          }
                        },
                        child: NetworkImgLayer(
                          src: article.authorFace,
                          width: 40,
                          height: 40,
                          type: 'avatar',
                        ),
                      ),
                      const SizedBox(width: Style.sm),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              article.authorName ?? 'UP 主',
                              style: tokens.text.titleSmall?.copyWith(
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                            if (article.pubTime != null && article.pubTime! > 0)
                              Text(
                                _formatTime(article.pubTime!),
                                style: tokens.text.labelSmall?.copyWith(
                                  color: cs.onSurfaceVariant,
                                ),
                              ),
                          ],
                        ),
                      ),
                      // 阅读量与点赞数
                      if (article.viewCount != null) ...[
                        AppIcon(AppIcons.eye(), size: 14, color: cs.onSurfaceVariant),
                        const SizedBox(width: 3),
                        Text(
                          NumUtils.formatNum(article.viewCount),
                          style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
                        ),
                        const SizedBox(width: 12),
                      ],
                      if (article.likeCount != null) ...[
                        AppIcon(AppIcons.like(), size: 14, color: cs.onSurfaceVariant),
                        const SizedBox(width: 3),
                        Text(
                          NumUtils.formatNum(article.likeCount),
                          style: TextStyle(fontSize: AppFontSizes.bodySmall, color: cs.onSurfaceVariant),
                        ),
                      ],
                    ],
                  ),
                ),
              ),

              SliverToBoxAdapter(
                child: MiuixHorizontalDivider(
                  thickness: 0.5,
                  color: cs.outlineVariant,
                ),
              ),
              const SliverToBoxAdapter(child: SizedBox(height: Style.md)),

              // 正文段落与插图
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (context, index) {
                    final p = article.paragraphs[index];
                    switch (p.type) {
                      case ArticleParagraphType.header:
                        return Padding(
                          padding: const EdgeInsets.only(top: 18, bottom: 8),
                          child: Text(
                            p.text ?? '',
                            style: tokens.text.titleMedium?.copyWith(
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        );
                      case ArticleParagraphType.image:
                        final imgUrl = p.imageUrl;
                        if (imgUrl == null || imgUrl.isEmpty) {
                          return const SizedBox.shrink();
                        }
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 10),
                          child: Center(
                            child: GestureDetector(
                              onTap: () {
                                final initialIdx = allImages.indexOf(imgUrl);
                                showImageGallery(
                                  context,
                                  imageUrls: allImages,
                                  thumbnailUrls: allImages,
                                  initialIndex: initialIdx >= 0 ? initialIdx : 0,
                                );
                              },
                              child: MouseRegion(
                                cursor: SystemMouseCursors.click,
                                child: ClipRRect(
                                  borderRadius:
                                      BorderRadius.circular(AppShapes.miuix.tiny.x),
                                  child: ConstrainedBox(
                                    constraints: const BoxConstraints(
                                      maxHeight: 520,
                                    ),
                                    child: NetworkImgLayer(
                                      src: imgUrl,
                                      width: double.infinity,
                                      height: 360,
                                      fit: BoxFit.contain,
                                    ),
                                  ),
                                ),
                              ),
                            ),
                          ),
                        );
                      case ArticleParagraphType.text:
                        return Padding(
                          padding: const EdgeInsets.symmetric(vertical: 6),
                          child: Text(
                            p.text ?? '',
                            style: tokens.text.bodyMedium?.copyWith(
                              fontSize: AppFontSizes.titleSmall,
                              height: 1.8,
                              letterSpacing: 0.2,
                            ),
                          ),
                        );
                    }
                  },
                  childCount: article.paragraphs.length,
                ),
              ),

              // 底部间隔与评论区分割线
              SliverToBoxAdapter(
                child: Padding(
                  padding: EdgeInsets.symmetric(vertical: Style.xl),
                  child: MiuixHorizontalDivider(thickness: 0.5, color: cs.outlineVariant),
                ),
              ),

              // 评论区标题
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.only(bottom: Style.md),
                  child: Row(
                    children: [
                      AppIcon(AppIcons.comment(), size: 18),
                      const SizedBox(width: 6),
                      Text(
                        '评论区 ${article.replyCount != null ? '(${NumUtils.formatNum(article.replyCount)})' : ''}',
                        style: tokens.text.titleSmall?.copyWith(
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ],
                  ),
                ),
              ),

              // 评论列表
              if (_loadingReplies)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(Style.lg),
                    child: Center(child: AppProgressIndicator(color: cs.primary)),
                  ),
                )
              else if (_replies.isEmpty && _repliesLoaded)
                SliverToBoxAdapter(
                  child: Padding(
                    padding: EdgeInsets.all(Style.xl),
                    child: Center(
                      child: Text('暂无评论，来发表第一条评论吧~',
                          style: TextStyle(color: cs.onSurfaceVariant)),
                    ),
                  ),
                )
              else
                SliverList(
                  delegate: SliverChildBuilderDelegate(
                    (context, index) {
                      final reply = _replies[index];
                      final member = reply.member;

                      return Padding(
                        padding: const EdgeInsets.symmetric(vertical: Style.sm),
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            GestureDetector(
                              onTap: () {
                                final mid = member?.mid;
                                if (mid != null && mid > 0) {
                                  Navigator.push(
                                    context,
                                    AppRoute(
                                      builder: (_) => MemberSpacePage(mid: mid),
                                    ),
                                  );
                                }
                              },
                              child: NetworkImgLayer(
                                src: member?.avatar,
                                width: 34,
                                height: 34,
                                type: 'avatar',
                              ),
                            ),
                            const SizedBox(width: Style.sm),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    member?.uname ?? 'B站用户',
                                    style: tokens.text.bodySmall?.copyWith(
                                      fontWeight: FontWeight.w600,
                                      color: cs.onSurfaceVariant,
                                    ),
                                  ),
                                  const SizedBox(height: 3),
                                  ReplyContentView(
                                    content: reply.content,
                                    textStyle: tokens.text.bodyMedium?.copyWith(
                                      height: 1.4,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      if (reply.ctime != null)
                                        Text(
                                          _formatTime(reply.ctime!),
                                          style: TextStyle(
                                            fontSize: AppFontSizes.labelMedium,
                                            color: cs.onSurfaceVariant.withValues(alpha: 0.7),
                                          ),
                                        ),
                                      const Spacer(),
                                      if (reply.like != null && reply.like! > 0) ...[
                                        AppIcon(AppIcons.like(),
                                          size: 12,
                                          color: cs.onSurfaceVariant,
                                        ),
                                        const SizedBox(width: 3),
                                        Text(
                                          NumUtils.formatNum(reply.like),
                                          style: TextStyle(
                                            fontSize: AppFontSizes.labelMedium,
                                            color: cs.onSurfaceVariant,
                                          ),
                                        ),
                                      ],
                                    ],
                                  ),
                                  const SizedBox(height: 6),
                                  MiuixHorizontalDivider(
                                    thickness: 0.3,
                                    color: cs.outlineVariant,
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      );
                    },
                    childCount: _replies.length,
                  ),
                ),

              const SliverToBoxAdapter(child: SizedBox(height: 60)),
            ],
          ),
        ),
            ),
          ),
        ),
      ),
    );
  }

  static String _formatTime(int ts) {
    if (ts <= 0) return '';
    final dt = DateTime.fromMillisecondsSinceEpoch(ts * 1000);
    final now = DateTime.now();
    final diff = now.difference(dt);
    if (diff.isNegative || diff.inMinutes < 1) return '刚刚';
    if (diff.inMinutes < 60) return '${diff.inMinutes}分钟前';
    if (diff.inHours < 24) return '${diff.inHours}小时前';
    if (diff.inDays < 30) return '${diff.inDays}天前';
    return '${dt.year}-${dt.month.toString().padLeft(2, '0')}-${dt.day.toString().padLeft(2, '0')}';
  }
}
