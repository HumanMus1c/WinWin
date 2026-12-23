import 'package:file_picker/file_picker.dart';
import 'package:teak_ui/teak_ui.dart';
import 'package:flutter/widgets.dart';

import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/log/app_logger.dart';
import 'package:winwin/core/storage/storage.dart';
import 'package:winwin/core/storage/storage_key.dart';
import 'package:winwin/core/window/tray_controller.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/models/settings_model.dart';
import 'package:winwin/pages/setting/theme_notifier.dart';
import 'package:winwin/pages/setting/widgets/select_row.dart';
import 'package:winwin/theme/app_font_notifier.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/theme/system_font_scanner.dart';

/// 外观设置项列表。
///
/// 移植自 PiliPlus 的 `styleSettings`，仅保留桌面端适用项。
List<SettingsModel> get styleSettings => [
      // 应用字体（移植自 BiliPai AppFontFileStore）——行末当前值 + 锚定下拉。
      CustomModel(
        title: '应用字体',
        builder: () => const _FontSelectRow(),
      ),

      // 主题模式（三选一：行末内联分段选择器）
      OptionModel<ThemeModeType>(
        title: '主题模式',
        leading: AppIcon(AppIcons.themeMode()),
        values: ThemeModeType.values.map((e) => (e, e.label)).toList(),
        value: ThemeNotifier.instance.value,
        onChanged: (v) => ThemeNotifier.instance.setMode(v),
      ),

      // 纯黑主题（深色模式下背景纯黑）——热生效。
      SwitchModel(
        title: '纯黑主题',
        subtitle: '深色模式下使用纯黑背景（OLED 省电）',
        leading: AppIcon(AppIcons.pureBlack()),
        setKey: SettingBoxKey.isPureBlackTheme,
        defaultVal: false,
        onChanged: AppearanceNotifier.setPureBlack,
      ),

      // 高级材质（玻璃模糊/高光）——热生效。
      SwitchModel(
        title: '高级材质',
        subtitle: '玻璃模糊与高光效果；关闭后回退半透明平面',
        leading: AppIcon(AppIcons.palette()),
        setKey: SettingBoxKey.advancedMaterial,
        defaultVal: true,
        onChanged: AppMaterialNotifier.setAdvanced,
      ),

      // 字体大小缩放（行内滑块，松手落库）
      SliderModel(
        title: '字体大小',
        leading: AppIcon(AppIcons.fontSize()),
        value: GStorage.setting.get(SettingBoxKey.defaultTextScale,
            defaultValue: 1.0) as double,
        min: 0.8,
        max: 1.4,
        divisions: 12,
        keyPoints: const [1.0],
        suffix: 'x',
        decimals: 2,
        onChanged: (v) async {
          await GStorage.setting.put(SettingBoxKey.defaultTextScale, v);
          AppearanceNotifier.setTextScale(v);
        },
      ),

      // 界面缩放 —— 【由 ScaledWidgetsFlutterBinding 渲染层 DPR 缩放实现 · 热生效】
      // 取代曾失效的方案 A（`Transform.scale` 只改绘制、改不动坐标空间，导致 Miuix
      // 弹层偏移与窗口控件漂移）：本方案在 Binding 层把 `devicePixelRatio × uiScale`
      // 真实缩放整棵树，并同步指针转换与 MediaQuery（见 `core/shell/app_shell.dart`、
      // `core/shell/scaled_widgets_flutter_binding.dart`），使内容 / Overlay / 自绘
      // 标题栏共享同一坐标空间。范围对齐上游 PiliPlus（0.5–2.0）。
      // [AppearanceNotifier.setUiScale] 同时更新通知器与 `Binding.scaleFactor` ⇒ 即时生效。
      SliderModel(
        title: '界面缩放',
        leading: AppIcon(AppIcons.uiScale()),
        value: GStorage.setting.get(SettingBoxKey.uiScale, defaultValue: 1.0)
            as double,
        min: 0.5,
        max: 2.0,
        divisions: 30,
        keyPoints: const [1.0],
        suffix: 'x',
        decimals: 2,
        onChanged: (v) async {
          await GStorage.setting.put(SettingBoxKey.uiScale, v);
          AppearanceNotifier.setUiScale(v);
        },
      ),

      // 使用系统原生标题栏（桌面端）
      SwitchModel(
        title: '使用系统原生标题栏',
        subtitle: '关闭时使用应用自绘的沉浸式透明标题栏（需重启）',
        leading: AppIcon(AppIcons.nativeTitleBar()),
        setKey: SettingBoxKey.useNativeTitleBar,
        defaultVal: false,
        needReboot: true,
      ),

      // 关闭窗口时最小化到托盘（桌面端）——热生效。
      // 托盘图标恒显、不再单设开关；本项只决定关闭按钮走「收进托盘」还是「直接退出」。
      SwitchModel(
        title: '关闭窗口时最小化到托盘',
        subtitle: '关闭窗口时收进系统托盘而非退出程序',
        leading: AppIcon(AppIcons.minimizeToTray()),
        setKey: SettingBoxKey.closeToTray,
        defaultVal: true,
        onChanged: (_) => TrayController.instance.refresh(),
      ),
    ];

/// 应用字体选择行：右侧显示当前字体，点击弹出带搜索的锚定玻璃下拉。
///
/// 参照 BiliPai `AppearanceSettingsScreen` 的「应用字体」分区：
/// - 系统字体列表（扫描 Windows 已安装的全部字体，行内用字体本身预览）
/// - 搜索框过滤字体（按中文名 / 英文族名）
/// - 自定义字体导入入口（file_picker 选择 .ttf/.otf）
/// - 恢复默认入口（清除已导入的自定义字体）
class _FontSelectRow extends StatefulWidget {
  const _FontSelectRow();

  @override
  State<_FontSelectRow> createState() => _FontSelectRowState();
}

class _FontSelectRowState extends State<_FontSelectRow> {
  bool _importing = false;
  bool _scanning = true;
  List<FontInfo> _fonts = const [];

  @override
  void initState() {
    super.initState();
    _loadFonts();
  }

  Future<void> _loadFonts() async {
    final fonts = await SystemFontScanner.scan();
    if (!mounted) return;
    setState(() {
      _fonts = fonts;
      _scanning = false;
    });
  }

  Future<void> _selectFont(String family) async {
    AppLogger.w('Coverage', 'DropdownRow select 应用字体 → $family');
    await AppFontNotifier.instance.setFontFamily(family);
  }

  Future<void> _restoreDefault() async {
    await AppFontNotifier.instance.clearCustomFont();
  }

  /// 通过 file_picker 选择并导入自定义字体文件。
  Future<void> _importFont() async {
    if (_importing) return;
    setState(() => _importing = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['ttf', 'otf'],
      );
      if (file == null || file.path == null) return;
      final err = await AppFontNotifier.instance.importCustomFont(file.path!);
      if (!mounted) return;
      if (err != null) {
        showToast(context, err, duration: const Duration(seconds: 3));
      } else {
        showToast(context, '字体导入成功', duration: const Duration(seconds: 2));
      }
    } catch (e) {
      if (mounted) {
        showToast(context, '导入失败：$e', duration: const Duration(seconds: 3));
      }
    } finally {
      if (mounted) setState(() => _importing = false);
    }
  }

  List<TeakDropdownEntry> _buildEntries(String current) {
    final notifier = AppFontNotifier.instance;
    final hasCustom = notifier.isCustomFont;
    return [
      TeakDropdownEntry(
        items: [
          TeakDropdownItem(
            text: _importing ? '导入中…' : '导入字体文件…',
            icon: AppIcon(AppIcons.fontImport()),
            enabled: !_importing,
            onClick: _importFont,
          ),
          if (hasCustom)
            TeakDropdownItem(
              text: '恢复默认',
              icon: AppIcon(AppIcons.fontRestore()),
              onClick: _restoreDefault,
            ),
        ],
      ),
      TeakDropdownEntry(
        items: [
          if (hasCustom)
            TeakDropdownItem(
              text: '自定义字体（已导入）',
              selected: current == AppFontNotifier.customFontFamily,
              onClick: () => _selectFont(AppFontNotifier.customFontFamily),
            ),
          if (_scanning && _fonts.isEmpty)
            const TeakDropdownItem(text: '正在扫描系统字体…', enabled: false),
          for (final font in _fonts)
            TeakDropdownItem(
              text: font.family == AppFontNotifier.windowsDefault
                  ? '${font.label}（Windows 默认）'
                  : font.label,
              summary: font.label != font.family ? font.family : null,
              textStyle: TextStyle(
                fontFamily: font.actualFamily,
                fontWeight: font.weight,
                fontStyle:
                    font.isItalic ? FontStyle.italic : FontStyle.normal,
              ),
              selected: current == font.family,
              onClick: () => _selectFont(font.family),
            ),
        ],
      ),
    ];
  }

  @override
  Widget build(BuildContext context) {
    return ValueListenableBuilder<String>(
      valueListenable: AppFontNotifier.instance,
      builder: (context, current, _) {
        return DropdownSelectRow(
          title: '应用字体',
          leading: AppIcon(AppIcons.appFont()),
          valueText: AppFontNotifier.instance.displayName,
          entries: _buildEntries(current),
          searchHint: '搜索字体…',
          emptySearchText: '没有匹配的字体',
          lazyList: true,
          minWidth: 240,
          maxWidth: 360,
          maxHeight: 460,
        );
      },
    );
  }
}
