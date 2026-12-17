import 'package:flutter/widgets.dart';

/// 播放器 / 弹幕 / 媒体覆盖层专用色。
///
/// 这些颜色压在视频纹理或媒体控件上，不参与 HyperOS 主题角色切换：
/// 保留在独立 Token 中，避免和 `TeakColorScheme` / `AppDataColors` 混用。
abstract final class AppMediaColors {
  /// 播放器底部轻柔渐进压暗（~60% 黑）。
  static const Color playerOverlayStrong = Color(0x99000000);

  /// 播放器底部渐进压暗（~45% 黑）。
  static const Color playerOverlayBottom = Color(0x73000000);

  /// 播放器中部微弱过渡暗色（~16% 黑）。
  static const Color playerOverlayMid = Color(0x28000000);

  /// 播放器控件深色底（demo chrome）。
  static const Color playerChromeDark = Color(0xF2141414);

  /// 播放器控件面板深色底。
  static const Color playerPanelDark = Color(0xF0181818);

  /// 播放器进度滑块光晕。
  static const Color playerAccentGlow = Color(0x3300AEEC);

  /// Canvas 弹幕描边渐变。
  static const Color danmakuStrokePink = Color(0xFFF2509E);
  static const Color danmakuStrokeBlue = Color(0xFF308BCD);

  /// 直播间半透明压暗层。
  static const Color liveOverlay = Color(0xE61E1E1E);
}
