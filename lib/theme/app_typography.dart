import 'package:flutter/widgets.dart';

/// 应用正文基准名义字号（= 根 `DefaultTextStyle`，见 `core/shell/app_shell.dart`；
/// 亦为 Flutter `TextStyle` 未显式设置字号时的引擎缺省字号 14）。
///
/// 「图标 + 文本标签」行中，标签**未复述字号、随基底继承**时的唯一字号来源
/// （见 `theme/app_icons.dart` 的 `appRowIconSizeInherited`）。
const double appBaseFontSize = 14;

/// 应用字号阶梯（唯一真源）。
///
/// 4C 已把全库字号归一为整数；本类把这些整数收口为语义档位，
/// `fontSize` 一律经此取用，禁止再写裸数字（`ParagraphStyle` 的图标字形除外）。
///
/// 档位与典型用途：
/// - `overline` 8：极小角标
/// - `caption` 9：辅助说明
/// - `labelSmall` 10：紧凑标签
/// - `labelMedium` 11：元信息 / 计数
/// - `bodySmall` 12：次要正文
/// - `bodyMedium` 13：正文（小）
/// - `bodyLarge` 14：正文基准（= [appBaseFontSize]）
/// - `titleSmall` 15：小标题
/// - `titleMedium` 16：卡片标题
/// - `titleLarge` 17：区块标题
/// - `headlineSmall` 18：页面标题
/// - `headlineMedium` 19：大标题
abstract final class AppFontSizes {
  static const double overline = 8;
  static const double caption = 9;
  static const double labelSmall = 10;
  static const double labelMedium = 11;
  static const double bodySmall = 12;
  static const double bodyMedium = 13;
  static const double bodyLarge = appBaseFontSize;
  static const double titleSmall = 15;
  static const double titleMedium = 16;
  static const double titleLarge = 17;
  static const double headlineSmall = 18;
  static const double headlineMedium = 19;
}

/// 字体排印 Token — 字重 / 字间距体系（阶段5d-L4-2 单轨化）。
///
/// 参照 BiliPai 的 `BiliDesign.typography`：
/// - **iOS**：Segoe UI 适配版，轻微紧凑字间距（-0.1），semibold 字重。
/// - **Material 3**：标准 M3 Typography，letterSpacing 0.15（规范间距）。
/// - **Miuix**：Medium 字重，letterSpacing 0（扁平舒展）。
///
/// 读取通道：`AppThemeHost.of(context).typography`（MD3 库级退役 B2 起）；
/// **B7-a 起为纯 Token 类**（已剥离 `ThemeExtension` 基类与 ThemeData 注册）。
/// 仅提供与 M3 默认有差异的补充字段；基础字号仍由
/// `ThemeData.textTheme` 提供。
@immutable
class AppTypography {
  const AppTypography({
    required this.titleLetterSpacing,
    required this.labelLetterSpacing,
    required this.bodyLetterSpacing,
    required this.headlineWeight,
    required this.titleWeight,
    required this.bodyWeight,
  });

  /// title 系列字间距（iOS 负值紧凑，MD3 正值规范，Miuix 0）。
  final double titleLetterSpacing;

  /// label 系列字间距。
  final double labelLetterSpacing;

  /// body 系列字间距。
  final double bodyLetterSpacing;

  /// headline 字重（iOS semibold=600，MD3 medium=500，Miuix medium=500）。
  final FontWeight headlineWeight;

  /// title 字重。
  final FontWeight titleWeight;

  /// body 字重。
  final FontWeight bodyWeight;

  /// 当前风格。

  // ── Miuix（阶段5d-L2 起为唯一取值；扁平舒展，对齐 BiliMiuixTypography 视觉调性）──
  static const miuix = AppTypography(
    titleLetterSpacing: 0.0,
    labelLetterSpacing: 0.0,
    bodyLetterSpacing: 0.0,
    headlineWeight: FontWeight.w500,
    titleWeight: FontWeight.w500,
    bodyWeight: FontWeight.w400,
  );

  /// 兼容旧代码：映射到 [miuix]（对齐 upstream 单向迁移规则）。
  @Deprecated('Use miuix instead. Upstream BiliPai maps iOS to MIUIX.')
  static const ios = miuix;

  /// 将 [base] 文本样式叠加当前风格的字重 / 字间距。
  TextStyle applyTo(TextStyle base) => base.copyWith(
        fontWeight: titleWeight,
        letterSpacing: titleLetterSpacing,
      );
}
