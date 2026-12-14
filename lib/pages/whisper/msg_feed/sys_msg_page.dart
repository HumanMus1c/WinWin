import 'package:flutter_miuix/miuix.dart' show MiuixBasicComponent, MiuixTextButton;
import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/refresh_indicator.dart';
import 'package:winwin/common/widgets/demo_mask.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/bootstrap.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/http/loading_state.dart';
import 'package:winwin/http/msg.dart';
import 'package:winwin/pages/whisper/msg_feed/msg_feed_page.dart';
import 'package:winwin/theme/colors.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/utils/viewport_load_budget.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_routes.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/core/shell/app_scaffold.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/common/widgets/app_dialog_shell.dart';

/// 「系统消息」入口。
void showSysMsgPage(BuildContext context) {
  Navigator.of(context).push(
    AppRoute<void>(builder: (_) => const SysMsgPage()),
  );
}

class SysMsgPage extends StatefulWidget {
  const SysMsgPage({super.key});

  @override
  State<SysMsgPage> createState() => _SysMsgPageState();
}

class _SysMsgPageState extends State<SysMsgPage> {
  final List<Map<String, dynamic>> _items = [];
  int? _cursor;
  bool _hasMore = true;
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load({bool refresh = false}) async {
    // 项目约定：触碰网络前等待 bootstrap（幂等），防 dio 未初始化。
    await ensureBootstrap();
    if (refresh) {
      _cursor = null;
      _hasMore = true;
      _items.clear();
      setState(() => _loading = true);
    }
    if (!_hasMore) return;
    // 视口预算：系统消息行高约 76，冷启动首批最多 2 屏、滚动补批最多 1 屏。
    final visibleRows = ViewportLoadBudget.visibleRows(
      viewportExtent: ViewportLoadBudget.viewportExtentOf(null, reservedHeight: 120),
      rowExtent: 76,
    );
    final firstPage = refresh || _cursor == null;
    final pageSize = ViewportLoadBudget.capRequestItems(
      fallback: 20,
      visibleItems: visibleRows,
      firstPage: firstPage,
    );
    final res = await MsgHttp.msgFeedNotify(cursor: _cursor, pageSize: pageSize);
    if (!mounted) return;
    switch (res) {
      case Success(:final response):
        final items = response ?? const <Map<String, dynamic>>[];
        setState(() {
          _loading = false;
          _error = null;
          _items.addAll(items);
          _hasMore = items.length >= pageSize;
          _cursor = items.isNotEmpty
              ? (items.last['cursor'] as num?)?.toInt()
              : _cursor;
        });
        // 首屏标记已读（取最早一条的 cursor）。
        if (refresh && items.isNotEmpty) {
          final firstCursor = (items.first['cursor'] as num?)?.toInt();
          if (firstCursor != null) {
            MsgHttp.msgSysUpdateCursor(firstCursor);
          }
        }
      case Error(:final errMsg):
        setState(() {
          _loading = false;
          _error = errMsg ?? '加载失败';
        });
      case Loading():
        break;
    }
  }

  Future<void> _delete(int index) async {
    final item = _items[index];
    final res = await MsgHttp.delSysMsg(item['id']);
    if (!mounted) return;
    switch (res) {
      case Success():
        setState(() => _items.removeAt(index));
        showToast(context, '已删除', duration: const Duration(seconds: 1));
      case Error(:final errMsg):
        showToast(context, errMsg ?? '删除失败');
      case Loading():
        break;
    }
  }

  @override
  Widget build(BuildContext context) {
    return AppScaffold(
      body: Pref.demoMode
          ? const DemoListSkeleton(coverWidth: 40, coverHeight: 40)
          : _loading && _items.isEmpty
          ? const Center(child: AppProgressIndicator(color: biliPink))
          : _error != null && _items.isEmpty
              ? MsgFeedErrorView(error: _error!, onRetry: () => _load(refresh: true))
              : AppRefreshIndicator(
                  displacement: 40.0,
                  strokeWidth: 2.5,
                  color: biliPink,
                  onRefresh: () => _load(refresh: true),
                  child: ListView.builder(
                    itemCount: _items.length + 1,
                    itemBuilder: (context, index) {
                      if (index == _items.length) {
                        if (_hasMore) {
                          _load();
                          return const Padding(
                            padding: EdgeInsets.all(Style.md),
                            child: Center(
                              child: AppProgressIndicator(
                                strokeWidth: 2,
                                color: biliPink,
                              ),
                            ),
                          );
                        }
                        return _items.isEmpty
                            ? const MsgFeedEmptyView()
                            : const SizedBox.shrink();
                      }
                      return _SysMsgTile(
                        item: _items[index],
                        onDelete: () => _delete(index),
                      );
                    },
                  ),
                ),
    );
  }
}

class _SysMsgTile extends StatelessWidget {
  const _SysMsgTile({required this.item, required this.onDelete});

  final Map<String, dynamic> item;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final tokens = AppThemeHost.of(context);
    final title = item['title']?.toString() ?? '';
    final content = item['content']?.toString() ?? '';
    final timeAt = item['time_at']?.toString() ?? '';
    return GestureDetector(
      onLongPress: () => _confirmDelete(context),
      child: MiuixBasicComponent(
        insideMargin: const EdgeInsets.symmetric(
          horizontal: Style.safeSpace,
          vertical: Style.xs,
        ),
        content: [
          if (title.isNotEmpty)
            Text(
              title,
              style: tokens.text.titleSmall,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          if (content.isNotEmpty)
            Text(content, style: tokens.text.bodyMedium),
          if (timeAt.isNotEmpty)
            Padding(
              padding: const EdgeInsets.only(top: 2),
              child: Text(
                timeAt,
                style: tokens.text.bodySmall
                    ?.copyWith(color: tokens.colors.onSurfaceVariant),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _confirmDelete(BuildContext context) async {
    final ok = await showAppDialog<bool>(
      context: context,
      builder: (ctx) => AppAlertDialog(
        title: const Text('删除该通知？'),
        actions: [
          MiuixTextButton('取消', onPressed: () => Navigator.pop(ctx, false)),
          MiuixTextButton('删除', onPressed: () => Navigator.pop(ctx, true)),
        ],
      ),
    );
    if (ok == true) onDelete();
  }
}
