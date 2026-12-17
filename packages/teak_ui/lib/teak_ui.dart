/// TeakUI：bdFun / AdaptiveTeakUI 设计适配层的 Flutter 移植。
///
/// 阶段0 仅提供设计 Token 与风格契约，组件随 HyperOS 迁移阶段逐步补齐；
/// 与 flutter_miuix 并存，待前端重构完成后再移除过渡依赖。
library;

export 'src/components/components.dart';
export 'src/theme/teak_palette.dart';
export 'src/theme/teak_style.dart';
export 'src/theme/teak_theme.dart';

/// 阶段4A：过渡期**统一出口**——应用侧不再直连 `flutter_miuix`，
/// 全部经本包转出。组件内化完成后移除该 export 与 pubspec 依赖。
export 'package:flutter_miuix/miuix.dart';
