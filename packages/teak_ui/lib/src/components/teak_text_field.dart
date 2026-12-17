import 'package:flutter/services.dart' show TextCapitalization, TextInputAction;
import 'package:flutter/widgets.dart';
import 'package:flutter_miuix/miuix.dart'
    show MiuixTextField, MiuixTextFieldColors, MiuixTextFieldDefaults;

/// Teak 输入框配色（镜像 Miuix `TextFieldColors`）。
@immutable
class TeakTextFieldColors {
  const TeakTextFieldColors({
    required this.backgroundColor,
    required this.labelColor,
    required this.borderColor,
  });

  final Color backgroundColor;
  final Color labelColor;
  final Color borderColor;

  MiuixTextFieldColors _toMiuix() => MiuixTextFieldColors(
        backgroundColor: backgroundColor,
        labelColor: labelColor,
        borderColor: borderColor,
      );
}

/// Teak 输入框默认值（镜像 Miuix `TextFieldDefaults`）。
class TeakTextFieldDefaults {
  TeakTextFieldDefaults._();

  static const double cornerRadius = MiuixTextFieldDefaults.cornerRadius;
  static const EdgeInsets insideMargin = MiuixTextFieldDefaults.insideMargin;
}

/// Teak 文本输入框（浮动标签 + 聚焦 squircle 边框）。
///
/// 当前实现临时委托 flutter_miuix；后续批次替换为 teak_ui 原生实现，
/// app 侧 [TeakTextField] API 保持不变。
///
/// 注意：flutter_miuix 内部走 SDK material `TextField`，使用侧仍需在子树
/// 外层提供 Material 桥接（应用侧为 `MiuixCompat`）。
class TeakTextField extends StatelessWidget {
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
  Widget build(BuildContext context) => MiuixTextField(
        controller: controller,
        focusNode: focusNode,
        onChanged: onChanged,
        label: label,
        useLabelAsPlaceholder: useLabelAsPlaceholder,
        enabled: enabled,
        readOnly: readOnly,
        textStyle: textStyle,
        leadingIcon: leadingIcon,
        trailingIcon: trailingIcon,
        singleLine: singleLine,
        maxLines: maxLines,
        minLines: minLines,
        colors: colors?._toMiuix(),
        cornerRadius: cornerRadius,
        insideMargin: insideMargin,
        keyboardType: keyboardType,
        textInputAction: textInputAction,
        textCapitalization: textCapitalization,
        onSubmitted: onSubmitted,
        obscureText: obscureText,
        cursorColor: cursorColor,
        autofocus: autofocus,
      );
}
