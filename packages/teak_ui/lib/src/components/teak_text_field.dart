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

/// Teak 输入框默认值（HyperOS 4 口径）。
class TeakTextFieldDefaults {
  TeakTextFieldDefaults._();

  static const double cornerRadius = 16;
  static const EdgeInsets insideMargin = EdgeInsets.all(16);
  static const double borderWidth = 2;
  static const double labelFontSizeFloating = 10;
  static const double labelFontSizeNormal = 17;

  /// 默认配色：卡片面 + 次要墨标签 + 品牌聚焦边框。
  static TeakTextFieldColors textFieldColors(BuildContext context) {
    final cs = TeakTheme.of(context).colors;
    return TeakTextFieldColors(
      backgroundColor: cs.surfaceContainer,
      labelColor: cs.onSurfaceVariant,
      borderColor: cs.primary,
    );
  }
}

/// Teak 文本输入框（teak_ui 原生实现，不再委托 flutter_miuix）。
///
/// HyperOS 4 观感：超椭圆圆角、浮动标签、聚焦 2dp 品牌描边；
/// 内部为 SDK `TextField`（输入法 / 选择 / 快捷键行为与系统一致），
/// 所需 Material 祖先、主题与本地化由 [_TeakFieldHost] 就地提供。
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
  final String label;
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

/// 标签动画状态（移植自 flutter_miuix `MiuixTextField`）。
enum _LabelAnimState { hidden, placeholder, normal, floating }

class _TeakTextFieldState extends State<TeakTextField>
    with TickerProviderStateMixin {
  late final AnimationController _labelController;
  late final AnimationController _borderController;

  TextEditingController? _internalController;
  FocusNode? _internalFocusNode;

  TextEditingController get _controller =>
      widget.controller ?? _internalController!;
  FocusNode get _focusNode => widget.focusNode ?? _internalFocusNode!;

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

  _LabelAnimState get _labelState {
    final text = _controller.text;
    if (widget.label.isEmpty) return _LabelAnimState.hidden;
    if (widget.useLabelAsPlaceholder && text.isNotEmpty) {
      return _LabelAnimState.placeholder;
    }
    if (text.isNotEmpty) return _LabelAnimState.floating;
    return _LabelAnimState.normal;
  }

  /// 标签是否上浮：聚焦或已有文本（隐藏 / 占位态除外）。
  ///
  /// Teak 口径：聚焦即上浮，避免光标与占位标签重叠（Miuix 仅在文本非空时上浮）。
  bool get _isFloating {
    if (_labelState == _LabelAnimState.hidden ||
        _labelState == _LabelAnimState.placeholder) {
      return false;
    }
    return _focusNode.hasFocus || _labelState == _LabelAnimState.floating;
  }

  bool get _showLabel =>
      _labelState == _LabelAnimState.normal ||
      _labelState == _LabelAnimState.floating;

  void _syncLabel() {
    if (_isFloating) {
      _labelController.forward();
    } else {
      _labelController.reverse();
    }
  }

  void _onTextChanged() {
    _syncLabel();
    setState(() {});
  }

  void _onFocusChanged() {
    _syncLabel();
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
    final textStyle = (widget.textStyle ?? const TextStyle(fontSize: 17))
        .copyWith(
      fontFamily: widget.textStyle?.fontFamily ?? ambientFamily,
      color: textColor,
      decoration: TextDecoration.none,
    );
    final labelColor = widget.enabled
        ? colors.labelColor
        : colors.labelColor.withValues(alpha: 0.38);

    return AnimatedBuilder(
      animation: Listenable.merge([_labelController, _borderController]),
      builder: (context, _) {
        final labelProgress = _labelController.value;
        final borderProgress = _borderController.value;
        // 默认样式：未聚焦 1dp outlineVariant 细描边，聚焦过渡到 2dp 品牌描边；
        // 显式 colors（胶囊输入条 / 弹幕 / 搜索）保持原“无边框”口径。
        final bool defaultColors = widget.colors == null;
        final double baseBorderWidth = defaultColors ? 1 : 0;
        final Color baseBorderColor = defaultColors
            ? tokens.colors.outlineVariant
            : colors.backgroundColor;
        final borderWidth = lerpDouble(
          baseBorderWidth,
          TeakTextFieldDefaults.borderWidth,
          borderProgress,
        )!;
        final borderColor =
            Color.lerp(baseBorderColor, colors.borderColor, borderProgress)!;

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
                  if (widget.leadingIcon != null) ...[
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
                          labelProgress: labelProgress,
                        ),
                      ),
                    ),
                  ),
                  if (widget.trailingIcon != null) widget.trailingIcon!,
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
    final floatOffset = widget.insideMargin.top / 2 * labelProgress;
    final labelFontSize = lerpDouble(
      TeakTextFieldDefaults.labelFontSizeNormal,
      TeakTextFieldDefaults.labelFontSizeFloating,
      labelProgress,
    )!;

    return Stack(
      alignment: Alignment.topLeft,
      children: [
        Padding(
          padding: EdgeInsets.only(top: floatOffset),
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
            maxLines:
                (widget.singleLine || widget.obscureText) ? 1 : widget.maxLines,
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
        // 标签：浮动时上移；必须 IgnorePointer，避免标签吞掉点击。
        if (_showLabel)
          IgnorePointer(
            child: Transform.translate(
              offset: Offset(0, -floatOffset),
              child: Text(
                widget.label,
                style: TextStyle(
                  fontSize: labelFontSize,
                  color: labelColor,
                  fontWeight: labelProgress >= 0.5
                      ? FontWeight.w500
                      : FontWeight.w400,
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
/// 与 app 侧 `MiuixCompat` 同源思路：flutter_miuix 退役后输入框仍基于 SDK
/// `TextField`，需要 MaterialLocalizations（release 缺失会空断言）与
/// TextSelectionTheme；作用域仅包住输入区，不影响其他子树。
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
