import 'package:flutter/foundation.dart' show ValueNotifier;

import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/storage/storage_pref.dart';

/// 高级材质（玻璃模糊/高光）全局开关。
///
/// 默认开启；关闭后各毛玻璃组件回退为半透明平面（不跑 BackdropFilter），
/// 供低性能设备或用户偏好使用。由 `main.dart` 的 ListenableBuilder 消费，
/// 切换时整壳重建实现热生效。
abstract final class AppMaterialNotifier {
  static final ValueNotifier<bool> advanced = ValueNotifier<bool>(true);

  /// 从持久化存储恢复（bootstrap 完成后调用）。
  static void refresh() {
    advanced.value = Pref.advancedMaterial;
    AppLogger.w('Coverage', 'advancedMaterial=${advanced.value}');
  }

  /// 设置项写入后同步（供设置页 onChanged 调用）。
  static void setAdvanced(bool value) {
    advanced.value = value;
    AppLogger.w('Coverage', 'advancedMaterial=$value');
  }
}
