/// 风格入口与存储编号兼容；现代设计由官方与 HyperOS 4 共享。
///
/// 移植自 AdaptiveTeakUI `TeakStyle.kt`（v0.1.0）。
enum TeakStyle {
  official(TeakDesign.modern, TeakLayout.floating, 0),
  classic(TeakDesign.classic, TeakLayout.edge, 1),
  hyperOs4(TeakDesign.modern, TeakLayout.bottomSearch, 2);

  const TeakStyle(this.design, this.layout, this.storedValue);

  final TeakDesign design;
  final TeakLayout layout;

  /// 持久化编号（bdFun `interface_style` 约定：0/1/2）。
  final int storedValue;

  /// 未知值回退官方（与上游一致）。
  static TeakStyle fromStoredValue(int value) => switch (value) {
        1 => TeakStyle.classic,
        2 => TeakStyle.hyperOs4,
        _ => TeakStyle.official,
      };
}

/// 只承载设计差异，圆角类型与各页面原有尺寸由调用方保留。
enum TeakDesign {
  modern,
  classic;

  double get sectionTitleStart => this == TeakDesign.classic ? 12 : 14;

  double get sectionTitleTop => this == TeakDesign.classic ? 12 : 0;

  /// 上游 `cardShape(modern: Shape)` 在 Flutter 侧退化为圆角半径：
  /// 现代设计沿用调用方半径，经典设计为直角。
  double cardRadius({required double modern}) =>
      this == TeakDesign.classic ? 0 : modern;

  double contentInset({required double modern}) =>
      this == TeakDesign.classic ? 0 : modern;

  double itemSpacing({required double modern, double classic = 0}) =>
      this == TeakDesign.modern ? modern : classic;
}

/// 排列与材质独立，避免新排列复制整套现代设计。
enum TeakLayout {
  floating(hasBottomSearch: false, edgeNavigation: false),
  edge(hasBottomSearch: false, edgeNavigation: true),
  bottomSearch(hasBottomSearch: true, edgeNavigation: false);

  const TeakLayout({
    required this.hasBottomSearch,
    required this.edgeNavigation,
  });

  final bool hasBottomSearch;
  final bool edgeNavigation;
}
