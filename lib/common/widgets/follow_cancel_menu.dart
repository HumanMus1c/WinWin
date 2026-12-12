import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart';

import 'package:winwin/common/widgets/miuix_popup_menu.dart';
import 'package:winwin/theme/app_colors.dart';
import 'package:winwin/theme/app_icons.dart';

/// 关注 / 追番的「取消」二次确认 droplist。
///
/// 产品约定（2026-12-12）：
/// - 未关注 / 未追番：点击按钮直接关注 / 追番，不弹确认；
/// - 已关注 / 已追番：点击按钮在**按钮下方**弹出本 droplist，仅点击其中的
///   「取消关注 / 取消追番」项才真正执行，防止误触取关。
///
/// 弹层与全站 Miuix 下拉菜单同源（[showMiuixPopupMenuAt]）：毛玻璃材质、
/// 180ms 淡入缩放下浮动效、点击外部 / Esc 收起；下方空间不足时自动上翻。
void showFollowCancelMenu({
  required BuildContext triggerContext,
  required String cancelLabel,
  required VoidCallback onConfirm,
}) {
  final box = triggerContext.findRenderObject();
  if (box is! RenderBox || !box.hasSize) return;

  showMiuixPopupMenuAt(
    context: triggerContext,
    // 锚定触发按钮自身矩形：展开位置优先在其下方（贴按钮右缘对齐）。
    anchorRect: box.localToGlobal(Offset.zero) & box.size,
    title: '确定要$cancelLabel吗？',
    entries: [
      MiuixDropdownEntry(
        items: [
          MiuixDropdownItem(
            text: cancelLabel,
            icon: AppIcon(AppIcons.heartBroken(), color: AppColors.red),
            onClick: onConfirm,
          ),
        ],
      ),
    ],
  );
}
