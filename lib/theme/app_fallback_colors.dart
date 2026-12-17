import 'package:flutter/widgets.dart';

/// 启动门禁（资源加载 / 异常兜底）专用色。
///
/// 该页面在主题宿主初始化前后都可能出现，因此不依赖 `TeakColorScheme`；
/// 取值保持迁移前常量，避免启动阶段出现视觉跳变。
abstract final class AppFallbackColors {
  static const Color backgroundDark = Color(0xFF18191C);
  static const Color backgroundLight = Color(0xFFF1F2F5);
  static const Color cardDark = Color(0xFF222429);
  static const Color textMutedDark = Color(0xFF9499A0);
  static const Color textMutedLight = Color(0xFF61666D);
}
