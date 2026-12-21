import 'dart:math' as math;

import 'package:flutter/widgets.dart';

/// 设置页「内容不足一屏时整体垂直居中、超出时正常滚动」的滚动体。
///
/// 用 [SingleChildScrollView] + [ConstrainedBox] 的 minHeight 实现，
/// 而不是 `SliverFillRemaining(hasScrollBody: false)`：后者在布局期会查询
/// 子树的**最大固有高度**，而设置行内含 `LayoutBuilder`（行内分段栏 / 滑块），
/// 固有尺寸查询会直接断言失败。
class SettingCenteredScrollBody extends StatelessWidget {
  const SettingCenteredScrollBody({
    super.key,
    required this.child,
    this.padding = EdgeInsets.zero,
    this.scrollKey,
  });

  final Widget child;
  final EdgeInsets padding;

  /// 滚动位置复位用 key（切换设置分类时换 key 即回到顶部）。
  final Key? scrollKey;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (context, constraints) {
        final minHeight =
            math.max(0.0, constraints.maxHeight - padding.vertical);
        return SingleChildScrollView(
          key: scrollKey,
          padding: padding,
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: minHeight),
            child: Center(child: child),
          ),
        );
      },
    );
  }
}
