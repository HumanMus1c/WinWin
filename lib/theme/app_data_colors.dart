import 'package:flutter/widgets.dart';

/// 数据语义色：颜色由业务数据/内容类型决定，不随明暗主题角色变化。
///
/// 与 `TeakColorScheme`（主题角色色）和 `AppColors`（绝对色）分开：
/// 这些颜色不参与主题切换，也不应被 `outline` / `surface` 等语义替换。
/// 新增数据色必须先在此登记并注明来源，禁止在页面里直接写 `Color(0x...)`。
abstract final class AppDataColors {
  // ── 消息分类图标（回复 / 艾特 / 点赞 / 系统）──
  static const Color msgReply = Color(0xFF007AFF);
  static const Color msgAt = Color(0xFFFF9500);
  static const Color msgLike = Color(0xFFFF2D55);
  static const Color msgSystem = Color(0xFF30B0C7);

  // ── 等级标识（level_badge / level_icon 共用）──
  static const Color level0 = Color(0xFFC0C0C0);
  static const Color level1 = Color(0xFFC0C0C0);
  static const Color level2 = Color(0xFF8BD29B);
  static const Color level3 = Color(0xFF7BCDEF);
  static const Color level4 = Color(0xFFFEBB8B);
  static const Color level5 = Color(0xFFEE672A);
  static const Color level6 = Color(0xFFF04C49);
  static const Color levelSenior = Color(0xFFFF7A00);

  // ── 粉丝牌预设（会员空间演示 / 直播默认）──
  static const Color medalPink = Color(0xFFFB7299);
  static const Color medalBlue = Color(0xFF5C9CE6);
  static const Color medalTeal = Color(0xFF42B8B0);
  static const Color medalPurple = Color(0xFF9B6BE0);
  static const Color medalGold = Color(0xFFD9A03F);
  static const Color medalRed = Color(0xFFE05E5E);
  static const Color medalDefaultBlue = Color(0xFF5896DE);

  // ── P 徽章高亮（浅 / 深）──
  static const Color pBadgeHighlightLight = Color(0xFFFF7F24);
  static const Color pBadgeHighlightDark = Color(0xFFD66011);

  // ── 官方认证 ──
  static const Color officialPersonalBackground = Color(0xFFFFF3CD);
  static const Color officialPersonalForeground = Color(0xFF7A4B00);
  static const Color officialOrgBackground = Color(0xFFDCEBFF);
  static const Color officialOrgForeground = Color(0xFF174EA6);
  static const Color officialStarPersonal = Color(0xFFFFCC00);
  static const Color officialStarOrg = Color(0xFF40C4FF);

  // ── 视频封面统计 ──
  static const Color coverStatPlay = Color(0xFF8FB4CC);
  static const Color coverStatDanmaku = Color(0xFF9AC4A8);
  static const Color coverStatLike = Color(0xFFD9A8BA);

  // ── 直播 ──
  static const Color liveStatusLiving = Color(0xFF10B981);
  static const Color liveDanmakuName = Color(0xFF67E8F9);

  // ── VIP 徽章默认容器 ──
  static const Color vipBadgeDefault = Color(0xFFFB7299);

  // ── 会员渐变弹幕 ──
  static const Color danmakuVipGradientStart = Color(0xFFDD94DA);
  static const Color danmakuVipGradientEnd = Color(0xFF72B2EA);

  // ── 护眼模式暖色叠加 ──
  static const Color eyeProtectionWarm = Color(0xFFFFB266);
}
