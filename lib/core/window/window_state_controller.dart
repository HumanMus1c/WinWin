import 'dart:async';
import 'dart:ui' show PlatformDispatcher;

import 'package:flutter/widgets.dart';
import 'package:window_manager/window_manager.dart';

import 'package:winwin/core/storage/storage.dart';
import 'package:winwin/core/storage/storage_key.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/core/window/app_exit.dart';
import 'package:winwin/core/window/desktop_fullscreen.dart';
import 'package:winwin/core/window/tray_controller.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/video/desktop_pip.dart';
import 'package:winwin/theme/app_shell_metrics.dart';
import 'package:winwin/ui/components/frosted_bottom_bar.dart';

/// 窗口位置/大小记忆控制器。
///
/// 启动时从持久化存储恢复上次的窗口尺寸、位置与最大化状态；
/// 运行中监听窗口事件，防抖写回（Resize/Move 结束 500ms 后保存）。
///
/// 注意：
/// - PiP 模式下不保存（避免把 480x270 的小窗状态当作用户偏好）；
/// - 最大化状态下只记录标志位，不覆盖常规尺寸/位置。
class WindowStateController with WindowListener {
  WindowStateController._();
  static final WindowStateController instance = WindowStateController._();

  /// 窗口最小尺寸（window_manager 的窗口逻辑像素）。
  ///
  /// - 宽度：单形态策略下恒为 [AppShellMetrics.minWindowWidth]（900），
  ///   保证侧栏 + 宽屏双栏/TAB 布局始终有完整空间；
  /// - 高度：**由侧栏导航项数量推导**——[AppShellMetrics.railMinContentHeight]
  ///   + 标题条占位 + 边框余量，保证最小窗口下左侧 TAB 导航栏完整可见；
  ///   未来自定义导航栏增删 TAB 后调用 [applyMinimumWindowSize] 即自动适配；
  /// - 界面缩放：整树逻辑空间按 [AppearanceNotifier.uiScale] 缩小，最小尺寸
  ///   必须同比例放大，否则缩放后侧栏仍会被窗口底边裁切。
  static Size get minimumWindowSize {
    final scale = AppearanceNotifier.uiScale.value;
    final titleBar = Pref.useNativeTitleBar
        ? _nativeTitleBarAllowance
        : kWindowCaptionHeight;
    return Size(
      AppShellMetrics.minWindowWidth * scale,
      (AppShellMetrics.railMinContentHeight(navDestinations.length) +
              titleBar +
              _windowFrameSlack) *
          scale,
    );
  }

  /// 原生标题栏模式（设置里的逃生舱）的标题条 + 边框经验占位。
  static const double _nativeTitleBarAllowance = 48;

  /// 窗口非客户区边框 / 缩放取整余量，避免「刚好贴底」被边框裁掉一项。
  static const double _windowFrameSlack = 16;

  /// 应用最小窗口尺寸（幂等；导航项数量 / 界面缩放变化后可重复调用）。
  ///
  /// 窗口管理器只在**用户拖拽**时按最小尺寸夹取，已存在的更小窗口不会
  /// 自动增长，故这里主动把当前窗口补到最小尺寸；最大化 / 全屏 / PiP
  /// 状态下不改窗口尺寸。
  static Future<void> applyMinimumWindowSize() async {
    final min = minimumWindowSize;
    await windowManager.setMinimumSize(min);
    if (await windowManager.isMaximized()) return;
    if (DesktopFullscreen.isFullScreen) return;
    if (DesktopPipController.instance.isInPipMode) return;
    final size = await windowManager.getSize();
    final width = size.width < min.width ? min.width : size.width;
    final height = size.height < min.height ? min.height : size.height;
    if (width == size.width && height == size.height) return;
    await windowManager.setSize(Size(width, height));
  }

  bool _listening = false;
  Timer? _saveTimer;

  Size get savedWindowSize {
    final raw = GStorage.setting.get(SettingBoxKey.windowSize);
    final size = _readSize(raw) ?? const Size(1280, 720);
    // 默认尺寸（1280×720）在界面缩放 > 100% 时可能小于最小尺寸，
    // 这里统一向上夹取，避免启动瞬间出现侧栏裁切的一帧。
    final min = minimumWindowSize;
    return Size(
      size.width < min.width ? min.width : size.width,
      size.height < min.height ? min.height : size.height,
    );
  }

  bool get isMaximized =>
      GStorage.setting.get(SettingBoxKey.isWindowMaximized, defaultValue: false) == true;

  /// 挂载窗口事件监听（在窗口初始化并显示后调用，避免初始化干扰）。
  void startListening() {
    if (!_listening) {
      windowManager.addListener(this);
      // 拦截关闭：交由 onWindowClose 决定「最小化到托盘」还是真正退出。
      windowManager.setPreventClose(true);
      // 界面缩放变化会改变整树逻辑空间：同比例重算并应用最小窗口尺寸
      // （未来导航项数量可配置后，数量变化同样调用 applyMinimumWindowSize）。
      AppearanceNotifier.uiScale.addListener(_onUiScaleChanged);
      unawaited(applyMinimumWindowSize());
      _listening = true;
    }
  }

  void _onUiScaleChanged() => unawaited(applyMinimumWindowSize());

  /// 恢复窗口状态并开始监听（需 [GStorage.init] 完成后调用）。
  Future<void> restoreAndListen() async {
    // 保证 windowManager 已初始化（内部幂等）。
    await DesktopPipController.instance.ensureInitialized();
    startListening();

    final box = GStorage.setting;
    final maximized = box.get(SettingBoxKey.isWindowMaximized, defaultValue: false) == true;
    final size = _readSize(box.get(SettingBoxKey.windowSize));
    final position = _readOffset(box.get(SettingBoxKey.windowPosition));
    if (maximized) {
      await windowManager.maximize();
      if (!await windowManager.isVisible()) {
        await windowManager.show();
        await windowManager.focus();
      }
      return;
    }
    if (size != null) {
      await windowManager.setSize(size);
    }
    if (position != null) {
      // 位置越出屏幕（如拔掉外接显示器）时不恢复，使用默认位置。
      final screen = _screenLogicalSize();
      if (screen == null || _onScreen(position, size ?? const Size(1280, 800), screen)) {
        await windowManager.setPosition(position);
      }
    }
    if (!await windowManager.isVisible()) {
      await windowManager.show();
      await windowManager.focus();
    }
  }

  Size? _readSize(dynamic raw) {
    if (raw is List && raw.length >= 2) {
      final w = (raw[0] as num?)?.toDouble() ?? 0;
      final h = (raw[1] as num?)?.toDouble() ?? 0;
      final min = minimumWindowSize;
      if (w >= min.width && h >= min.height) return Size(w, h);
    }
    return null;
  }

  Offset? _readOffset(dynamic raw) {
    if (raw is List && raw.length >= 2) {
      return Offset(
        (raw[0] as num?)?.toDouble() ?? 0,
        (raw[1] as num?)?.toDouble() ?? 0,
      );
    }
    return null;
  }

  Size? _screenLogicalSize() {
    final views = PlatformDispatcher.instance.views;
    if (views.isEmpty) return null;
    final view = views.first;
    return view.physicalSize / view.devicePixelRatio;
  }

  /// 窗口左上角仍留有可见区域即认为在屏幕内。
  bool _onScreen(Offset pos, Size size, Size screen) {
    return pos.dx > -size.width + 100 &&
        pos.dy > -size.height + 100 &&
        pos.dx < screen.width - 100 &&
        pos.dy < screen.height - 100;
  }

  /// 防抖保存常规尺寸/位置（全屏/最大化/PiP 状态下跳过）。
  void _scheduleSave() {
    if (DesktopFullscreen.isFullScreen) return;
    if (DesktopPipController.instance.isInPipMode) return;
    _saveTimer?.cancel();
    _saveTimer = Timer(const Duration(milliseconds: 500), _saveNormalState);
  }

  Future<void> _saveNormalState() async {
    try {
      if (DesktopFullscreen.isFullScreen) return;
      if (await windowManager.isMaximized()) return;
      if (DesktopPipController.instance.isInPipMode) return;
      final size = await windowManager.getSize();
      final position = await windowManager.getPosition();
      await GStorage.setting.put(SettingBoxKey.windowSize, [size.width, size.height]);
      await GStorage.setting.put(
          SettingBoxKey.windowPosition, [position.dx, position.dy]);
    } catch (_) {
      // 保存失败不影响使用，下次调整窗口时重试。
    }
  }

  @override
  void onWindowResized() => _scheduleSave();

  @override
  void onWindowMoved() => _scheduleSave();

  @override
  void onWindowMaximize() {
    _saveTimer?.cancel();
    GStorage.setting.put(SettingBoxKey.isWindowMaximized, true);
  }

  @override
  void onWindowUnmaximize() {
    GStorage.setting.put(SettingBoxKey.isWindowMaximized, false);
    _scheduleSave();
  }

  @override
  void onWindowClose() {
    // 关闭前立即落盘一次（取消未触发的防抖）。
    _saveTimer?.cancel();
    unawaited(_saveNormalState());

    // 「关闭窗口时最小化到托盘」：非托盘菜单触发的真正退出时隐藏窗口
    // （进程保活到托盘）；否则走统一退出流程（对齐上游，绕开引擎 D3D 析构）。
    if (Pref.closeToTray && !TrayController.instance.isReallyExiting) {
      unawaited(windowManager.hide());
      return;
    }
    unawaited(AppExit.exit());
  }
}
