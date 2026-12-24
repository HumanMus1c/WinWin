import 'package:teak_ui/teak_ui.dart';
import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/demo_editable.dart';
import 'package:winwin/common/widgets/level_icon.dart';
import 'package:winwin/core/demo/demo_overrides.dart';
import 'package:winwin/core/storage/storage_pref.dart';
import 'package:winwin/utils/num_utils.dart';
import 'package:winwin/theme/app_data_colors.dart';
import 'package:winwin/theme/app_typography.dart';
import 'package:winwin/theme/app_shapes.dart';

export 'package:winwin/common/widgets/level_icon.dart';

/// B 站等级对应颜色。
abstract final class LevelColors {
  static const Color lv0 = AppDataColors.level0;
  static const Color lv1 = AppDataColors.level1;
  static const Color lv2 = AppDataColors.level2;
  static const Color lv3 = AppDataColors.level3;
  static const Color lv4 = AppDataColors.level4;
  static const Color lv5 = AppDataColors.level5;
  static const Color lv6 = AppDataColors.level6;
  static const Color senior = AppDataColors.levelSenior;

  static Color forLevel(int level, {bool isSenior = false}) {
    if (isSenior) return senior;
    return switch (level) {
      0 => lv0,
      1 => lv1,
      2 => lv2,
      3 => lv3,
      4 => lv4,
      5 => lv5,
      6 => lv6,
      _ => lv6,
    };
  }
}

/// 用户等级徽章组件（Lv.0 ~ Lv.6 + 硬核会员）。
///
/// 采用哔哩哔哩官方 Canvas 矢量绘制设计（对齐 PiliPlus 与官方 App）：
/// - 官方液晶数码字模；
/// - 官方切角背景与阶梯色彩（Lv0/1 银灰、Lv2 浅绿、Lv3 晴蓝、Lv4 暖黄、Lv5 亮橙、Lv6 鲜红）；
/// - 硬核会员闪电标识（⚡）。
class LevelBadge extends StatelessWidget {
  const LevelBadge({
    super.key,
    required this.level,
    this.isSenior = false,
    this.height,
    this.fontSize,
  });

  final int level;
  final bool isSenior;
  final double? height;
  final double? fontSize;

  @override
  Widget build(BuildContext context) {
    final effectiveHeight = height ?? 13.0;
    return UserLevel(
      level,
      height: effectiveHeight,
      flash: isSenior,
    );
  }
}

/// 用户经验进度条组件（当前经验 / 升级经验）。
///
/// 单轨视觉规范（阶段5d-L4-2）：
/// - **Material 3**：4dp 标准 M3 进度指示器，带细边框与 M3 surfaceContainerHighest 背景；
/// - **Miuix**：3dp 纯扁平全圆角进度条，无分割描边，紧凑布局。
class LevelExpBar extends StatelessWidget {
  const LevelExpBar({
    super.key,
    required this.level,
    this.currentExp,
    this.nextExp,
    this.currentMin,
    this.isSenior = false,
    this.currentExpOverrideKey,
    this.nextExpOverrideKey,
    this.barWidth = 140,
    this.showLevelBadge = true,
    this.leadingLabel,
    this.padding = const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
  });

  final int level;
  final int? currentExp;
  final int? nextExp;
  final int? currentMin;
  final bool isSenior;

  /// 演示模式经验值覆盖键（传入后 EXP 数值可点击编辑，进度条随覆盖值联动）。
  final String? currentExpOverrideKey;
  final String? nextExpOverrideKey;

  /// 进度条宽度（默认 140；传 [double.infinity] 时撑满可用宽度）。
  final double barWidth;

  /// 是否显示等级徽章（我的页主卡不再重复渲染 LV 徽章）。
  final bool showLevelBadge;

  /// 头部左侧引导文案（如「等级经验」）；传入后头部变为两端对齐。
  final String? leadingLabel;

  /// 面板内边距。
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final cs = tokens.colors;
    const shapes = AppShapes.miuix;
    final levelColor = LevelColors.forLevel(level, isSenior: isSenior);

    final demo = Pref.demoMode;
    final curOverride = demo && currentExpOverrideKey != null
        ? DemoOverrides.number(currentExpOverrideKey!)?.toInt()
        : null;
    final nextOverride = demo && nextExpOverrideKey != null
        ? DemoOverrides.number(nextExpOverrideKey!)?.toInt()
        : null;
    final displayCurrent = curOverride ?? currentExp;
    final displayNext = nextOverride ?? nextExp;

    final isMax =
        level >= 6 || (displayNext == null && (displayCurrent ?? 0) > 0);
    double progress = 1.0;
    if (!isMax &&
        displayCurrent != null &&
        displayNext != null &&
        displayNext > 0) {
      final min = currentMin ?? 0;
      final range = (displayNext - min).clamp(1, 99999999);
      final currentInRange = (displayCurrent - min).clamp(0, range);
      progress = (currentInRange / range).clamp(0.0, 1.0);
    }

    final expTextStyle = TextStyle(
      fontSize: AppFontSizes.labelMedium,
      color: cs.onSurfaceVariant,
      fontWeight: FontWeight.w500,
    );

    // 演示模式：EXP 数值片段接入即时编辑（非演示模式保持原样纯文本）。
    final editable =
        demo && (currentExpOverrideKey != null || nextExpOverrideKey != null);
    Widget expText;
    if (editable) {
      final cur = DemoEditableNumber(
        overrideKey: currentExpOverrideKey ?? 'profile.exp',
        value: displayCurrent,
        title: '经验值（当前）',
        builder: (context, v) => Text(
          isMax
              ? NumUtils.formatNum(v?.toInt())
              : '${v?.toInt() ?? 0}',
          style: expTextStyle,
        ),
      );
      if (isMax) {
        expText = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('已达到最高等级 (EXP ', style: expTextStyle),
            cur,
            Text(')', style: expTextStyle),
          ],
        );
      } else {
        final next = DemoEditableNumber(
          overrideKey: nextExpOverrideKey ?? 'profile.expNext',
          value: displayNext,
          title: '经验值（升级上限）',
          builder: (context, v) => Text('${v?.toInt() ?? 0}',
              style: expTextStyle),
        );
        expText = Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text('EXP ', style: expTextStyle),
            cur,
            Text(' / ', style: expTextStyle),
            next,
          ],
        );
      }
    } else {
      expText = Text(
        isMax
            ? '已达到最高等级 (EXP ${NumUtils.formatNum(displayCurrent)})'
            : 'EXP ${displayCurrent ?? 0} / ${displayNext ?? 0}',
        style: expTextStyle,
      );
    }

    // 阶段5d-L1：M3 分支已移除（3dp 全圆角、无描边）。
    const barHeight = 3.0;

    return Container(
      padding: padding,
      decoration: BoxDecoration(
        color: cs.surfaceContainerHighest.withValues(alpha: 0.35),
        borderRadius: shapes.smallBorder,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            mainAxisSize: leadingLabel == null
                ? MainAxisSize.min
                : MainAxisSize.max,
            children: [
              if (showLevelBadge) ...[
                LevelBadge(level: level, isSenior: isSenior, height: 14, fontSize: AppFontSizes.caption),
                const SizedBox(width: 6),
              ],
              if (leadingLabel != null) ...[
                Text(leadingLabel!, style: expTextStyle),
                const Spacer(),
              ],
              expText,
            ],
          ),
          // 上限后（isMax）亦展示进度条（progress 初始即 1.0 满格）——
          // 原先隐藏导致用户空间页"看不到经验条"（复测反馈）。
          const SizedBox(height: 4),
          // 阶段5d-L1：M3 分支已移除。
          SizedBox(
            width: barWidth,
            height: barHeight,
            child: MiuixLinearProgressIndicator(
              progress: progress,
              height: barHeight,
              colors: MiuixProgressIndicatorColors(
                foregroundColor: levelColor,
                disabledForegroundColor: levelColor,
                backgroundColor: cs.outlineVariant.withValues(alpha: 0.25),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

