import 'dart:ui' show lerpDouble;

import 'package:flutter/material.dart'
    show
        InputBorder,
        InputDecoration,
        Material,
        MaterialType,
        TextField,
        TextSelectionThemeData,
        Theme,
        ThemeData;
import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart'
    show
        GlobalCupertinoLocalizations,
        GlobalMaterialLocalizations,
        GlobalWidgetsLocalizations;

import '../theme/teak_theme.dart';

/// Teak 输入框配色。
@immutable
class TeakTextFieldColors {
  const TeakTextFieldColors({
    required this.backgroundColor,
    required this.labelColor,
    required this.borderColor,
  });

  final Color backgroundColor;
  final Color labelColor;

  /// 聚焦边框色。
  final Color borderColor;
}

/// Teak 输入框默认值（HyperOS 4 / Miuix TextField 口径）。
class TeakTextFieldDefaults {
  TeakTextFieldDefaults._();

  static const double cornerRadius = 16;
  static const EdgeInsets insideMargin = EdgeInsets.all(16);

  /// 聚焦描边宽度（未聚焦无描边）。
  static const double borderWidth = 2;

  /// 标签静止字号（占位态）与浮动字号。
  static const double labelFontSizeNormal = 17;
  static const double labelFontSizeFloating = 10;

  /// 输入行盒行高因子（标签同因子，保证静止态与输入文字同轴）。
  static const double textHeightFactor = 1.4;

  /// 浮动时输入区下移量（Miuix `insideMargin.top / 2`）。
  static const double labelFloatOffset = 8;

  /// 静止态整行上移量（`labelFloatOffset / 2`）：输入区与标签始终按
  /// “预留浮动空间后的盒子”居中等分，聚焦/输入不改变盒子高度。
  static const double labelRestOffset = 4;

  /// 默认配色：`secondaryContainer` 填充面 + `onSecondaryContainer` 标签 +
  /// 品牌聚焦描边（未聚焦无描边，与 Miuix TextField 一致）。
  static TeakTextFieldColors textFieldColors(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return TeakTextFieldColors(
      backgroundColor: cs.secondaryContainer,
      labelColor: cs.onSecondaryContainer,
      borderColor: cs.primary,
    );
  }
}

/// Teak 文本输入框（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// HyperOS 4 / Miuix TextField 口径：
/// - **浮动标签**：`label` 在空文本时作为 17sp 占位，文本非空后 150ms
///   上浮并缩为 10sp（w500）；`useLabelAsPlaceholder` 为 hint 口径
///   （输入后直接消失、不浮动）；
/// - **尺寸恒定**：始终预留 8dp 浮动空间，聚焦/输入只改描边与标签位置，
///   输入框高度不变（修复 flutter_miuix 浮动时整体高度 +8dp 的跳变）；
/// - **配色**：`secondaryContainer` 填充面 + `onSecondaryContainer` 标签；
///   未聚焦无描边，聚焦淡入 2dp `primary` 描边；
/// - 超椭圆圆角；输入内核为 SDK `TextField`（输入法 / 选择 / 快捷键行为与
///   系统一致），所需 Material 祖先、主题与本地化由 [_TeakFieldHost] 就地提供。
class TeakTextField extends StatefulWidget {
  const TeakTextField({
    super.key,
    this.controller,
    this.focusNode,
    this.onChanged,
    this.label = '',
    this.useLabelAsPlaceholder = false,
    this.enabled = true,
    this.readOnly = false,
    this.textStyle,
    this.leadingIcon,
    this.trailingIcon,
    this.singleLine = false,
    this.maxLines,
    this.minLines,
    this.colors,
    this.cornerRadius = TeakTextFieldDefaults.cornerRadius,
    this.insideMargin = TeakTextFieldDefaults.insideMargin,
    this.keyboardType,
    this.textInputAction,
    this.textCapitalization = TextCapitalization.none,
    this.onSubmitted,
    this.obscureText = false,
    this.cursorColor,
    this.autofocus = false,
  });

  final TextEditingController? controller;
  final FocusNode? focusNode;
  final ValueChanged<String>? onChanged;

  /// 标签文本：空文本时作为占位显示，文本非空后上浮缩小（Miuix 浮动标签）。
  final String label;

  /// hint 口径：为 true 时 [label] 仅作占位，输入后直接消失、不浮动。
  final bool useLabelAsPlaceholder;

  final bool enabled;
  final bool readOnly;
  final TextStyle? textStyle;
  final Widget? leadingIcon;
  final Widget? trailingIcon;
  final bool singleLine;
  final int? maxLines;
  final int? minLines;
  final TeakTextFieldColors? colors;
  final double cornerRadius;
  final EdgeInsets insideMargin;
  final TextInputType? keyboardType;
  final TextInputAction? textInputAction;
  final TextCapitalization textCapitalization;
  final ValueChanged<String>? onSubmitted;
  final bool obscureText;
  final Color? cursorColor;
  final bool autofocus;

  @override
  State<TeakTextField> createState() => _TeakTextFieldState();
}

class _TeakTextFieldState extends State<TeakTextField>
    with TickerProviderStateMixin {
  late final AnimationController _labelController;
  late final AnimationController _borderController;

  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;

  TextEditingController get _controller =>
      widget.controller ?? _internalController!;
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

  /// 浮动标签是否可见（hint 口径下输入后直接消失）。
  bool get _labelVisible =>
      widget.label.isNotEmpty &&
      !(widget.useLabelAsPlaceholder && _controller.text.isNotEmpty);

  /// 是否处于浮动态：仅由文本非空触发（聚焦不浮动，与 Miuix 一致）。
  bool get _isFloating =>
      widget.label.isNotEmpty &&
      !widget.useLabelAsPlaceholder &&
      _controller.text.isNotEmpty;

  @override
  void initState() {
    super.initState();
    if (widget.controller == null) {
      _internalController = TextEditingController();
    }
    if (widget.focusNode == null) {
      _internalFocusNode = FocusNode();
    }
    _labelController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      value: _isFloating ? 1.0 : 0.0,
    );
    _borderController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 150),
      value: 0.0,
    );
    _controller.addListener(_onTextChanged);
    _focusNode.addListener(_onFocusChanged);
  }

  @override
  void didUpdateWidget(TeakTextField oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_onTextChanged);
      if (widget.controller == null && _internalController == null) {
        _internalController = TextEditingController();
      }
      _controller.addListener(_onTextChanged);
      _onTextChanged();
    }
    if (widget.focusNode != oldWidget.focusNode) {
      oldWidget.focusNode?.removeListener(_onFocusChanged);
      if (widget.focusNode == null && _internalFocusNode == null) {
        _internalFocusNode = FocusNode();
      }
      _focusNode.addListener(_onFocusChanged);
    }
    if (widget.label != oldWidget.label ||
        widget.useLabelAsPlaceholder != oldWidget.useLabelAsPlaceholder) {
      _syncLabel();
    }
  }

  @override
  void dispose() {
    _controller.removeListener(_onTextChanged);
    _focusNode.removeListener(_onFocusChanged);
    _labelController.dispose();
    _borderController.dispose();
    _internalController?.dispose();
    _internalFocusNode?.dispose();
    super.dispose();
  }

  void _syncLabel() {
    if (_isFloating) {
      _labelController.forward();
    } else {
      _labelController.reverse();
    }
  }

  void _onTextChanged() {
    setState(() {});
    _syncLabel();
  }

  void _onFocusChanged() {
    if (_focusNode.hasFocus) {
      _borderController.forward();
    } else {
      _borderController.reverse();
    }
  }

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final colors = widget.colors ?? TeakTextFieldDefaults.textFieldColors(context);
    final cursorColor = widget.cursorColor ?? colors.borderColor;
    final textColor = widget.enabled
        ? tokens.colors.onSurface
        : tokens.colors.onSurface.withValues(alpha: 0.38);
    // 字族沿环境继承（应用字体设置），字号/行高保持输入框口径。
    final String? ambientFamily =
        DefaultTextStyle.of(context).style.fontFamily;
    // 行高显式收口为 1.4：SDK TextField 会把 style 叠到 M3 bodyLarge
    // （height 1.5）上，浮动标签需与输入行盒同高才能静止态同轴对齐。
    final textStyle = (widget.textStyle ?? const TextStyle(fontSize: 17))
        .copyWith(
      fontFamily: widget.textStyle?.fontFamily ?? ambientFamily,
      height: widget.textStyle?.height ?? TeakTextFieldDefaults.textHeightFactor,
      color: textColor,
      decoration: TextDecoration.none,
    );
    final labelColor = widget.enabled
        ? colors.labelColor
        : colors.labelColor.withValues(alpha: 0.38);

    return AnimatedBuilder(
      animation: Listenable.merge([_labelController, _borderController]),
      builder: (context, _) {
        final borderProgress = _borderController.value;
        // Miuix 口径：未聚焦无描边；聚焦 2dp 品牌描边，颜色由填充面淡入。
        final borderWidth =
            TeakTextFieldDefaults.borderWidth * borderProgress;
        final borderColor = Color.lerp(
          colors.backgroundColor,
          colors.borderColor,
          borderProgress,
        )!;

        return GestureDetector(
          // 整块区域可点击聚焦；更深层的手势（输入区、尾部按钮）优先。
          behavior: HitTestBehavior.opaque,
          onTap: widget.enabled
              ? () {
                  if (!_focusNode.hasFocus) _focusNode.requestFocus();
                }
              : null,
          child: DecoratedBox(
            decoration: ShapeDecoration(
              color: colors.backgroundColor,
              shape: RoundedSuperellipseBorder(
                borderRadius: BorderRadius.circular(widget.cornerRadius),
                side: borderWidth > 0
                    ? BorderSide(color: borderColor, width: borderWidth)
                    : BorderSide.none,
              ),
            ),
            child: Padding(
              // insideMargin 为“每侧”边距，取单侧值（与 Miuix 语义一致）。
              padding: EdgeInsets.only(
                top: widget.insideMargin.top,
                bottom: widget.insideMargin.bottom,
              ),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.center,
                children: [
                  // HyperOS 口径：前导图标距输入框边缘一个 insideMargin，
                  // 图标与文字间隔 8dp（无图标时由文本区自身吃 insideMargin）。
                  if (widget.leadingIcon != null) ...[
                    SizedBox(width: widget.insideMargin.left),
                    widget.leadingIcon!,
                    const SizedBox(width: 8),
                  ],
                  Expanded(
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: widget.leadingIcon != null
                            ? 0
                            : widget.insideMargin.left,
                        right: widget.trailingIcon != null
                            ? 0
                            : widget.insideMargin.right,
                      ),
                      child: _TeakFieldHost(
                        child: _buildTextArea(
                          textStyle: textStyle,
                          cursorColor: cursorColor,
                          labelColor: labelColor,
                          labelProgress: _labelController.value,
                        ),
                      ),
                    ),
                  ),
                  if (widget.trailingIcon != null) ...[
                    widget.trailingIcon!,
                    SizedBox(width: widget.insideMargin.right),
                  ],
                ],
              ),
            ),
          ),
        );
      },
    );
  }

  Widget _buildTextArea({
    required TextStyle textStyle,
    required Color cursorColor,
    required Color labelColor,
    required double labelProgress,
  }) {
    // 仅「可浮动」口径预留顶部空间：无标签（胶囊输入条）与 hint 口径
    // （useLabelAsPlaceholder）保持原紧凑高度，避免消费面整体 +8dp。
    final bool floatable =
        widget.label.isNotEmpty && !widget.useLabelAsPlaceholder;
    // 恒定高度：始终按“标签已浮动”的口径预留 labelFloatOffset 顶部空间；
    // 静止态整行上移 labelRestOffset，使内容在盒子内上下等分。浮动只改变
    // 标签位置/字号与输入区偏移，输入框整体高度不变。
    final double textShift = floatable
        ? lerpDouble(-TeakTextFieldDefaults.labelRestOffset, 0, labelProgress)!
        : 0;
    final double labelShift = floatable
        ? lerpDouble(TeakTextFieldDefaults.labelRestOffset,
            -TeakTextFieldDefaults.labelFloatOffset, labelProgress)!
        : 0;
    final double labelFontSize = floatable
        ? lerpDouble(
            TeakTextFieldDefaults.labelFontSizeNormal,
            TeakTextFieldDefaults.labelFontSizeFloating,
            labelProgress,
          )!
        : TeakTextFieldDefaults.labelFontSizeNormal;

    return Stack(
      alignment: Alignment.topLeft,
      // 浮动标签绘制在输入框顶部内边距内，不能被 Stack 边界裁掉。
      clipBehavior: Clip.none,
      children: [
        Transform.translate(
          offset: Offset(0, textShift),
          child: Padding(
            // 预留浮动空间：输入区恒定从标签浮动位置起排，行高由内容决定。
            padding: EdgeInsets.only(
              top: floatable ? TeakTextFieldDefaults.labelFloatOffset : 0,
            ),
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              enabled: widget.enabled,
              readOnly: widget.readOnly,
              autofocus: widget.autofocus,
              style: textStyle,
              cursorColor: cursorColor,
              keyboardType: widget.keyboardType,
              textInputAction: widget.textInputAction,
              textCapitalization: widget.textCapitalization,
              obscureText: widget.obscureText,
              // obscureText 时 Flutter 强制 maxLines=1；singleLine 同样强制单行。
              maxLines: (widget.singleLine || widget.obscureText)
                  ? 1
                  : widget.maxLines,
              minLines: widget.minLines,
              onChanged: widget.onChanged,
              onSubmitted: widget.onSubmitted,
              decoration: const InputDecoration(
                isDense: true,
                contentPadding: EdgeInsets.zero,
                border: InputBorder.none,
                enabledBorder: InputBorder.none,
                focusedBorder: InputBorder.none,
                disabledBorder: InputBorder.none,
              ),
            ),
          ),
        ),
        // 标签：静止态与输入文字同轴（17sp）；文本非空后上浮并缩为 10sp。
        // 必须 IgnorePointer——文本参与命中测试会吞掉点击导致无法聚焦。
        if (_labelVisible)
          Transform.translate(
            offset: Offset(0, labelShift),
            child: IgnorePointer(
              child: Text(
                widget.label,
                maxLines: 1,
                softWrap: false,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  fontSize: labelFontSize,
                  height: textStyle.height,
                  color: labelColor,
                  fontWeight: FontWeight.w500,
                  fontFamily: textStyle.fontFamily,
                ),
              ),
            ),
          ),
      ],
    );
  }
}

/// 就地提供 SDK TextField 所需环境（Material 祖先 / Theme / 本地化）。
///
/// flutter_miuix 退役后输入框仍基于 SDK `TextField`，需要
/// MaterialLocalizations（release 缺失会空断言）与 TextSelectionTheme；
/// 作用域仅包住输入区，不影响其他子树。
class _TeakFieldHost extends StatelessWidget {
  const _TeakFieldHost({required this.child});

  final Widget child;

  static const List<LocalizationsDelegate<dynamic>> _delegates =
      <LocalizationsDelegate<dynamic>>[
    GlobalCupertinoLocalizations.delegate,
    GlobalMaterialLocalizations.delegate,
    GlobalWidgetsLocalizations.delegate,
  ];

  @override
  Widget build(BuildContext context) {
    final tokens = TeakTheme.of(context);
    final Locale? locale = Localizations.maybeLocaleOf(context);
    final Widget localized = locale == null
        ? Localizations(
            locale: const Locale('zh', 'CN'),
            delegates: _delegates,
            child: child,
          )
        : Localizations.override(
            context: context,
            delegates: _delegates,
            child: child,
          );
    return Theme(
      data: ThemeData(
        brightness: tokens.brightness,
        textSelectionTheme: TextSelectionThemeData(
          cursorColor: tokens.colors.primary,
          selectionColor: tokens.colors.primary.withValues(alpha: 0.3),
          selectionHandleColor: tokens.colors.primary,
        ),
      ),
      child: Material(
        type: MaterialType.transparency,
        child: localized,
      ),
    );
  }
}
