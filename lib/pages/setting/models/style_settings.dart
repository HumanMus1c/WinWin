import 'package:file_picker/file_picker.dart';
import 'package:flutter_miuix/miuix.dart';
import 'package:flutter/widgets.dart';

import 'package:winwin/common/widgets/miuix_dialog_shell.dart';
import 'package:winwin/core/app_messenger.dart';
import 'package:winwin/core/storage/storage.dart';
import 'package:winwin/core/storage/storage_key.dart';
import 'package:winwin/core/window/tray_controller.dart';
import 'package:winwin/pages/setting/appearance_notifier.dart';
import 'package:winwin/pages/setting/models/settings_model.dart';
import 'package:winwin/pages/setting/theme_notifier.dart';
import 'package:winwin/pages/setting/widgets/select_dialog.dart';
import 'package:winwin/pages/setting/widgets/slider_dialog.dart';
import 'package:winwin/theme/app_font_notifier.dart';
import 'package:winwin/theme/app_icons.dart';
import 'package:winwin/theme/app_material_notifier.dart';
import 'package:winwin/core/shell/miuix_compat.dart';
import 'package:winwin/theme/style.dart';
import 'package:winwin/theme/system_font_scanner.dart';
import 'package:winwin/core/shell/app_theme_host.dart';
import 'package:winwin/core/shell/app_dialogs.dart';
import 'package:winwin/ui/components/app_progress.dart';
import 'package:winwin/ui/components/app_tooltip.dart';

/// 外观设置项列表。
///
/// 移植自 PiliPlus 的 `styleSettings`，仅保留桌面端适用项。
List<SettingsModel> get styleSettings => [
      // 应用字体（移植自 BiliPai AppFontFileStore）
      NormalModel(
        title: '应用字体',
        leading: AppIcon(AppIcons.appFont()),
        getSubtitle: () => '当前：${AppFontNotifier.instance.displayName}',
        onTap: (context, setState) async {
          await showAppDialog<void>(
            context: context,
            builder: (context) => _FontPickerDialog(setState: setState),
          );
        },
      ),

      // 主题模式
      NormalModel(
        title: '主题模式',
        leading: AppIcon(AppIcons.themeMode()),
        getSubtitle: () => '当前模式：${ThemeNotifier.instance.value.label}',
        onTap: (context, setState) async {
          final res = await showSelectDialog<ThemeModeType>(
            context,
            title: '主题模式',
            value: ThemeNotifier.instance.value,
            values: ThemeModeType.values.map((e) => (e, e.label)).toList(),
          );
          if (res != null) {
            await ThemeNotifier.instance.setMode(res);
            setState();
          }
        },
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

      // 字体大小缩放
      NormalModel(
        title: '字体大小',
        leading: AppIcon(AppIcons.fontSize()),
        getSubtitle: () => '当前缩放：${(GStorage.setting.get(SettingBoxKey.defaultTextScale, defaultValue: 1.0) as double).toStringAsFixed(2)}',
        onTap: (context, setState) async {
          final current = GStorage.setting.get(SettingBoxKey.defaultTextScale,
              defaultValue: 1.0) as double;
          final res = await showAppDialog<double>(
            context: context,
            builder: (context) => AppSliderDialog(
              title: '字体大小',
              value: current,
              min: 0.8,
              max: 1.4,
              divisions: 12,
              suffix: 'x',
              decimals: 2,
            ),
          );
          if (res != null) {
            await GStorage.setting.put(SettingBoxKey.defaultTextScale, res);
            AppearanceNotifier.setTextScale(res);
            setState();
            if (context.mounted) {
              showToast(context, '已生效', duration: const Duration(seconds: 1));
            }
          }
        },
      ),

      // 界面缩放 —— 【由 ScaledWidgetsFlutterBinding 渲染层 DPR 缩放实现 · 热生效】
      // 取代曾失效的方案 A（`Transform.scale` 只改绘制、改不动坐标空间，导致 Miuix
      // 弹层偏移与窗口控件漂移）：本方案在 Binding 层把 `devicePixelRatio × uiScale`
      // 真实缩放整棵树，并同步指针转换与 MediaQuery（见 `core/shell/app_shell.dart`、
      // `core/shell/scaled_widgets_flutter_binding.dart`），使内容 / Overlay / 自绘
      // 标题栏共享同一坐标空间。范围对齐上游 PiliPlus（0.5–2.0）。
      // [AppearanceNotifier.setUiScale] 同时更新通知器与 `Binding.scaleFactor` ⇒ 即时生效。
      NormalModel(
        title: '界面缩放',
        leading: AppIcon(AppIcons.uiScale()),
        getSubtitle: () =>
            '当前缩放比例：${(GStorage.setting.get(SettingBoxKey.uiScale, defaultValue: 1.0) as double).toStringAsFixed(2)}',
        onTap: (context, setState) async {
          final current = GStorage.setting.get(SettingBoxKey.uiScale,
              defaultValue: 1.0) as double;
          final res = await showAppDialog<double>(
            context: context,
            builder: (context) => AppSliderDialog(
              title: '界面缩放',
              value: current,
              min: 0.5,
              max: 2.0,
              divisions: 30,
              suffix: 'x',
              decimals: 2,
            ),
          );
          if (res != null) {
            await GStorage.setting.put(SettingBoxKey.uiScale, res);
            AppearanceNotifier.setUiScale(res);
            setState();
            if (context.mounted) {
              showToast(context, '已生效', duration: const Duration(seconds: 1));
            }
          }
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

/// 字体选择对话框。
///
/// 参照 BiliPai `AppearanceSettingsScreen` 的「应用字体」分区：
/// - 系统字体单选列表（扫描 Windows 已安装的全部字体）
/// - 搜索框过滤字体
/// - 自定义字体导入入口（file_picker 选择 .ttf/.otf）
/// - 恢复默认按钮（清除已导入的自定义字体）
class _FontPickerDialog extends StatefulWidget {
  final void Function() setState;

  const _FontPickerDialog({required this.setState});

  @override
  State<_FontPickerDialog> createState() => _FontPickerDialogState();
}

class _FontPickerDialogState extends State<_FontPickerDialog> {
  late String _selected;
  bool _importing = false;
  bool _scanning = true;
  List<FontInfo> _allFonts = [];
  List<FontInfo> _filteredFonts = [];
  final _searchController = TextEditingController();

  @override
  void initState() {
    super.initState();
    _selected = AppFontNotifier.instance.value;
    _loadFonts();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _loadFonts() async {
    final fonts = await SystemFontScanner.scan();
    if (!mounted) return;
    setState(() {
      _allFonts = fonts;
      _filteredFonts = fonts;
      _scanning = false;
    });
  }

  void _onSearch(String query) {
    final q = query.trim().toLowerCase();
    setState(() {
      _filteredFonts = q.isEmpty
          ? _allFonts
          : _allFonts
              .where((f) =>
                  f.label.toLowerCase().contains(q) ||
                  f.family.toLowerCase().contains(q))
              .toList();
    });
  }

  @override
  Widget build(BuildContext context) {
    final notifier = AppFontNotifier.instance;
    final hasCustom = notifier.isCustomFont;

    // 阶段5d-L1：M3 分支已移除；MiuixDialogShell + Miuix 单选行 + 原生
    // 搜索框；文本样式锁定默认（隔离全局字体变更），行内字体预览样式保留。
    return _buildMiuixDialog(context, notifier, hasCustom);
  }

  /// Miuix 版字体选择弹窗（阶段3 修复轮：替换旧版 MD3 AlertDialog 外观）。
  Widget _buildMiuixDialog(
    BuildContext context,
    AppFontNotifier notifier,
    bool hasCustom,
  ) {
    return MiuixTheme(
      data: MiuixTheme.of(context).copyWith(textStyles: defaultTextStyles()),
      child: MiuixDialogShell(
        constraints: const BoxConstraints(maxWidth: 460, maxHeight: 640),
        child: SizedBox(
          width: 460,
          height: 520,
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  Style.lg,
                  Style.sm,
                  Style.sm,
                  0,
                ),
                child: Row(
                  children: [
                    Text(
                      '应用字体',
                      style: AppThemeHost.of(context).text.titleMedium,
                    ),
                    const Spacer(),
                    MiuixIconButton(

                      onPressed: () {
                        widget.setState();
                        Navigator.pop(context);
                      },

                      child: AppTooltip(message: '关闭', child: AppIcon(AppIcons.clear())),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: Style.lg),
                child: MiuixCompat(
                  child: MiuixTextField(
                    controller: _searchController,
                    onChanged: _onSearch,
                    label: '搜索字体…',
                    useLabelAsPlaceholder: true,
                    singleLine: true,
                    leadingIcon: AppIcon(AppIcons.search(), size: 20),
                  ),
                ),
              ),
              const SizedBox(height: Style.sm),
              Expanded(
                child: _scanning
                    ? const Center(child: AppProgressIndicator())
                    : ListView(
                        children: [
                          for (final font in _filteredFonts)
                            _miuixFontRow(
                              context,
                              family: font.family,
                              title:
                                  font.family == AppFontNotifier.windowsDefault
                                      ? '${font.label}（Windows 默认）'
                                      : font.label,
                              subtitle: font.label != font.family
                                  ? font.family
                                  : null,
                              titleFontFamily: font.actualFamily,
                              titleWeight: font.weight,
                              titleItalic: font.isItalic,
                            ),
                          if (hasCustom)
                            _miuixFontRow(
                              context,
                              family: AppFontNotifier.customFontFamily,
                              title: '自定义字体（已导入）',
                              subtitle: '点击「恢复默认」可移除',
                            ),
                        ],
                      ),
              ),
              const MiuixHorizontalDivider(),
              Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: Style.lg,
                  vertical: Style.sm,
                ),
                child: Row(
                  children: [
                    MiuixButton(
                      onPressed: _importing ? null : _importFont,
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          _importing
                              ? const SizedBox(
                                  width: 16,
                                  height: 16,
                                  child:
                                      AppProgressIndicator(strokeWidth: 2),
                                )
                              : AppIcon(AppIcons.fontImport(), size: 18),
                          const SizedBox(width: 6),
                          Text(_importing ? '导入中…' : '导入字体文件'),
                        ],
                      ),
                    ),
                    const Spacer(),
                    if (hasCustom)
                      MiuixButton(
                        onPressed: () async {
                          await notifier.clearCustomFont();
                          setState(() => _selected = notifier.value);
                        },
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            AppIcon(AppIcons.fontRestore(), size: 18),
                            const SizedBox(width: 6),
                            const Text('恢复默认'),
                          ],
                        ),
                      ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  /// Miuix 版字体行：单选按钮 + 字体预览标题（保留各字体自身字形）。
  Widget _miuixFontRow(
    BuildContext context, {
    required String family,
    required String title,
    String? subtitle,
    String? titleFontFamily,
    FontWeight? titleWeight,
    bool titleItalic = false,
  }) {
    Future<void> select() async {
      await AppFontNotifier.instance.setFontFamily(family);
      if (mounted) setState(() => _selected = family);
    }

    return MiuixBasicComponent(
      startAction: MiuixRadioButton(
        selected: _selected == family,
        onChanged: (_) => select(),
      ),
      content: [
        Text(
          title,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
            fontFamily: titleFontFamily,
            fontWeight: titleWeight,
            fontStyle: titleItalic ? FontStyle.italic : FontStyle.normal,
          ),
        ),
        if (subtitle != null) ...[
          const SizedBox(height: 2),
          Text(
            subtitle,
            style: AppThemeHost.of(context).text.labelSmall?.copyWith(
                  color: AppThemeHost.of(context).colors.onSurfaceVariant,
                ),
          ),
        ],
      ],
      insideMargin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      onClick: select,
    );
  }

  /// 通过 file_picker 选择并导入自定义字体文件。
  Future<void> _importFont() async {
    setState(() => _importing = true);
    try {
      final file = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: ['ttf', 'otf'],
      );
      if (file == null || file.path == null) {
        setState(() => _importing = false);
        return;
      }
      final path = file.path!;
      final err = await AppFontNotifier.instance.importCustomFont(path);
      if (!mounted) return;
      if (err != null) {
        showToast(context, err, duration: const Duration(seconds: 3));
      } else {
        setState(() => _selected = AppFontNotifier.customFontFamily);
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
}
